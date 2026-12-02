#define _GNU_SOURCE
#include "hid.h"
#include "util.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

/* ---------- HID report descriptor parser ---------- */
#define HID_MAX_ITEMS 32   /* distinct output report ids tracked */
#define HID_MAX_BITS  65536 /* cap for malformed size*count */

static void parse_hid_desc(const uint8_t *d, size_t n, struct hid_desc *r)
{
    struct { int id, bits; } out[HID_MAX_ITEMS]; int noc=0, id=0, has_id=0, best=0; uint32_t sz=0, cnt=0;
    r->out_len=0; r->out_id=0;
    for (size_t i=0;i<n;) {
        uint8_t p=d[i++]; int k; uint32_t v=0;
        if (p==0xFE){ if(i+2>n)break; int ds=d[i]; i+=2; if(i+(size_t)ds>n)break; i+=ds; continue; }
        k=p&3; if(k==3)k=4; int tp=(p>>2)&3, tg=p>>4;
        if(i+(size_t)k>n)break;
        for(int j=0;j<k;j++) v|=(uint32_t)d[i+j]<<(8*j);
        i+=k;
        if(tp==1){ if(tg==7)sz=v; else if(tg==9)cnt=v; else if(tg==8){id=(int)v;has_id=1;} }
        else if(tp==0&&tg==9){ uint64_t b=(uint64_t)sz*cnt; if(b>HID_MAX_BITS)b=HID_MAX_BITS; int j=0; while(j<noc&&out[j].id!=id)j++; if(j==noc&&noc<HID_MAX_ITEMS){out[noc].id=id;out[noc].bits=0;noc++;} if(j<noc)out[j].bits+=(int)b; }
    }
    for(int j=0;j<noc;j++) if(out[j].bits>best){best=out[j].bits;r->out_id=out[j].id;}
    if(best) r->out_len=(int)((best+7)/8)+1;
    if(!has_id) r->out_id=0;
}

/* ---------- HID device discovery ---------- */
int get_hid_info(const char *sys, char *dev, size_t dn, struct hid_desc *hd)
{
    char p[PATH_MAX], ue[512]; unsigned bus,vid,pid; char *h;
    snprintf(p,sizeof p,"%s/device/uevent",sys);
    if(read_file(p,ue,sizeof ue)<0)return 0;
    h=strstr(ue,"HID_ID="); if(!h||sscanf(h+7,"%x:%x:%x",&bus,&vid,&pid)!=3)return 0;
    if(bus!=3||vid!=VID||pid!=PID)return 0;
    const char *b=strrchr(sys,'/'); snprintf(dev,dn,"/dev/%s",b?b+1:sys);
    memset(hd,0,sizeof*hd);
    snprintf(p,sizeof p,"%s/device/report_descriptor",sys);
    int fd=open(p,O_RDONLY|O_CLOEXEC); if(fd>=0){uint8_t buf[4096]; ssize_t n=read(fd,buf,sizeof buf);close(fd);if(n>0)parse_hid_desc(buf,n,hd);}
    return 1;
}

int find_hidraw(const char *forced, char *dev, size_t dn, struct hid_desc *hd)
{
    memset(hd,0,sizeof*hd); dev[0]=0;
    if(forced){ char sys[PATH_MAX],p[PATH_MAX+32]; const char *b=strrchr(forced,'/'); const char *name=b?b+1:forced;
        snprintf(dev,dn,"/dev/%s",name); snprintf(sys,sizeof sys,"/sys/class/hidraw/%s",name);
        snprintf(p,sizeof p,"%s/device/report_descriptor",sys);
        int fd=open(p,O_RDONLY|O_CLOEXEC); if(fd>=0){uint8_t buf[4096]; ssize_t n=read(fd,buf,sizeof buf);close(fd);if(n>0)parse_hid_desc(buf,n,hd);}
        return 1;
    }
    DIR *d=opendir("/sys/class/hidraw"); if(!d)return 0;
    struct dirent *e; char first[PATH_MAX]={0}; int best=0;
    while((e=readdir(d))){ if(strncmp(e->d_name,"hidraw",6))continue;
        char sys[PATH_MAX],dp[PATH_MAX]; struct hid_desc t;
        snprintf(sys,sizeof sys,"/sys/class/hidraw/%s",e->d_name);
        if(!get_hid_info(sys,dp,sizeof dp,&t))continue;
        if(!first[0])snprintf(first,sizeof first,"%s",dp);
        if(t.out_len>best){best=t.out_len;snprintf(dev,dn,"%s",dp);*hd=t;}
    } closedir(d);
    if(best)return 1;
    if(first[0]){snprintf(dev,dn,"%s",first);return 1;}
    return 0;
}

int open_hidraw(const char *dev)
{
    int fd=open(dev,O_RDWR|O_CLOEXEC); if(fd<0)fd=open(dev,O_WRONLY|O_CLOEXEC); return fd;
}

static int write_report(int fd, int len, const uint8_t *buf)
{
    size_t total=0;
    while(total < (size_t)len){
        ssize_t n=write(fd, buf+total, len-total);
        if(n<0){
            if(errno==EINTR) continue;
            return -1;
        }
        if(n==0) return -1; /* no progress; avoid spinning forever */
        total+=n;
    }
    return 0;
}

int send_temp(int fd, int sz, int id, int temp, int mode)
{
    if(temp<0)temp=0;
    if(temp>99)temp=99;
    uint8_t buf[REPORT_SIZE]={0};
    int has_id = (id != 0);
    int payload_idx = has_id ? 1 : 0;
    buf[payload_idx] = (uint8_t)temp;
    if(has_id) buf[0] = (uint8_t)id;

    int desc = (sz>0 && sz<=REPORT_SIZE) ? sz : REPORT_SIZE;
    int payload_len = has_id ? desc : (desc > 0 ? desc - 1 : 0);

    /* "both" is an ordered fallback: 24 first, descriptor if that write fails. */
    switch(mode){
    case REPORT_DESC:
        return write_report(fd, has_id ? desc : payload_len, buf);
    case REPORT_24:
        return write_report(fd, REPORT_SIZE, buf);
    case REPORT_BOTH:
        if(write_report(fd, REPORT_SIZE, buf)==0) return 0;
        return write_report(fd, has_id ? desc : payload_len, buf);
    default:
        if(desc<REPORT_SIZE && write_report(fd, has_id ? desc : payload_len, buf)==0) return 0;
        return write_report(fd, REPORT_SIZE, buf);
    }
}

const char *report_name(int mode)
{
    switch(mode){
    case REPORT_DESC: return "11";
    case REPORT_24: return "24";
    case REPORT_BOTH: return "both";
    default: return "auto";
    }
}

int parse_report(const char *s)
{
    if(!strcmp(s,"auto"))return REPORT_AUTO;
    if(!strcmp(s,"desc")||!strcmp(s,"11"))return REPORT_DESC;
    if(!strcmp(s,"24"))return REPORT_24;
    if(!strcmp(s,"both"))return REPORT_BOTH;
    return -1;
}
