#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "display.h"
#include "hid.h"
#include "sensors.h"
#include "util.h"

static int failures;

#define CHECK(cond) do { \
    if (!(cond)) { \
        fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond); \
        failures++; \
    } \
} while (0)

static void test_display(void)
{
    CHECK(display_next(0, 42, 0, 0) == 42);
    CHECK(display_next(0, 42, 1, 0) == 42);
    CHECK(display_next(0, 42, 1, 1) == 0);
    CHECK(display_next(0, 42, 1, 2) == 42);

    CHECK(display_next(1, 42, 0, 0) == 88);
    CHECK(display_next(1, 42, 0, 1) == 11);
    CHECK(display_next(2, 42, 0, 1) == 88);
    CHECK(display_next(2, 42, 0, 2) == 11);
    CHECK(display_next(3, 42, 0, 2) == 88);
    CHECK(display_next(3, 42, 0, 3) == 11);
}

static void test_util(void)
{
    long v = 0;
    CHECK(parse_num("42", &v) == 0 && v == 42);
    CHECK(parse_num("-7", &v) == 0 && v == -7);
    CHECK(parse_num("4x", &v) == -1);
    CHECK(parse_num("", &v) == -1);
    CHECK(parse_num("99999999999999999999", &v) == -1);

    char path[] = "/tmp/rml-test-XXXXXX";
    int fd = mkstemp(path);
    CHECK(fd >= 0);
    if (fd >= 0) {
        CHECK(write(fd, "42\n", 3) == 3);
        close(fd);

        char buf[16];
        CHECK(read_file(path, buf, sizeof buf) == 2);
        CHECK(strcmp(buf, "42") == 0);
        CHECK(read_file(path, buf, 0) == -1);
        CHECK(read_long(path, -1) == 42);
        unlink(path);
    }
    CHECK(read_long("/nonexistent-rml-test", -7) == -7);
}

static void test_hid(void)
{
    CHECK(parse_report("auto") == REPORT_AUTO);
    CHECK(parse_report("desc") == REPORT_DESC);
    CHECK(parse_report("11") == REPORT_DESC);
    CHECK(parse_report("24") == REPORT_24);
    CHECK(parse_report("both") == REPORT_BOTH);
    CHECK(parse_report("x") == -1);

    CHECK(is_cpu_hwmon("coretemp"));
    CHECK(is_cpu_hwmon("k10temp"));
    CHECK(is_cpu_hwmon("zenpower"));
    CHECK(is_cpu_hwmon("cpu_thermal"));
    CHECK(!is_cpu_hwmon("acpitz"));

    int p[2] = {-1, -1};
    CHECK(pipe(p) == 0);
    if (p[0] >= 0) {
        unsigned char buf[REPORT_SIZE];

        CHECK(send_temp(p[1], 11, 1, 42, REPORT_24) == 0);
        CHECK(read(p[0], buf, sizeof buf) == REPORT_SIZE);
        CHECK(buf[0] == 1 && buf[1] == 42 && buf[2] == 0);

        CHECK(send_temp(p[1], 11, 0, 120, REPORT_24) == 0);
        CHECK(read(p[0], buf, sizeof buf) == REPORT_SIZE);
        CHECK(buf[0] == 99 && buf[1] == 0);

        /* descriptor report (11 bytes announced): id present -> 11 bytes */
        CHECK(send_temp(p[1], 11, 1, 42, REPORT_DESC) == 0);
        CHECK(read(p[0], buf, sizeof buf) == 11);
        CHECK(buf[0] == 1 && buf[1] == 42 && buf[2] == 0);

        /* no report id: payload only -> desc-1 bytes */
        CHECK(send_temp(p[1], 11, 0, 42, REPORT_DESC) == 0);
        CHECK(read(p[0], buf, sizeof buf) == 10);
        CHECK(buf[0] == 42 && buf[1] == 0);

        /* auto prefers the shorter descriptor report when it fits */
        CHECK(send_temp(p[1], 11, 1, 42, REPORT_AUTO) == 0);
        CHECK(read(p[0], buf, sizeof buf) == 11);
        CHECK(buf[0] == 1 && buf[1] == 42);

        /* both succeeds with the 24-byte write on a pipe */
        CHECK(send_temp(p[1], 11, 1, 42, REPORT_BOTH) == 0);
        CHECK(read(p[0], buf, sizeof buf) == REPORT_SIZE);
        CHECK(buf[0] == 1 && buf[1] == 42);

        close(p[0]);
        close(p[1]);
    }
}

int main(void)
{
    test_display();
    test_util();
    test_hid();

    if (failures) {
        fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    puts("ok: core tests");
    return 0;
}
