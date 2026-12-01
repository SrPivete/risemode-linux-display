# risemode-linux-display

Daemon Linux para mostrar a temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID.

Linux daemon to show CPU temperature on the **Rise Mode Aura Ice / Husky** water cooler 7-segment display via USB HID.

---

## 🌍 Idioma / Language

**Português:** Documentação completa abaixo em português.

**English:** Full documentation below in English.

---

## 📖 Sobre / About

> **Origem:** este projeto nasceu da **engenharia reversa** do software oficial Windows ("Rise Mode Temp CPU Driver R2.2") usando **REA (Reverse Engineering Analyzer)** do repositório **morluto/rea** no GitHub. O protocolo veio do driver original da Rise Mode; arquitetura e código foram desenvolvidos com IA assistida e **validados em hardware real** por um humano.

> **Origin:** This project was born from **reverse engineering** of the official Windows software ("Rise Mode Temp CPU Driver R2.2") using **REA (Reverse Engineering Analyzer)** from the GitHub repository **morluto/rea**. The protocol comes from the original Rise Mode driver; architecture and code were developed with AI assistance and **validated on real hardware** by a human.

> **Desenvolvido com:** [OpenCode](https://opencode.ai) usando **modelos Free** (modelos de código aberto/livre disponíveis no OpenCode).

> **Developed with:** [OpenCode](https://opencode.ai) using **Free models** (free/open models available on OpenCode).

---

## ✨ Recursos / Features

- **Temperatura real da CPU**: Intel usa a média dos `Core N` (`coretemp`); AMD usa `Tdie`/`Tccd`, com `Tctl` como fallback (`k10temp`/`zenpower`).
- **Protocolo HID**: envia o report do descritor HID (11 bytes nesta unidade, byte 1 = temperatura) e tem `--report 24`/`both` para testar variantes; dispositivo `0xAA88:0x8666` (0-99 °C).
- **Zero dependências em runtime**: binário C11 estático (musl), sem GTK, sem tray.
- **Dois modos de instalação**:
  - **User mode** (padrão): `~/.local/bin`, systemd user service, autostart .desktop
  - **System mode** (`--system`): `/usr/bin`, systemd **system service** (multi-user.target)
- **Alertas visuais**: `--threshold 80` pisca quando a CPU passa do limite; `--heartbeat` pisca 1 Hz como watchdog.
- **Animação de boot**: velocímetro 00→99→00 ao iniciar.
- **Erros visuais**: display pisca `88` em padrões E1/E2/E3 (sensor ausente, USB ausente, temperatura inválida).
- **Instalação em 1 comando**, com instalação automática do compilador e fallback que compila o código-fonte se a release ainda não existir.

- **Real CPU temperature**: Intel uses average of `Core N` (`coretemp`); AMD uses `Tdie`/`Tccd`, with `Tctl` as fallback (`k10temp`/`zenpower`).
- **HID Protocol**: sends descriptor HID report (11 bytes on this unit, byte 1 = temperature) and has `--report 24`/`both` to test variants; device `0xAA88:0x8666` (0-99 °C).
- **Zero runtime dependencies**: static C11 binary (musl), no GTK, no tray.
- **Two installation modes**:
  - **User mode** (default): `~/.local/bin`, systemd user service, autostart .desktop
  - **System mode** (`--system`): `/usr/bin`, systemd **system service** (multi-user.target)
- **Visual alerts**: `--threshold 80` blinks when CPU passes limit; `--heartbeat` blinks 1 Hz as watchdog.
- **Boot animation**: speedometer 00→99→00 at start.
- **Visual errors**: display blinks `88` in patterns E1/E2/E3 (missing sensor, missing USB, invalid temperature).
- **1-command installation**, with automatic compiler installation and fallback that compiles source code if release doesn't exist yet.

---

## 🚀 Instalação / Installation

### Modo User (padrão) — `~/.local/bin` + systemd user

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

### User mode (default) — `~/.local/bin` + systemd user

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

### Modo System (recomendado para servidores/bare metal) — `/usr/bin` + systemd system

```bash
# Requer sudo
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

### System mode (recommended for servers/bare metal) — `/usr/bin` + systemd system

```bash
# Requires sudo
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

> **Nota:** o `raw.githubusercontent.com` pode ter cache de alguns minutos. Se a versão não for a mais recente, use o método com `git clone`:
> **Note:** `raw.githubusercontent.com` may have cache for a few minutes. If version is not the latest, use `git clone` method:

```bash
git clone https://github.com/SrPivete/risemode-linux-display
cd risemode-linux-display
sudo ./install.sh install --system   # modo system
./install.sh install                 # modo user
```

### Menu interativo / Interactive menu

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh -o install.sh
bash install.sh
```

O menu permite instalar, atualizar, desinstalar, diagnosticar, testar a temperatura e ligar/desligar o auto-start.
The menu allows installing, updating, uninstalling, diagnosing, testing temperature, and enabling/disabling auto-start.

### Pacotes .deb e .rpm / .deb and .rpm packages

#### Debian/Ubuntu (.deb)

```bash
# Baixe o pacote .deb da release
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/0.2.8/rise-mode-lcd_0.2.8-1_amd64.deb -o rise-mode-lcd.deb

# Instale (instala dependências, configura udev + systemd, inicia o serviço)
sudo dpkg -i rise-mode-lcd.deb

# Se faltar dependência:
sudo apt-get install -f
```

#### Fedora/RHEL (.rpm)

```bash
# Baixe o pacote .rpm da release
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/0.2.8/rise-mode-lcd-0.2.8-1.x86_64.rpm -o rise-mode-lcd.rpm

# Instale (instala dependências, configura udev + systemd, inicia o serviço)
sudo dnf install -y rise-mode-lcd.rpm
```

O que os pacotes fazem automaticamente:
- Instalam o binário em `/usr/bin/rise-mode-lcd-x86_64`
- Instalam a regra udev em `/etc/udev/rules.d/99-rise-mode-lcd.rules`
- Instalam o serviço systemd em `/etc/systemd/system/rise-mode-lcd.service`
- Habilitam e iniciam o serviço no boot
- Configuram acesso ao dispositivo USB sem root (via udev `TAG+="uaccess"`)

Após instalar, basta fazer logout/login (ou `sudo udevadm trigger`) para o display funcionar sem sudo.

> **VM x bare metal:** o passthrough USB permite testar o display na VM com `--temp`, mas a VM normalmente não expõe `coretemp`/`k10temp` (o `--probe` mostra só `AC`). Para ler a temperatura real da CPU, use **bare metal**.
> **VM vs bare metal:** USB passthrough allows testing display on VM with `--temp`, but VM normally doesn't expose `coretemp`/`k10temp` (`--probe` shows only `AC`). To read real CPU temperature, use **bare metal**.

---

## 📦 Release v0.2.8

| Asset | Descrição / Description |
|-------|-------------------------|
| `rise-mode-lcd-x86_64` | **Produção** — estático, headless, ~61 KB |
| `rise-mode-lcd-x86_64-debug` | Debug — símbolos, ~1.5 MB |
| `install.sh` | Instalador universal (Debian/Ubuntu/Fedora/Arch/openSUSE) |
| `rise-mode-lcd_0.2.8-1_amd64.deb` | Pacote Debian/Ubuntu — instala dependências, udev + systemd |
| `rise-mode-lcd-0.2.8-1.x86_64.rpm` | Pacote Fedora/RHEL — instala dependências, udev + systemd |
| `rise-mode-lcd-x86_64` | **Production** — static, headless, ~61 KB |
| `rise-mode-lcd-x86_64-debug` | Debug — symbols, ~1.5 MB |
| `install.sh` | Universal installer (Debian/Ubuntu/Fedora/Arch/openSUSE) |
| `rise-mode-lcd_0.2.8-1_amd64.deb` | Debian/Ubuntu package — installs deps, udev + systemd |
| `rise-mode-lcd-0.2.8-1.x86_64.rpm` | Fedora/RHEL package — installs deps, udev + systemd |

---

## 🎮 Uso / Usage

```bash
# Teste rápido (valor fixo 42°C)
# Pare o daemon antes (ele sobrescreve a cada 1s)
# Modo user:
systemctl --user stop rise-mode-lcd
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once
systemctl --user start rise-mode-lcd

# Modo system:
sudo systemctl stop rise-mode-lcd
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once
sudo systemctl start rise-mode-lcd
```

```bash
# Quick test (fixed value 42°C)
# Stop daemon first (it overwrites every 1s)
# User mode:
systemctl --user stop rise-mode-lcd
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once
systemctl --user start rise-mode-lcd

# System mode:
sudo systemctl stop rise-mode-lcd
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once
sudo systemctl start rise-mode-lcd
```

```bash
# Diagnóstico de sensores e hidraw
/usr/bin/rise-mode-lcd-x86_64 --probe

# Se o display não mudar, teste o tamanho do report com o daemon parado
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 11
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 24
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report both
```

```bash
# Sensor and hidraw diagnosis
/usr/bin/rise-mode-lcd-x86_64 --probe

# If display doesn't change, test report size with daemon stopped
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 11
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 24
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report both
```

```bash
# Daemon com alerta térmico + watchdog
/usr/bin/rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Intervalo customizado (500 ms)
/usr/bin/rise-mode-lcd-x86_64 --interval 500

# Forçar um hidraw específico (sem /dev/)
/usr/bin/rise-mode-lcd-x86_64 --device hidraw3
```

```bash
# Daemon with thermal alert + watchdog
/usr/bin/rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Custom interval (500 ms)
/usr/bin/rise-mode-lcd-x86_64 --interval 500

# Force a specific hidraw (without /dev/)
/usr/bin/rise-mode-lcd-x86_64 --device hidraw3
```

### Flags disponíveis / Available flags

| Flag | Descrição / Description |
|------|-------------------------|
| `--once` | Envia um relatório e sai / Sends one report and exits |
| `--probe` | Lista sensores hwmon e interfaces hidraw / Lists hwmon sensors and hidraw interfaces |
| `--temp N` | Temperatura fixa 0-99 (teste/VM) / Fixed temperature 0-99 (test/VM) |
| `--threshold N` | Pisca quando a CPU estiver em N°C ou mais / Blinks when CPU is at N°C or more |
| `--heartbeat` | Pisca 1 Hz (watchdog visual) / Blinks 1 Hz (visual watchdog) |
| `--interval MS` | Intervalo de atualização (padrão 1000 ms) / Update interval (default 1000 ms) |
| `--device NAME` | Força um hidraw (ex.: `hidraw1`, sem `/dev/`) / Forces a hidraw (e.g. `hidraw1`, without `/dev/`) |
| `--report MODE` | `auto` (padrão), `11` (descritor), `24` ou `both` — diagnóstico do protocolo / `auto` (default), `11` (descriptor), `24` or `both` — protocol diagnosis |
| `--install` | Instala apenas udev + autostart (sem systemd) / Installs only udev + autostart (without systemd) |
| `--uninstall` | Remove udev + autostart / Removes udev + autostart |
| `-h, --help` | Ajuda / Help |

> O display mostra **0-99 °C**; valores fora da faixa são limitados. O "C" do painel é fixo e não é controlado pelo software.
> Display shows **0-99 °C**; values outside range are clamped. The "C" on the panel is fixed and not controlled by software.

---

## ⚙️ Gerenciamento via `install.sh` / Management via `install.sh`

```bash
./install.sh install         # instala tudo (modo user)
./install.sh install --system  # instala tudo (modo system, /usr/bin)
./install.sh update          # atualiza o binário e reinicia o serviço
./install.sh uninstall       # remove binário, udev, serviço e autostart
./install.sh doctor          # diagnóstico completo
./install.sh enable          # liga o auto-start
./install.sh disable         # desliga o auto-start
./install.sh status          # mostra o estado atual (auto-detecta modo)
./install.sh test 42         # envia 42°C uma vez
```

```bash
./install.sh install         # installs everything (user mode)
./install.sh install --system  # installs everything (system mode, /usr/bin)
./install.sh update          # updates binary and restarts service
./install.sh uninstall       # removes binary, udev, service and autostart
./install.sh doctor          # complete diagnosis
./install.sh enable          # enables auto-start
./install.sh disable         # disables auto-start
./install.sh status          # shows current state (auto-detects mode)
./install.sh test 42         # sends 42°C once
```

Adicione `--system` a qualquer comando para operar no modo system:
Add `--system` to any command to operate in system mode:

```bash
./install.sh status --system
./install.sh doctor --system
./install.sh update --system
./install.sh uninstall --system
```

Sem argumentos e em um terminal, abre o menu interativo.
No arguments and in a terminal, opens interactive menu.

---

## 🩺 Diagnóstico (`doctor`) / Diagnosis (`doctor`)

```bash
./install.sh doctor
# ou modo system:
./install.sh doctor --system
```

```bash
./install.sh doctor
# or system mode:
./install.sh doctor --system
```

Verifica:
- binário instalado e executável;
- dispositivo USB `AA88:8666`;
- interface `/dev/hidraw*` correspondente e permissão de acesso;
- driver e sensores da CPU (`coretemp` / `k10temp` / `zenpower`);
- regra udev, serviço systemd e autostart;
- envio de teste a 42°C.

Checks:
- binary installed and executable;
- USB device `AA88:8666`;
- corresponding `/dev/hidraw*` interface and access permission;
- CPU driver and sensors (`coretemp` / `k10temp` / `zenpower`);
- udev rule, systemd service and autostart;
- test send at 42°C.

---

## 📋 Requisitos / Requirements

- Linux com suporte a `hidraw` (kernel 4.x+);
- `coretemp` (Intel) ou `k10temp` (AMD) carregado;
- systemd (user ou system);
- regra udev instalada para acessar o dispositivo sem root;
- `usbutils` opcional (comando `lsusb`) para diagnóstico.

- Linux with `hidraw` support (kernel 4.x+);
- `coretemp` (Intel) or `k10temp` (AMD) loaded;
- systemd (user or system);
- udev rule installed to access device without root;
- `usbutils` optional (command `lsusb`) for diagnosis.

---

## 🐛 Problemas conhecidos / Known issues

| Problema / Problem | Solução / Solution |
|--------------------|-------------------|
| `device not found` | Feche o app da Rise Mode no Windows antes do passthrough da VM. Confira `lsusb` e `ls /dev/hidraw*` / Close Rise Mode app on Windows before VM passthrough. Check `lsusb` and `ls /dev/hidraw*` |
| `Permission denied` | Rode o instalador e faça logout/login para aplicar a regra udev; para testar na hora, use `sudo ... --once` / Run installer and log out/in to apply udev rule; to test immediately, use `sudo ... --once` |
| `no CPU temperature sensor found` | `sudo modprobe coretemp` (Intel) ou `sudo modprobe k10temp` (AMD). Em VM use `--temp` só para testar o display / `sudo modprobe coretemp` (Intel) or `sudo modprobe k10temp` (AMD). On VM use `--temp` only to test display |
| Display fica em 0 | O daemon reescreve a cada 1s. O `--once` pausa o daemon por 5s; se ainda ficar, pare o serviço (`systemctl --user stop rise-mode-lcd` ou `sudo systemctl stop rise-mode-lcd`). Em VM sem sensor, o daemon pisca `88` de propósito (E1) / Daemon overwrites every 1s. `--once` pauses daemon for 5s; if still stuck, stop service (`systemctl --user stop rise-mode-lcd` or `sudo systemctl stop rise-mode-lcd`). On VM without sensor, daemon blinks `88` on purpose (E1) |
| `--probe` mostra `out=11` | É o tamanho do descritor HID desta unidade e o modo padrão de envio (`envio=auto` usa 11 e cai para 24 se o kernel recusar). Teste `--report 24` e `--report both` com o daemon parado / It is the HID descriptor size of this unit and default send mode (`envio=auto` uses 11 and falls back to 24 if kernel rejects). Test `--report 24` and `--report both` with daemon stopped |
| Display não muda | Rode `--probe`; se houver dois nós hidraw, force com `--device`. Pare o daemon e teste `--report 11`, `--report 24` e `--report both` / Run `--probe`; if two hidraw nodes, force with `--device`. Stop daemon and test `--report 11`, `--report 24` and `--report both` |
| Fedora não mostra sensor | `sudo modprobe coretemp` (Intel) ou `k10temp` (AMD); confira `cat /sys/class/hwmon/hwmon*/name` / `sudo modprobe coretemp` (Intel) or `k10temp` (AMD); check `cat /sys/class/hwmon/hwmon*/name` |
| OpenRGB conflita | Feche o OpenRGB ou configure-o para ignorar o dispositivo / Close OpenRGB or configure it to ignore the device |
| `linha 1: Not: comando não encontrado` | Instalador antigo baixou a página 404 da release. Use o `install.sh` atual, que valida o ELF e compila se preciso / Old installer downloaded release 404 page. Use current `install.sh`, which validates ELF and compiles if needed |
| Serviço antigo com `--tray` | Rode `./install.sh install` novamente; o instalador reescreve a unit / Run `./install.sh install` again; installer rewrites the unit |

---

## 🔧 Compilação local / Local compilation

```bash
./build.sh
```

Gera:
- `dist/rise-mode-lcd-x86_64` (release)
- `dist/rise-mode-lcd-x86_64-debug` (debug)

```bash
./build.sh
```

Generates:
- `dist/rise-mode-lcd-x86_64` (release)
- `dist/rise-mode-lcd-x86_64-debug` (debug)

O script tenta link estático e cai para dinâmico se o sistema não tiver `libc.a`. Compilação manual:

```bash
cc -std=c11 -O2 -static -o rise-mode-lcd src/main.c
```

The script tries static link and falls back to dynamic if system doesn't have `libc.a`. Manual compilation:

```bash
cc -std=c11 -O2 -static -o rise-mode-lcd src/main.c
```

Não há dependência de GTK, AppIndicator ou FUSE.
No dependency on GTK, AppIndicator or FUSE.

---

## 📸 Placeholders para evidências / Evidence placeholders

> **Adicionar após os testes:**

```
![Display 42°C](docs/42c.jpg)
![Boot animation](docs/boot.gif)
![Threshold alert](docs/threshold.gif)
![Doctor output](docs/doctor.png)
```

> **Add after tests:**

```
![Display 42°C](docs/42c.jpg)
![Boot animation](docs/boot.gif)
![Threshold alert](docs/threshold.gif)
![Doctor output](docs/doctor.png)
```

---

## 📄 License

MIT — veja [LICENSE](LICENSE).
MIT — see [LICENSE](LICENSE).

---

## 🙏 Créditos / Credits

- **Engenharia reversa**: REA (Reverse Engineering Analyzer) no repositório **morluto/rea** do GitHub, aplicado ao driver Windows "Rise Mode Temp CPU Driver R2.2".
- **Protocolo HID**: recuperado via análise estática/dinâmica do `SendTemp.exe` + `MainForm.Timer_Tick`.
- **Temperatura da CPU**: lógica Intel (média dos cores) / AMD (Tdie/Tccd > Tctl) sobre `hwmon`.
- **Desenvolvimento**: IA assistida (arquitetura, código, scripts) via **OpenCode** com **modelos Free** + **validação humana em hardware real**.
- **Hardware testado**: Rise Mode Aura Ice / Husky 7-seg (VID `0xAA88`, PID `0x8666`).

- **Reverse engineering**: REA (Reverse Engineering Analyzer) from GitHub repository **morluto/rea**, applied to Windows driver "Rise Mode Temp CPU Driver R2.2".
- **HID Protocol**: recovered via static/dynamic analysis of `SendTemp.exe` + `MainForm.Timer_Tick`.
- **CPU Temperature**: Intel logic (core average) / AMD (Tdie/Tccd > Tctl) on `hwmon`.
- **Development**: AI assisted (architecture, code, scripts) via **OpenCode** with **Free models** + **human validation on real hardware**.
- **Tested hardware**: Rise Mode Aura Ice / Husky 7-seg (VID `0xAA88`, PID `0x8666`).