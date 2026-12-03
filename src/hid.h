/* hid.h — USB HID transport for the Rise Mode display (VID 0xAA88, PID 0x8666) */
#ifndef RML_HID_H
#define RML_HID_H

#include <stddef.h>
#include <stdint.h>

#define VID 0xAA88
#define PID 0x8666
#define REPORT_SIZE 24

struct hid_desc { int out_len, out_id; };

enum { REPORT_AUTO=0, REPORT_DESC=1, REPORT_24=2, REPORT_BOTH=3 };

/* Checks the hidraw uevent against the target VID/PID and reads its report
   descriptor. Returns 1 when sys is the display; dev gets "/dev/hidrawN". */
int get_hid_info(const char *sys, char *dev, size_t dn, struct hid_desc *hd);

/* Pure HID report-descriptor parser (testable): fills r->out_len (bytes to
   write, report-id slot included) and r->out_id (0 when the descriptor has
   no report ID). Exported for the unit tests. */
void parse_hid_desc(const uint8_t *d, size_t n, struct hid_desc *r);

/* Finds the display hidraw (largest output report wins); forced = a hidraw
   name without /dev/. Returns 1 and fills dev/hd, 0 if not found. */
int find_hidraw(const char *forced, char *dev, size_t dn, struct hid_desc *hd);

/* Opens the hidraw node for writing; O_RDWR with O_WRONLY fallback. */
int open_hidraw(const char *dev);

/* Sends temp (clamped 0-99) using the chosen report mode; 0 ok, -1 error. */
int send_temp(int fd, int sz, int id, int temp, int mode);

const char *report_name(int mode);

/* strict --report parser; -1 on unknown mode */
int parse_report(const char *s);

#endif
