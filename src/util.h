/* util.h — logging and sysfs file helpers shared across modules */
#ifndef RML_UTIL_H
#define RML_UTIL_H

#include <stddef.h>

/* log to stderr (journal under systemd, console on the CLI) */
void log_msg(const char *fmt, ...);

/* read a small sysfs file; trims trailing whitespace; returns len or -1 */
int read_file(const char *path, char *buf, size_t n);

/* tolerant strtol on a sysfs file; returns def on any failure */
long read_long(const char *path, long def);

/* strict strtol: whole string must parse; 0 ok, -1 error */
int parse_num(const char *s, long *out);

/* "tempN_input" -> N; -1 when the file is not a temperature reading
   (tempN_crit, tempN_max, tempN_crit_alarm... must NOT match). */
int temp_input_index(const char *name);

#endif
