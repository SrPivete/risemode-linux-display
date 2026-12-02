# Architecture

Single static binary, five small modules, zero runtime dependencies.

```
main.c ──► hid.c ──► /dev/hidrawN (USB HID, VID 0xAA88 PID 0x8666)
   │   └─► sensors.c ──► /sys/class/hwmon, /sys/class/thermal
   │   └─► display.c (blink policy, pure function)
   └─────► util.c (logging, sysfs reads)
```

## Modules

| Module | Responsibility | Notes |
|--------|----------------|-------|
| `main.c` | CLI parsing, probe, daemon loop, test lock | Orchestration only; no protocol or sensor knowledge |
| `hid.c` | Device discovery, HID report-descriptor parser, report writes, `--report` modes | The descriptor announces an 11-byte output report; byte[1] = temp 0-99. `--report 24/both` exercise the reverse-engineered variant; `both` tries 24 first, then the descriptor |
| `sensors.c` | CPU temperature | Intel: average of `Core N` (`coretemp`). AMD: `Tdie`/`Tccd` max, `Tctl` fallback (`k10temp`/`zenpower`). Falls back to thermal zones |
| `display.c` | Value to show per cycle | Pure function of `(code, temp, blink, iter)` — trivial to unit-test |
| `util.c` | `log_msg`, tolerant/strict sysfs readers | Cross-cutting helpers |

## Panel behavior (learned on real hardware)

- The panel **latches at ~1 Hz**. Writes faster than that fight the display's own refresh and render an illegible mix. Every visual effect therefore toggles once per loop iteration (default 1s). This matches the official driver: its WinForms timer ticks every 1000 ms and writes every tick, with no change detection (see [`OFFICIAL-BEHAVIOR.md`](OFFICIAL-BEHAVIOR.md)).
- Sending `0` does **not** blank the mirrored LED panel (`00` stays lit, 12 of 14 segments) — error blinks alternate `88`↔`11` for maximum segment contrast (14 vs 4).
- Error codes are told apart by rhythm, not pattern: E1 toggles every 1s, E2 every 2s, E3 every 3s. The exact code also goes to the journal via `--probe`.
- A boot animation was tried and removed: at 12 ms/step the panel flickered; at 30 ms/step it was too slow to be worth it.

## See also

- [`OFFICIAL-BEHAVIOR.md`](OFFICIAL-BEHAVIOR.md) — REA findings on the official Windows driver: 1 Hz timer, `tifPipe` architecture and packet layout.

## Build

`make` or `./build.sh` compile `src/*.c` with `-Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2`. `make test` runs the pure-helper tests (display policy, parsers, report layout). CI compiles every push to `main` with Zig (`x86_64-linux-musl`), runs `make test`, and every tag publishes a release with static binary, `.deb`, `.rpm` and `SHA256SUMS`.

## Delivery constraints

- `install.sh` is intentionally a single file: the delivery model is `curl | bash`. Do not split it.
- The `.deb`/`.rpm` payloads live under `packaging/` and are version-sed at CI time from the release tag.
