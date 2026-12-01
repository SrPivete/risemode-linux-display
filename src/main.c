/*
 * rise-mode-lcd — CPU temperature on Rise Mode Aura Ice 7-segment display
 * Linux only, static binary, zero deps.
 *
 * Protocol: USB HID 0xAA88:0x8666. Descriptor announces 11-byte output report;
 * byte[1] = temp °C (0-99). --report 24/both tests reverse-engineered variant.
 */

#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>

#define VID 0xAA88
#define PID 0x8666
#define REPORT_SIZE 24
#define INTERVAL_MS 1000
#define TEST_LOCK_TTL 5

struct hid_desc { int out_len, out_id; };

static volatile sig_atomic_t g_shutdown = 0;

static void sig_handler(int sig) { (void)sig; g_shutdown = 1; }

static void log_msg(const char *fmt, ...)
{
    va_list ap; va_start(ap, fmt);
    vfprintf(stderr, fmt, ap); va_end(ap);
    fputc('\n', stderr);
}

static int read_file(const char *path, char *buf, size_t n)
{
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    ssize_t r = read(fd, buf, n - 1);
    close(fd);
    if (r <= 0) return -1;
    buf[r] = '\0';
    while (r && (buf[r-1]=='\n'||buf[r-1]=='\r'||buf[r-1]==' '||buf[r-1]=='\t')) buf[--r] = '\0';
    return (int)r;
}

static long read_long(const char *path, long def)
{
    char b[64]; char *e;
    if (read_file(path, b, sizeof b) < 0) return def;
    errno = 0;
    long v = strtol(b, &e, 10);
    return (e == b || errno) ? def : v;
}

static int write_file(const char *path, const char *s)
{
    int fd = open(path, O_WRONLY|O_CREAT|O_TRUNC|O_CLOEXEC, 0644);
    if (fd < 0) return -1;
    size_t n = strlen(s), o = 0;
    while (o < n) { ssize_t w = write(fd, s+o, n-o); if (w<=0) {close(fd);return -1;} o+=w; }
    close(fd); return 0;
}

static int mkdir_p(const char *p)
{
    char t[PATH_MAX]; char *q;
    if (snprintf(t,sizeof t,"%s",p) >= (int)sizeof t) return -1;
    for (q=t+1;*q;q++) if(*q=='/'){*q=0;if(mkdir(t,0755)&&errno!=EEXIST)return -1;*q='/';}
    return mkdir(t,0755)&&errno!=EEXIST?-1:0;
}

static int same_file(const char *a, const char *b)
{
    struct stat sa,sb; return stat(a,&sa)==0&&stat(b,&sb)==0&&sa.st_dev==sb.st_dev&&sa.st_ino==sb.st_ino;
}

static int copy_file(const char *s, const char *d, mode_t m)
{
    int in=open(s,O_RDONLY|O_CLOEXEC); if(in<0)return -1;
    int out=open(d,O_WRONLY|O_CREAT|O_TRUNC|O_CLOEXEC,m); if(out<0){close(in);return -1;}
    char buf[65536]; ssize_t r;
    while((r=read(in,buf,sizeof buf))>0){ssize_t o=0;while(o<r){ssize_t w=write(out,buf+o,r-o);if(w<=0){close(in);close(out);return -1;}o+=w;}}
    close(in); close(out); return r<0?-1:chmod(d,m);
}

/* ---------- HID report descriptor parser ---------- */
static void parse_hid_desc(const uint8_t *d, size_t n, struct hid_desc *r)
{
    struct { int id, bits; } out[32]; int noc=0, sz=0, cnt=0, id=0, has_id=0, best=0;
    r->out_len=0; r->out_id=0;
    for (size_t i=0;i<n;) {
        uint8_t p=d[i++]; int k, v=0;
        if (p==0xFE){ if(i+2>n)break; int ds=d[i]; i+=2; if(i+(size_t)ds>n)break; i+=ds; continue; }
        k=p&3; if(k==3)k=4; int tp=(p>>2)&3, tg=p>>4;
        if(i+(size_t)k>n)break; for(int j=0;j<k;j++) v|=(int)d[i+j]<<(8*j); i+=k;
        if(tp==1){ if(tg==7)sz=v; else if(tg==9)cnt=v; else if(tg==8){id=v;has_id=1;} }
        else if(tp==0&&tg==9){ int b=sz*cnt; int j=0; while(j<noc&&out[j].id!=id)j++; if(j==noc&&noc<32){out[noc].id=id;out[noc].bits=0;noc++;} if(j<noc)out[j].bits+=b; }
    }
    for(int j=0;j<noc;j++) if(out[j].bits>best){best=out[j].bits;r->out_id=out[j].id;}
    if(best) r->out_len=(best+7)/8+1; if(!has_id) r->out_id=0;
}

/* ---------- HID device discovery ---------- */
static int get_hid_info(const char *sys, char *dev, size_t dn, struct hid_desc *hd)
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

static int find_hidraw(const char *forced, char *dev, size_t dn, struct hid_desc *hd)
{
    memset(hd,0,sizeof*hd); dev[0]=0;
    if(forced){ char sys[PATH_MAX],p[PATH_MAX]; const char *b=strrchr(forced,'/'); const char *name=b?b+1:forced;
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
    if(best)return 1; if(first[0]){snprintf(dev,dn,"%s",first);return 1;} return 0;
}

static int open_hidraw(const char *dev)
{
    int fd=open(dev,O_RDWR|O_CLOEXEC); if(fd<0)fd=open(dev,O_WRONLY|O_CLOEXEC); return fd;
}

/* ---------- HID report modes ---------- */
enum { REPORT_AUTO=0, REPORT_DESC=1, REPORT_24=2, REPORT_BOTH=3 };

static const char *report_name(int mode)
{
    switch(mode){
    case REPORT_DESC: return "11";
    case REPORT_24: return "24";
    case REPORT_BOTH: return "both";
    default: return "auto";
    }
}

static int parse_report(const char *s)
{
    if(!strcmp(s,"auto"))return REPORT_AUTO;
    if(!strcmp(s,"desc")||!strcmp(s,"11"))return REPORT_DESC;
    if(!strcmp(s,"24"))return REPORT_24;
    if(!strcmp(s,"both"))return REPORT_BOTH;
    return -1;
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
        total+=n;
    }
    return 0;
}

static int send_temp(int fd, int sz, int id, int temp, int mode)
{
    if(temp<0)temp=0; if(temp>99)temp=99;
    uint8_t buf[REPORT_SIZE]={0};
    int has_id = (id != 0);
    int payload_idx = has_id ? 1 : 0;
    buf[payload_idx] = (uint8_t)temp;
    if(has_id) buf[0] = (uint8_t)id;

    int desc = (sz>0 && sz<=REPORT_SIZE) ? sz : REPORT_SIZE;
    int payload_len = has_id ? desc : (desc > 0 ? desc - 1 : 0);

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

/* ---------- Test lock (--once pauses daemon) ---------- */
static void test_lock_path(char *p, size_t n)
{
    snprintf(p, n, "/tmp/rise-mode-lcd-%u.test", (unsigned)getuid());
}

static void mark_test(void)
{
    char p[PATH_MAX]; test_lock_path(p,sizeof p);
    int fd=open(p,O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC|O_NOFOLLOW,0600);
    if(fd>=0){ write(fd,"1",1); close(fd); }
}

static int test_active(void)
{
    char p[PATH_MAX]; struct stat st;
    test_lock_path(p,sizeof p);
    if(stat(p,&st)!=0) return 0;
    return time(NULL)-st.st_mtime < TEST_LOCK_TTL;
}

/* ---------- CPU temperature ---------- */
static int is_cpu_hwmon(const char *n)
{ return !strcmp(n,"coretemp")||!strcmp(n,"k10temp")||!strcmp(n,"zenpower")||!strcmp(n,"cpu_thermal"); }

static int read_cpu_temp(float *out)
{
    DIR *d=opendir("/sys/class/hwmon"); if(!d)return -1;
    struct dirent *e; int found=-1;
    while((e=readdir(d))){
        if(strncmp(e->d_name,"hwmon",5))continue;
        char dir[PATH_MAX],p[PATH_MAX],name[64];
        snprintf(dir,sizeof dir,"/sys/class/hwmon/%s",e->d_name);
        snprintf(p,sizeof p,"%s/name",dir);
        if(read_file(p,name,sizeof name)<0||!is_cpu_hwmon(name))continue;
        DIR *hd=opendir(dir); if(!hd)continue;
        struct dirent *te; float sum=0; int cores=0; float tdie=-1,tctl=-1,tccd=-1;
        while((te=readdir(hd))){
            int idx; long mv; char lp[PATH_MAX],lbl[64]={0};
            if(sscanf(te->d_name,"temp%d_input",&idx)!=1)continue;
            snprintf(p,sizeof p,"%s/%s",dir,te->d_name); mv=read_long(p,-1); if(mv<0)continue;
            float t=(float)mv/1000.0f;
            snprintf(lp,sizeof lp,"%s/temp%d_label",dir,idx); read_file(lp,lbl,sizeof lbl);
            if(!strcmp(name,"coretemp")){ if(strncmp(lbl,"Core ",5)==0){sum+=t;cores++;} }
            else{ if(!strcmp(lbl,"Tdie")){if(t>tdie)tdie=t;} else if(!strcmp(lbl,"Tctl")){if(t>tctl)tctl=t;} else if(!strncmp(lbl,"Tccd",4)){if(t>tccd)tccd=t;} }
        } closedir(hd);
        if(!strcmp(name,"coretemp")){
            if(cores>0){*out=sum/cores;found=0;break;}
            snprintf(p,sizeof p,"%s/temp1_input",dir);
            long mv=read_long(p,-1);
            if(mv>=0){*out=(float)mv/1000.0f;found=0;break;}
        }else{
            if(tdie>=0){*out=tccd>tdie?tccd:tdie;found=0;break;}
            if(tccd>=0){*out=tccd;found=0;break;}
            if(tctl>=0){*out=tctl;found=0;break;}
        }
    } closedir(d);
    if(found==0)return 0;
    /* fallback thermal zone */
    d=opendir("/sys/class/thermal"); if(!d)return -1;
    float best=-1; while((e=readdir(d))){
        if(strncmp(e->d_name,"thermal_zone",12))continue;
        char tp[PATH_MAX],ty[64]; long mv;
        snprintf(tp,sizeof tp,"/sys/class/thermal/%s/type",e->d_name);
        if(read_file(tp,ty,sizeof ty)<0)continue;
        if(!strstr(ty,"x86_pkg_temp")&&!strstr(ty,"cpu")&&!strstr(ty,"soc"))continue;
        snprintf(tp,sizeof tp,"/sys/class/thermal/%s/temp",e->d_name); mv=read_long(tp,-1);
        if(mv>=0){float t=(float)mv/1000.0f; if(t>best)best=t;}
    } closedir(d);
    if(best>=0){*out=best;return 0;} return -1;
}

/* ---------- Boot animation ---------- */
static void boot_anim(int fd, int sz, int id, int mode)
{
    for(int i=0;i<=99;i++){send_temp(fd,sz,id,i,mode);usleep(12000);}
    for(int i=99;i>=0;i--){send_temp(fd,sz,id,i,mode);usleep(8000);}
    for(int k=0;k<3;k++){send_temp(fd,sz,id,0,mode);usleep(80000);send_temp(fd,sz,id,88,mode);usleep(80000);}
}

/* ---------- Error blink patterns ---------- */
static int blink_err(int code)
{
    static int phase=0, step=0; time_t now=time(NULL); static time_t last=0;
    if(now==last)return 0; last=now;
    const int on=88;
    if(code==1){ return (phase++%4<2)?on:0; }
    else if(code==2){ return (step++%8<1||(step%8>2&&step%8<3))?on:0; }
    else{ return (step++%12<1||(step%12>2&&step%12<3)||(step%12>4&&step%12<5))?on:0; }
}

/* ---------- Install / Uninstall (via --install/--uninstall flags) ---------- */
static int do_install(int rm)
{
    const char *h=getenv("HOME"), *ai=getenv("APPIMAGE");
    char bin[PATH_MAX], img[PATH_MAX], aut[PATH_MAX], dir[PATH_MAX], target[PATH_MAX];
    if(!h)return log_msg("HOME not set"),1;
    snprintf(bin,sizeof bin,"%s/.local/bin/rise-mode-lcd-x86_64",h);
    snprintf(img,sizeof img,"%s/.local/bin/rise-mode-lcd.AppImage",h);
    snprintf(aut,sizeof aut,"%s/.config/autostart/rise-mode-lcd.desktop",h);
    if(rm){
        char cmd[PATH_MAX*3+64]; snprintf(cmd,sizeof cmd,"rm -f '%s' '%s' '%s'",aut,bin,img);
        system(cmd);
        if(geteuid()==0)system("rm -f /etc/udev/rules.d/99-rise-mode-lcd.rules && udevadm control --reload");
        else system("pkexec sh -c 'rm -f /etc/udev/rules.d/99-rise-mode-lcd.rules && udevadm control --reload'");
        return log_msg("uninstalled"),0;
    }
    snprintf(dir,sizeof dir,"%s/.local/bin",h); if(mkdir_p(dir))return log_msg("mkdir %s: %s",dir,strerror(errno)),1;
    if(ai&&*ai){snprintf(target,sizeof target,"%s",img); if(!same_file(ai,target)&&copy_file(ai,target,0755)<0)return log_msg("copy %s: %s",target,strerror(errno)),1;}
    else{char self[PATH_MAX]; ssize_t n=readlink("/proc/self/exe",self,sizeof self-1); if(n<=0)return log_msg("self path"),1; self[n]=0; snprintf(target,sizeof target,"%s",bin); if(!same_file(self,target)&&copy_file(self,target,0755)<0)return log_msg("copy %s: %s",target,strerror(errno)),1;}
    { char tmp[]="/tmp/rise-mode-lcd-XXXXXX", in[512], cm[1024]; int fd=mkstemp(tmp); if(fd<0)return log_msg("mkstemp"),1;
        dprintf(fd,"SUBSYSTEM==\"hidraw\", ATTRS{idVendor}==\"aa88\", ATTRS{idProduct}==\"8666\", TAG+=\"uaccess\"\n"); close(fd);
        snprintf(in,sizeof in,"install -m644 %s /etc/udev/rules.d/99-rise-mode-lcd.rules && udevadm control --reload && udevadm trigger --subsystem-match=hidraw",tmp);
        snprintf(cm,sizeof cm,geteuid()==0?"%s":"pkexec sh -c '%s'",in); if(system(cm))log_msg("udev rule failed, run manually: sudo install -m644 %s /etc/udev/rules.d/99-rise-mode-lcd.rules",tmp); unlink(tmp);}
    snprintf(dir,sizeof dir,"%s/.config/autostart",h); if(mkdir_p(dir))return log_msg("mkdir %s: %s",dir,strerror(errno)),1;
    { char exec[PATH_MAX+16]; snprintf(exec,sizeof exec,"%s",target);
        char c[PATH_MAX+512]; snprintf(c,sizeof c,"[Desktop Entry]\nType=Application\nName=Rise Mode LCD\nExec=%s\nIcon=utilities-system-monitor\nTerminal=false\nX-GNOME-Autostart-enabled=true\n",exec);
        if(write_file(aut,c)<0)return log_msg("write %s: %s",aut,strerror(errno)),1;}
    log_msg("installed: udev + autostart -> %s",target); return 0;
}

static void do_probe(int report_mode)
{
    puts("== hwmon =="); DIR *d=opendir("/sys/class/hwmon");
    if(d){struct dirent *e; while((e=readdir(d))){if(strncmp(e->d_name,"hwmon",5))continue;
        char dir[PATH_MAX],p[PATH_MAX],n[64]; snprintf(dir,sizeof dir,"/sys/class/hwmon/%s",e->d_name);
        snprintf(p,sizeof p,"%s/name",dir); read_file(p,n,sizeof n); printf("  %s %s%s\n",dir,n,is_cpu_hwmon(n)?" [cpu]":"");
        DIR *hd=opendir(dir); if(hd){struct dirent *te; while((te=readdir(hd))){int idx; long mv; char lb[64]={0};
            if(sscanf(te->d_name,"temp%d_input",&idx)!=1)continue; snprintf(p,sizeof p,"%s/%s",dir,te->d_name); mv=read_long(p,-1); if(mv<0)continue;
            snprintf(p,sizeof p,"%s/temp%d_label",dir,idx); read_file(p,lb,sizeof lb); printf("    temp%d %-16s %6.1f C\n",idx,lb,(double)mv/1000.0);
        } closedir(hd);} }} closedir(d);
    float t; if(read_cpu_temp(&t)==0)printf("  => CPU %.1f C\n",(double)t); else puts("  => CPU sensor not found");
    puts("== hidraw =="); d=opendir("/sys/class/hidraw"); if(!d){puts("  (none)");return;}
    struct dirent *e; while((e=readdir(d))){if(strncmp(e->d_name,"hidraw",6))continue;
        char sys[PATH_MAX],p[PATH_MAX],ue[512]; unsigned bus,vid,pid; char *h;
        snprintf(sys,sizeof sys,"/sys/class/hidraw/%s",e->d_name); snprintf(p,sizeof p,"%s/device/uevent",sys);
        if(read_file(p,ue,sizeof ue)<0)continue; h=strstr(ue,"HID_ID="); if(!h||sscanf(h+7,"%x:%x:%x",&bus,&vid,&pid)!=3)continue;
        if(vid==VID&&pid==PID){char dv[PATH_MAX]; struct hid_desc hd; get_hid_info(sys,dv,sizeof dv,&hd);
            printf("  %-14s %04x:%04x  desc=%d id=%d envio=%s  <-- match\n",dv,vid,pid,hd.out_len,hd.out_id,report_name(report_mode));}
        else printf("  /dev/%-9s %04x:%04x\n",e->d_name,vid,pid);
    } closedir(d);
}

/* ---------- Main ---------- */
static void usage(const char *a)
{ fprintf(stderr,"Usage: %s [opts]\n  --once          one shot\n  --probe         list sensors/hidraw\n  --temp N        fixed temp (0-99)\n  --threshold N   blink if >= N°C\n  --heartbeat     blink 1Hz (watchdog)\n  --interval MS   update ms (default %d)\n  --device PATH   force hidraw\n  --report MODE   auto|11|24|both (default auto)\n  --install       install udev+autostart\n  --uninstall     remove\n  -h,--help       this\n",a,INTERVAL_MS); }

int main(int argc,char **argv)
{
    signal(SIGTERM, sig_handler);
    signal(SIGINT, sig_handler);

    int once=0,probe=0,inst=0,uninst=0,interval=INTERVAL_MS,forced_temp=-1,threshold=-1,heartbeat=0,report_mode=REPORT_AUTO; const char *forced_dev=NULL;
    for(int i=1;i<argc;i++){
        if(!strcmp(argv[i],"--once"))once=1;
        else if(!strcmp(argv[i],"--probe"))probe=1;
        else if(!strcmp(argv[i],"--install"))inst=1;
        else if(!strcmp(argv[i],"--uninstall"))uninst=1;
        else if(!strcmp(argv[i],"--temp")&&i+1<argc){forced_temp=atoi(argv[++i]); if(forced_temp<0)forced_temp=0; if(forced_temp>99)forced_temp=99;}
        else if(!strcmp(argv[i],"--threshold")&&i+1<argc){threshold=atoi(argv[++i]);}
        else if(!strcmp(argv[i],"--heartbeat"))heartbeat=1;
        else if(!strcmp(argv[i],"--interval")&&i+1<argc){interval=atoi(argv[++i]); if(interval<100)interval=100;}
        else if(!strcmp(argv[i],"--device")&&i+1<argc){forced_dev=argv[++i];}
        else if(!strcmp(argv[i],"--report")&&i+1<argc){int m=parse_report(argv[++i]); if(m<0){fprintf(stderr,"--report: use auto, 11, 24 ou both\n");return 2;} report_mode=m;}
        else if(!strcmp(argv[i],"-h")||!strcmp(argv[i],"--help")){usage(argv[0]);return 0;}
        else{usage(argv[0]);return 2;}
    }
    if(inst)return do_install(0); if(uninst)return do_install(1); if(probe){do_probe(report_mode);return 0;}

    char dev[PATH_MAX]; struct hid_desc hd; find_hidraw(forced_dev,dev,sizeof dev,&hd);
    int sz=hd.out_len?hd.out_len:REPORT_SIZE, fd=-1, err=0, blink=0; time_t last_blink=0;

    if(once){
        int temp=forced_temp>=0?forced_temp:0; float t;
        if(forced_temp<0&&read_cpu_temp(&t)!=0)return log_msg("no cpu temp"),1;
        else if(forced_temp<0)temp=(int)(t+0.5f);
        if(!dev[0])return log_msg("device not found"),1;
        fd=open_hidraw(dev); if(fd<0)return log_msg("open %s: %s",dev,strerror(errno)),1;
        int r=send_temp(fd,sz,hd.out_id,temp,report_mode); if(r)log_msg("write failed"); else{mark_test();printf("%s: %d C\n",dev,temp);}
        close(fd); return r;
    }

    if(dev[0]){fd=open_hidraw(dev); if(fd>=0)boot_anim(fd,sz,hd.out_id,report_mode); else fd=-1;}

    for(;;){
        if(g_shutdown) break;

        int temp=0; float t;
        err=0;
        if(forced_temp>=0)temp=forced_temp;
        else if(read_cpu_temp(&t)==0)temp=(int)(t+0.5f);
        else{err=1;temp=0;}

        if(err){temp=blink_err(1);}
        else if(!dev[0]||fd<0){err=2;temp=blink_err(2);}
        else if(temp<0||temp>120){err=3;temp=blink_err(3);}
        else err=0;

        if(threshold>=0&&temp>=threshold&&!err){time_t n=time(NULL); if(n!=last_blink){blink=!blink;last_blink=n;} if(blink)temp=0;}
        else if(heartbeat&&!err){time_t n=time(NULL); if(n!=last_blink){blink=!blink;last_blink=n;} if(blink)temp=0;}

        if(fd<0){if(dev[0]){fd=open_hidraw(dev); if(fd<0)fd=-1;}}
        if(fd>=0){if(!test_active()&&send_temp(fd,sz,hd.out_id,temp,report_mode)<0){close(fd);fd=-1;dev[0]=0;}}
        else if(!dev[0])find_hidraw(forced_dev,dev,sizeof dev,&hd);

        struct timespec ts={interval/1000,(long)(interval%1000)*1000000L};
        while(nanosleep(&ts,&ts)==-1 && errno==EINTR && !g_shutdown);
        if(g_shutdown) break;
    }

    if(fd>=0) close(fd);
    return 0;
}