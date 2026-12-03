/*
 * rise-mode-lcd — CPU temperature on the Rise Mode Aura Ice 7-segment display
 * Linux only, static binary, zero deps.
 *
 * Protocol: USB HID 0xAA88:0x8666. Descriptor announces an 11-byte output
 * report; byte[1] = temp °C (0-99). --report 24/both tests the
 * reverse-engineered variant.
 *
 * Modules (see docs/ARCHITECTURE.md):
 *   util.c    — logging and sysfs file helpers
 *   hid.c     — device discovery, descriptor parsing, report writes
 *   sensors.c — CPU temperature (hwmon + thermal zone)
 *   display.c — blink policy against the panel's ~1 Hz latch
 * This file only parses args, runs the probe and the daemon loop.
 */

#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "display.h"
#include "hid.h"
#include "sensors.h"
#include "util.h"

#define INTERVAL_MS 1000 /* official driver uses a 1000 ms timer (docs/OFFICIAL-BEHAVIOR.md) */
#define APP_VERSION "1.2.0"
#define TEST_LOCK_TTL 5

static volatile sig_atomic_t g_shutdown = 0;

static void sig_handler(int sig) { (void)sig; g_shutdown = 1; }

/* ---------- Test lock (--once pauses the daemon for a while) ---------- */
static void test_lock_path(char *p, size_t n)
{
    /* root (system daemon e sudo --once): /run é root-owned — nenhum usuário
       consegue forjar o lock e root sempre acha o mesmo arquivo. Usuários:
       XDG_RUNTIME_DIR (0700). /tmp só como último recurso. */
    if (getuid() == 0) { snprintf(p, n, "/run/rise-mode-lcd-0.test"); return; }
    const char *rd = getenv("XDG_RUNTIME_DIR");
    if (rd && *rd) snprintf(p, n, "%s/rise-mode-lcd-%u.test", rd, (unsigned)getuid());
    else snprintf(p, n, "/tmp/rise-mode-lcd-%u.test", (unsigned)getuid());
}

static void mark_test(void)
{
    char p[PATH_MAX]; test_lock_path(p,sizeof p);
    /* O_TRUNC: refresh the mtime even when a previous --once left the file */
    int fd=open(p,O_WRONLY|O_CREAT|O_TRUNC|O_CLOEXEC|O_NOFOLLOW,0600);
    if(fd>=0){
        ssize_t n=write(fd,"1",1);
        (void)n; /* best effort: refreshing the mtime is what matters */
        close(fd);
    }
}

static int test_active(void)
{
    char p[PATH_MAX]; struct stat st;
    test_lock_path(p,sizeof p);
    if(lstat(p,&st)!=0) return 0;
    return time(NULL)-st.st_mtime < TEST_LOCK_TTL;
}

/* ---------- Probe (CLI diagnostic: sensors + hidraw) ---------- */
static void probe_hwmon(void)
{
    DIR *d = opendir("/sys/class/hwmon");
    if (!d) { puts("  (sysfs/hwmon unavailable)"); return; }
    struct dirent *e;
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, "hwmon", 5)) continue;
        char dir[PATH_MAX], p[PATH_MAX + 256], n[64] = {0};
        snprintf(dir, sizeof dir, "/sys/class/hwmon/%s", e->d_name);
        snprintf(p, sizeof p, "%s/name", dir);
        read_file(p, n, sizeof n);
        printf("  %s %s%s\n", dir, n, is_cpu_hwmon(n) ? " [cpu]" : "");
        DIR *hd = opendir(dir);
        if (!hd) continue;
        struct dirent *te;
        while ((te = readdir(hd))) {
            int idx = temp_input_index(te->d_name);
            long mv;
            if (idx < 0) continue; /* skip _crit/_max/_crit_alarm etc. */
            snprintf(p, sizeof p, "%s/%s", dir, te->d_name);
            mv = read_long(p, -1);
            if (mv < 0) continue;
            char lb[64] = {0};
            snprintf(p, sizeof p, "%s/temp%d_label", dir, idx);
            read_file(p, lb, sizeof lb);
            printf("    temp%d %-16s %6.1f C\n", idx, lb, (double)mv / 1000.0);
        }
        closedir(hd);
    }
    closedir(d);
}

static void probe_hidraw(int report_mode)
{
    DIR *d = opendir("/sys/class/hidraw");
    if (!d) { puts("  (none)"); return; }
    struct dirent *e;
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, "hidraw", 6)) continue;
        char sys[PATH_MAX], p[PATH_MAX + 32], ue[512] = {0};
        unsigned bus, vid, pid;
        snprintf(sys, sizeof sys, "/sys/class/hidraw/%s", e->d_name);
        snprintf(p, sizeof p, "%s/device/uevent", sys);
        if (read_file(p, ue, sizeof ue) < 0) continue;
        char *h = strstr(ue, "HID_ID=");
        if (!h || sscanf(h + 7, "%x:%x:%x", &bus, &vid, &pid) != 3) continue;
        if (vid == VID && pid == PID) {
            char dv[PATH_MAX] = {0};
            struct hid_desc hd = {0};
            if (!get_hid_info(sys, dv, sizeof dv, &hd)) continue;
            printf("  %-14s %04x:%04x  desc=%d id=%d mode=%s  <-- match\n",
                   dv, vid, pid, hd.out_len, hd.out_id, report_name(report_mode));
        } else {
            printf("  /dev/%-9s %04x:%04x\n", e->d_name, vid, pid);
        }
    }
    closedir(d);
}

static void do_probe(int report_mode)
{
    float t;
    puts("== hwmon ==");
    probe_hwmon();
    if (read_cpu_temp(&t) == 0) printf("  => CPU %.1f C\n", (double)t);
    else puts("  => CPU sensor not found");
    puts("== hidraw ==");
    probe_hidraw(report_mode);
}

static void usage(const char *a)
{ fprintf(stderr,"Usage: %s [opts]\n  --once          one shot\n  --probe         list sensors/hidraw\n  --temp N        fixed temp (0-99)\n  --threshold N   blink if >= N°C\n  --heartbeat     blink as watchdog\n  --interval MS   update ms (default %d)\n  --device PATH   force hidraw\n  --report MODE   auto|11|24|both (both = 24, then desc)\n  -V,--version    print version\n  -h,--help       this\n",a,INTERVAL_MS); }

int main(int argc,char **argv)
{
    signal(SIGTERM, sig_handler);
    signal(SIGINT, sig_handler);

    int once=0,probe=0,interval=INTERVAL_MS,forced_temp=-1,threshold=-1,heartbeat=0,report_mode=REPORT_AUTO; const char *forced_dev=NULL;
    for(int i=1;i<argc;i++){
        if(!strcmp(argv[i],"--once"))once=1;
        else if(!strcmp(argv[i],"--probe"))probe=1;
        else if(!strcmp(argv[i],"--temp")&&i+1<argc){long n; if(parse_num(argv[++i],&n)){fprintf(stderr,"--temp: invalid number (0-99)\n");return 2;} forced_temp=(int)(n<0?0:(n>99?99:n));}
        else if(!strcmp(argv[i],"--threshold")&&i+1<argc){long n; if(parse_num(argv[++i],&n)){fprintf(stderr,"--threshold: invalid number\n");return 2;} if(n>999)n=999; if(n<-999)n=-999; threshold=(int)n;}
        else if(!strcmp(argv[i],"--heartbeat"))heartbeat=1;
        else if(!strcmp(argv[i],"--interval")&&i+1<argc){long n; if(parse_num(argv[++i],&n)){fprintf(stderr,"--interval: invalid number (ms)\n");return 2;} if(n<100)n=100; if(n>3600000)n=3600000; interval=(int)n;}
        else if(!strcmp(argv[i],"--device")&&i+1<argc){forced_dev=argv[++i];}
        else if(!strcmp(argv[i],"--report")&&i+1<argc){int m=parse_report(argv[++i]); if(m<0){fprintf(stderr,"--report: use auto, 11, 24 or both\n");return 2;} report_mode=m;}
        else if(!strcmp(argv[i],"-V")||!strcmp(argv[i],"--version")){printf("rise-mode-lcd %s\n",APP_VERSION);return 0;}
        else if(!strcmp(argv[i],"-h")||!strcmp(argv[i],"--help")){usage(argv[0]);return 0;}
        else{usage(argv[0]);return 2;}
    }
    if(probe){do_probe(report_mode);return 0;}

    char dev[PATH_MAX]; struct hid_desc hd; find_hidraw(forced_dev,dev,sizeof dev,&hd);
    int sz=hd.out_len?hd.out_len:REPORT_SIZE, fd=-1; unsigned long iter=0;

    if(once){
        int temp=forced_temp>=0?forced_temp:0; float t;
        if(forced_temp<0&&read_cpu_temp(&t)!=0)return log_msg("no cpu temp"),1;
        else if(forced_temp<0)temp=(int)(t+0.5f);
        if(!dev[0])return log_msg("device not found"),1;
        fd=open_hidraw(dev); if(fd<0)return log_msg("open %s: %s",dev,strerror(errno)),1;
        /* mark BEFORE writing so a daemon tick between the write and the mark
           cannot overwrite the value under test */
        mark_test();
        int r=send_temp(fd,sz,hd.out_id,temp,report_mode);
        if(r)log_msg("write failed"); else printf("%s: %d C\n",dev,temp);
        close(fd);
        return r?1:0;
    }

    if(interval<1000)log_msg("warning: --interval below 1000 ms can fight the panel's ~1 Hz latch");

    for(;;){
        if(g_shutdown) break;

        if(fd<0&&dev[0])fd=open_hidraw(dev);
        if(fd<0&&!dev[0]){find_hidraw(forced_dev,dev,sizeof dev,&hd); sz=hd.out_len?hd.out_len:REPORT_SIZE;}

        int temp=0, code=0; float t;
        if(forced_temp>=0)temp=forced_temp;
        else if(read_cpu_temp(&t)==0)temp=(int)(t+0.5f);
        else code=1;
        if(!code&&fd<0)code=2;
        if(!code&&(temp<0||temp>120))code=3;

        int blink = !code && ((threshold>=0&&temp>=threshold)||heartbeat);
        int show = display_next(code, temp, blink, iter);

        if(fd>=0&&!test_active()){
            if(send_temp(fd,sz,hd.out_id,show,report_mode)<0){close(fd);fd=-1;dev[0]=0;}
        }
        iter++;

        struct timespec ts={interval/1000,(long)(interval%1000)*1000000L};
        while(nanosleep(&ts,&ts)==-1 && errno==EINTR && !g_shutdown);
        if(g_shutdown) break;
    }

    if(fd>=0) close(fd);
    return 0;
}
