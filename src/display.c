#include "display.h"

/* The panel latches at ~1 Hz (hardware, confirmed on a real unit): frames
   faster than that fight the display's own refresh and become an illegible
   mix. Everything toggles once per loop iteration (1s). Errors use 88<->11
   (max segment contrast — sending 0 does not blank the mirrored panel) and
   are told apart by rhythm: E1 toggles every 1s, E2 every 2s, E3 every 3s.
   The exact code shows in --probe/journal. */

int display_next(int code, int temp, int blink, unsigned long iter)
{
    if (code) return ((iter / (unsigned long)code) % 2) ? 11 : 88; /* E1:1s E2:2s E3:3s */
    if (blink) return (iter % 2) ? 0 : temp;
    return temp;
}
