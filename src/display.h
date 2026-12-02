/* display.h — what value to put on the 7-segment panel this cycle */
#ifndef RML_DISPLAY_H
#define RML_DISPLAY_H

#include <stddef.h>

/* Value to send on this daemon cycle.
   code: 0 = normal, 1..3 = error E1..E3.
   blink: 1 when threshold/heartbeat should blink this cycle. */
int display_next(int code, int temp, int blink, unsigned long iter);

#endif
