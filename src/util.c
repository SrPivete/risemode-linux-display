#define _GNU_SOURCE
#include "util.h"

#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

void log_msg(const char *fmt, ...)
{
    va_list ap; va_start(ap, fmt);
    vfprintf(stderr, fmt, ap); va_end(ap);
    fputc('\n', stderr);
}

int read_file(const char *path, char *buf, size_t n)
{
    if (n == 0) return -1;
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    ssize_t r = read(fd, buf, n - 1);
    close(fd);
    if (r <= 0) return -1;
    buf[r] = '\0';
    while (r && (buf[r-1]=='\n'||buf[r-1]=='\r'||buf[r-1]==' '||buf[r-1]=='\t')) buf[--r] = '\0';
    return (int)r;
}

long read_long(const char *path, long def)
{
    char b[64]; char *e;
    if (read_file(path, b, sizeof b) < 0) return def;
    errno = 0;
    long v = strtol(b, &e, 10);
    return (e == b || errno) ? def : v;
}

int parse_num(const char *s, long *out)
{
    char *e; if(!s||!*s)return -1; errno=0;
    long v=strtol(s,&e,10);
    if(e==s||*e!='\0'||errno==ERANGE)return -1;
    *out=v; return 0;
}
