# Official driver behavior

Static reverse engineering of the official Windows software with REA. This
document records what the original driver does, so the Linux implementation can
be compared against facts instead of guesses.

## Artifacts

| File | SHA-256 | Role |
|------|---------|------|
| `Rise Mode Temp CPU Driver R2.2.exe` | `884109fda25eebbc66cd24dd848f0770b4b63ba0646437b243f7b5ae1b2f74f2` | WinForms UI, sensor polling, pipe server |
| `SendTemp.exe` | `22eb69171f1a270cbd476962e7c0dbe7d8b1b561b1c9849aca181f45441635aa` | Pipe client, HID writer |
| `CPU Server.exe` | `03ad4411047539dfada26c3581c5a7d75111b2336292ad73a68a1e1cbcd53fe8` | Windows service that starts `SendTemp.exe` |
| `Rise Mode Aura Ice ARGB - Software para Windows -8.0.exe` | `c07f925ada7bb7cd658a105a225a3b21bb2f122af121e9280284d65bd8289dbe` | Inno Setup 6.1.0 package containing byte-identical copies of the three files above |

The "Aura Ice ARGB 8.0" installer is **not** a second protocol or a newer
driver: its payload matches the installed R2.2 files hash for hash.

## Architecture

```
Rise Mode Temp CPU Driver R2.2.exe  (WinForms UI)
  |-- LibreHardwareMonitor fork: CPU/GPU/RAM/board sensors
  |-- System.Windows.Forms.Timer, Interval = 1000 ms
  |-- builds an 11-byte packet
  `-- NamedPipeServerStream("tifPipe", InOut, 1, Message)
                    |
                    v
              SendTemp.exe  (pipe client)
                |-- Read(buffer[24], 0, 24)
                `-- HID write to every device VID 0xAA88 / PID 0x8666
                    ^
CPU Server.exe  (service "Service1") starts SendTemp.exe at boot
```

The UI also starts `SendTemp.exe` itself when the process is not running, then
sleeps 100 ms and enables the timer. `CPU Server.exe` is only a service wrapper:
`OnStart` launches `SendTemp.exe`, `OnStop` kills it.

## Timing

- `MainForm.InitializeComponent` sets the timer interval to **1000 ms**.
- The UI also exposes an **Update Interval** menu: 250 ms, 500 ms, 1 s, 2 s,
  5 s and 10 s. The default is index 2 (1 s) and the choice is persisted as
  `updateIntervalMenuItem` in `LibreHardwareMonitor.config`. Values below 1 s
  exceed the panel's latch and reproduce the "fighting" behavior seen on real
  hardware.
- `MainForm.Timer_Tick` runs every tick: `GetPcInfo()` -> fill `btPipSnd` ->
  `m_pi.Write(btPipSnd, 0, 11)` -> redraw the UI.
- There is **no change detection**: the packet is written even when the
  temperature did not change. The `SendBytesToHid` helper in the UI assembly has
  no static caller in the assembly; the observed write path is the pipe plus
  `SendTemp.exe`.
- `SendTemp.exe` retries `Connect()` every **500 ms** while disconnected.
  Otherwise it blocks on `Read` and forwards each message immediately.

So the official refresh rate is **1 Hz**, with an extra 500 ms reconnect poll
only when the HID device is missing.

## Packet layout

| Index | Value |
|-------|-------|
| 0 | `0` (report ID / padding) |
| 1 | CPU temperature, integer °C (0-99) |
| 2 | GPU temperature |
| 3 | CPU usage % |
| 4 | Memory usage % |
| 5 | Board temperature |
| 6 | GPU usage % |
| 7-10 | `0` |

`SendTemp.exe` reads into a 24-byte buffer and passes the whole buffer to HID;
with the 11-byte UI packet, bytes 11-23 remain zero. The device accepts the
11-byte report this project uses. The 24-byte variant is available for
diagnostics through `--report 24`/`both`.

## What this means for this project

- `INTERVAL_MS 1000` is not a guess: it matches the official default. The
  official menu can go down to 250 ms, but that exceeds the panel latch and is
  exactly the regime this project avoids.
- No dedupe or change detection is needed; the official driver writes every
  second.
- The official software has no boot animation or transition effects. It just
  updates the number. The threshold blink, heartbeat and error rhythms in this
  project are additions, paced to the panel's ~1 Hz latch.
- The write path is one-way. The official UI also opens the HID device for
  input reports, but temperature display traffic only goes UI -> pipe ->
  `SendTemp.exe` -> HID.

## Evidence map

Tokens are build-local and only meaningful together with the artifact SHA-256
above.

| Method | Finding |
|--------|---------|
| `LibreHardwareMonitor.UI.MainForm.InitializeComponent` | `timer.Interval = 1000` |
| `LibreHardwareMonitor.UI.MainForm.Timer_Tick` | builds the 11-byte packet and writes it to the pipe |
| `LibreHardwareMonitor.UI.MainForm..ctor` | creates `tifPipe`, launches `SendTemp.exe`, enables the timer |
| `SendTemp.Program.Main` | reads the pipe and forwards each buffer to HID |
| `SendTemp.Program.InitialHid` | VID `0xAA88`, PID `0x8666` |
| `SendTemp.HIDInterface.Send` | copies the buffer and calls `Hid.Write` |
| `CPU_Server.CpuSer.OnStart` | service starts `SendTemp.exe` |

## Limitations

This is static IL inspection: no runtime instrumentation and no Windows HID
stack observation. The exact behavior of the 24-byte buffer on Windows was not
measured; the 11-byte report was validated on real hardware under Linux.
