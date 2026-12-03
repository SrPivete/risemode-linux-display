#define _GNU_SOURCE
#include "sensors.h"
#include "util.h"

#include <dirent.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>

int is_cpu_hwmon(const char *n)
{ return !strcmp(n,"coretemp")||!strcmp(n,"k10temp")||!strcmp(n,"zenpower")||!strcmp(n,"cpu_thermal"); }

int read_cpu_temp(float *out)
{
    DIR *d=opendir("/sys/class/hwmon"); if(!d)return -1;
    struct dirent *e; int found=-1;
    while((e=readdir(d))){
        if(strncmp(e->d_name,"hwmon",5))continue;
        char dir[PATH_MAX],p[PATH_MAX+256],name[64];
        snprintf(dir,sizeof dir,"/sys/class/hwmon/%s",e->d_name);
        snprintf(p,sizeof p,"%s/name",dir);
        if(read_file(p,name,sizeof name)<0||!is_cpu_hwmon(name))continue;
        DIR *hd=opendir(dir); if(!hd)continue;
        struct dirent *te; float sum=0; int cores=0; float tdie=-1,tctl=-1,tccd=-1;
        while((te=readdir(hd))){
            long mv; char lp[PATH_MAX+32],lbl[64]={0};
            int idx = temp_input_index(te->d_name);
            if(idx < 0) continue; /* skip _crit/_max/_crit_alarm etc. */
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
