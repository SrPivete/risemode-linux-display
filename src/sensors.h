/* sensors.h — CPU temperature from hwmon, with a thermal-zone fallback */
#ifndef RML_SENSORS_H
#define RML_SENSORS_H

/* true for the hwmon drivers this daemon understands as "the CPU" */
int is_cpu_hwmon(const char *name);

/* CPU temperature in °C; 0 ok, -1 no sensor found.
   Intel: average of Core N (coretemp). AMD: Tdie/Tccd, Tctl fallback. */
int read_cpu_temp(float *out);

#endif
