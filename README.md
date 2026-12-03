# risemode-linux-display

[![Release](https://img.shields.io/github/v/release/SrPivete/risemode-linux-display?label=release)](https://github.com/SrPivete/risemode-linux-display/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/SrPivete/risemode-linux-display/build.yml?branch=main)](https://github.com/SrPivete/risemode-linux-display/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-Linux-blue)

Linux daemon that shows the **CPU temperature** on the 7-segment display of the **Rise Mode Aura Ice / Husky** water cooler via USB HID.

**Languages:** [Português](README.pt-BR.md) | English (this file)

**Documentation:** [Wiki](https://github.com/SrPivete/risemode-linux-display/wiki) | [Official behavior](docs/OFFICIAL-BEHAVIOR.md) | [Architecture](docs/ARCHITECTURE.md)

> **Stable:** **1.0.0 is the first stable release**, validated on real hardware (Husky Glacier 240 / Xeon E5-2697A v4 bare metal). Earlier 0.x releases remain available on the [releases page](https://github.com/SrPivete/risemode-linux-display/releases) as pre-releases.

## About

This project was born from **reverse engineering** of the official Windows software ("Rise Mode Temp CPU Driver R2.2") using **REA (Reverse Engineering Analyzer)** from the [morluto/rea](https://github.com/morluto/rea) GitHub repository. The protocol comes from the original driver; architecture and code were developed with AI assistance ([OpenCode](https://opencode.ai) using Free models) and **validated on real hardware** by a human.

Timing and packet details recovered from the original driver are documented in [`docs/OFFICIAL-BEHAVIOR.md`](docs/OFFICIAL-BEHAVIOR.md).

## Features

- **Real CPU temperature**: Intel uses the average of `Core N` (`coretemp`); AMD uses `Tdie`/`Tccd`, with `Tctl` as fallback (`k10temp`/`zenpower`)
- **HID protocol**: sends the descriptor report (11 bytes on this unit, byte 1 = temperature); `--report 24`/`both` to diagnose variants — device `0xAA88:0x8666` (0-99 °C)
- **Zero runtime dependencies**: static C11 binary (musl), no GTK, no tray
- **Two installation modes**: user (`~/.local/bin` + systemd user) and system (`/usr/bin` + systemd system)
- **Visual alerts**: `--threshold 80` and `--heartbeat` blink by alternating temp and 0 every 1s
- **Display errors**: alternates `88` and `11` (max segment contrast; the panel latches at ~1 Hz) with a rate per error — E1 toggles every 1s (missing sensor), E2 every 2s (missing USB), E3 every 3s (invalid temperature); the exact code shows in `--probe`/journal

## Supported CPUs & systems

| CPU family | Sensor source | Status |
|---|---|---|
| **Intel** (`coretemp`) | Average of the `Core N` channels (falls back to `Package id 0`) | **Validated on bare metal** — Xeon E5-2697A v4, 90 s all-thread stress vs `sensors`/`btop`: daemon = core average on every sample |
| **AMD** (`k10temp`, `zenpower`) | `Tdie` → `Tccd` (hottest chiplet) → `Tctl` | **Supported by code, awaiting community reports** |
| Other / VMs | `/sys/class/thermal` zones (`x86_pkg_temp`) | Fallback path (VMs usually have no real CPU sensor — use `--temp`) |
| ARM64 (`aarch64`) | hardware-dependent (no `coretemp`/`k10temp` on ARM) | **Alpha build provided** — binary compiles and starts on ARM64 Linux (startup/probe tested on Orange Pi 3B / RK3566); driving the display from ARM is not a project focus |

**System**: x86_64 Linux (stable; `.deb`, `.rpm` or standalone) and an **aarch64 (ARM64) alpha binary**. ARM testers: please file a [compatibility report](https://github.com/SrPivete/risemode-linux-display/issues/new/choose).

## Hardware & compatibility

Developed and **tested on real hardware** with the **Husky Glacier 240 mm ARGB (HWT600PT)** — the unit below, with the numeric CPU temperature display on the pump block:

<p align="center">
  <img src="docs/media/husky-glacier-240.jpg" alt="Husky Glacier 240 mm ARGB with the numeric temperature display showing 35 °C" width="420">
  <br><sub>Photo: store listing (Kabum).</sub>
</p>

**The story:** the dev unit shipped with the **Husky** brand software, which didn't work well; the community pointed to the **Rise Mode** driver as the one that worked — and that is the software this project reverse engineered. In practice **Rise Mode and Husky share the same display hardware** (USB HID `0xAA88:0x8666`), so this daemon **works on any Rise Mode or Husky air cooler or water cooler that has the numeric CPU temperature display** — e.g. the Rise Mode Aura Ice family listed on the [official support page](https://risemode.com/suporte) (RM-WAI-01-ARGB through RM-WAIB-04-ARGB).

> Only the Husky Glacier 240 mm (HWT600PT) is validated end-to-end. If another model works (or doesn't) for you, please open an issue so this list stays honest.

References: [Husky Glacier 240 mm HWT600PT — Kabum](https://www.kabum.com.br/produto/593863/water-cooler-husky-glacier-iluminacao-argb-240mm-amd-e-intel-preto-hwt600pt) · [Rise Mode — support & downloads](https://risemode.com/suporte)

## Project layout

```
src/
  main.c      — CLI parsing, probe, daemon loop (orchestration only)
  hid.c/.h    — device discovery, HID descriptor parsing, report writes
  sensors.c/.h— CPU temperature (hwmon + thermal zone fallback)
  display.c/.h— blink policy against the panel's ~1 Hz latch
  util.c/.h   — logging and sysfs file helpers
install.sh    — universal installer (kept as a single file on purpose: curl | bash)
packaging/    — .deb and .rpm payloads
docs/         — architecture notes and official-driver analysis
```

## Installation

### User mode (default) — `~/.local/bin` + systemd user

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

### System mode (recommended for servers/bare metal) — `/usr/bin` + systemd system

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

> `raw.githubusercontent.com` may cache for a few minutes. For the immediate latest version, use `git clone` (below).

### Cloning the repository

```bash
git clone https://github.com/SrPivete/risemode-linux-display
cd risemode-linux-display
sudo ./install.sh install --system   # system mode
./install.sh install                 # user mode
```

### Interactive menu

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh -o install.sh
bash install.sh
```

The menu allows installing, updating, uninstalling, diagnosing, testing the temperature, and toggling auto-start.

### .deb and .rpm packages

#### Debian/Ubuntu (.deb)

```bash
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/1.0.0/rise-mode-lcd_1.0.0-1_amd64.deb -o rise-mode-lcd.deb
sudo dpkg -i rise-mode-lcd.deb
sudo apt-get install -f   # if a dependency is missing
```

#### Fedora/RHEL (.rpm)

```bash
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/1.0.0/rise-mode-lcd-1.0.0-1.x86_64.rpm -o rise-mode-lcd.rpm
sudo dnf install -y rise-mode-lcd.rpm
```

The packages install the binary to `/usr/bin/rise-mode-lcd-x86_64`, the udev rule and the systemd service, and start everything automatically. After installing, log out/in (or `sudo udevadm trigger`) so the display works without sudo.

> **VM vs bare metal:** USB passthrough allows testing the display on a VM with `--temp`, but VMs usually don't expose `coretemp`/`k10temp` (`--probe` shows only `AC`). For real temperature, use bare metal.

## Usage

```bash
# Quick test (fixed 42°C) — stop the daemon first, it overwrites every 1s
systemctl --user stop rise-mode-lcd
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once
systemctl --user start rise-mode-lcd

# Sensor and hidraw diagnosis
~/.local/bin/rise-mode-lcd-x86_64 --probe

# If the display doesn't change, test the report size with the daemon stopped
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 11
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 24
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report both

# Daemon with thermal alert + watchdog
~/.local/bin/rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Custom interval (2000 ms; below 1000 can fight the panel latch) / force a specific hidraw
~/.local/bin/rise-mode-lcd-x86_64 --interval 2000
~/.local/bin/rise-mode-lcd-x86_64 --device hidraw3
```

### Available flags

| Flag | Description |
|------|-------------|
| `--once` | Sends one report and exits |
| `--probe` | Lists hwmon sensors and hidraw interfaces |
| `--temp N` | Fixed temperature 0-99 (test/VM) |
| `--threshold N` | Blinks when CPU is at N°C or more |
| `--heartbeat` | Blinks as a watchdog |
| `--interval MS` | Update interval (default 1000 ms; below 1000 can fight the panel's ~1 Hz latch) |
| `--device NAME` | Forces a hidraw (e.g. `hidraw1`, without `/dev/`) |
| `--report MODE` | `auto` (default), `11` (descriptor), `24`, or `both` (`24`, then descriptor if it fails) — protocol diagnosis |
| `-V, --version` | Prints the version |
| `-h, --help` | Help |

> The display shows **0-99 °C**; out-of-range values are clamped. The "C" on the panel is fixed and not controlled by the software.

### Verifying downloads

Every release ships a `SHA256SUMS` file with checksums for all assets:

```bash
sha256sum -c <(grep -E 'deb|rpm|x86_64$' SHA256SUMS)
```

Release assets are also **attested by GitHub Actions** (build provenance signed by the CI identity — no keys to manage, nothing to lose). To confirm an artifact was built by this repository's workflow:

```bash
gh attestation verify rise-mode-lcd-x86_64 -R SrPivete/risemode-linux-display
```

## Management via `install.sh`

```bash
./install.sh install         # installs everything (user mode)
./install.sh install --system  # installs everything (system mode, /usr/bin)
./install.sh update          # updates the binary and restarts the service
./install.sh uninstall       # removes binary, udev, service and autostart
./install.sh doctor          # full diagnosis
./install.sh enable          # enables auto-start
./install.sh disable         # disables auto-start
./install.sh status          # shows current state (auto-detects mode)
./install.sh test 42         # sends 42°C once
```

Add `--system` to any command to operate in system mode. With no arguments and in a terminal, opens the interactive menu.

## Diagnosis (`doctor`)

Checks: installed binary, USB device `AA88:8666`, `/dev/hidraw*` interface and permissions, CPU sensors (`coretemp`/`k10temp`/`zenpower`), udev rule, systemd/autostart service, and a test send at 42°C.

## Requirements

- Linux with `hidraw` support (kernel 4.x+)
- `coretemp` (Intel) or `k10temp` (AMD) loaded
- systemd (user or system)
- udev rule installed for rootless device access
- `usbutils` optional (`lsusb` command) for diagnosis

## Known issues

| Problem | Solution |
|---------|----------|
| `device not found` | Close the Rise Mode app on Windows before VM passthrough. Check `lsusb` and `ls /dev/hidraw*` |
| `Permission denied` | Run the installer and log out/in to apply the udev rule; for an immediate test, use `sudo ... --once` |
| `no CPU temperature sensor found` | `sudo modprobe coretemp` (Intel) or `sudo modprobe k10temp` (AMD). On a VM use `--temp` only to test the display |
| Display blinks 88/11 slowly | No CPU sensor (VM) — the daemon blinks E1 on purpose. `--once` pauses the daemon for 5s; stop the service for fixed-value tests |
| `--probe` shows `desc=11` | It is the HID descriptor size of this unit and the default send mode (`auto` falls back to 24 if the kernel refuses) |
| Display doesn't change | Run `--probe`; if there are two hidraw nodes, force with `--device`. Test `--report 11`, `24` and `both` with the daemon stopped |
| OpenRGB conflict | Close OpenRGB or configure it to ignore the device |
| Old service with `--tray` | Run `./install.sh install` again; the installer rewrites the unit |

## Local build

```bash
make            # requires a C compiler
make test       # unit tests for the pure helpers
./build.sh      # same sources, tries static linking (musl/glibc)
```

Both compile `src/*.c` with `-Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2`; `make test` covers the display policy, parsers and report layout. Manual build:

```bash
cc -std=c11 -O2 -static -o rise-mode-lcd src/*.c
```

## License

MIT — see [LICENSE](LICENSE).

## Credits

- **Reverse engineering**: [REA (Reverse Engineering Analyzer)](https://github.com/morluto/rea), applied to the Windows driver "Rise Mode Temp CPU Driver R2.2"
- **HID protocol**: recovered via static/dynamic analysis of `SendTemp.exe` + `MainForm.Timer_Tick`
- **Development**: AI assisted via [OpenCode](https://opencode.ai) with Free models + human validation on real hardware
- **Tested hardware**: Husky Glacier 240 mm ARGB (HWT600PT) — display USB HID `0xAA88:0x8666`, shared by the Rise Mode / Husky numeric-display coolers

