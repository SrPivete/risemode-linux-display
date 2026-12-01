## Rise Mode Linux Display v0.1.0

Daemon Linux para mostrar temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID (VID:AA88 PID:8666).

### ✨ Features
- Lê temperatura CPU (Intel `coretemp`, AMD `k10temp`/`zenpower`) — **média dos cores** no Intel
- Envia o report do descritor HID (11 bytes nesta unidade; `--report 24`/`both` para diagnosticar variantes), byte[1] = °C (0-99)
- Binário estático **zero dependências** (musl libc, ~70 KB)
- **Dois modos de instalação**: user (`~/.local/bin` + systemd user) e system (`/usr/bin` + systemd system)
- Alertas visuais: `--threshold 80` (pisca 2Hz) + `--heartbeat` (pisca 1Hz watchdog)
- Boot animation: velocímetro 00→99→00
- Erros no display: pisca `88` em padrões E1 (sensor), E2 (USB) e E3 (temp inválida)

### 📦 Downloads
| Arquivo | Uso |
|---------|-----|
| `rise-mode-lcd-x86_64` | **Produção** (static, headless, 70 KB) |
| `rise-mode-lcd-x86_64-debug` | Debug com símbolos (1.6 MB) |
| `install.sh` | Instalação 1-linha (binário + udev + systemd user/system) |

### 🚀 Instalação Rápida
```bash
# Modo user (padrão)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash

# Modo system (recomendado bare metal)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

O instalador usa o binário da release; se o asset não existir, compila `src/main.c` automaticamente.
Para o menu interativo: baixe o `install.sh` e rode `bash install.sh`.

> **Teste manual:** o `--once` pausa o daemon por 5s; para garantir, pare antes (`systemctl --user stop rise-mode-lcd` ou `sudo systemctl stop rise-mode-lcd`). Se o display não mudar, teste `--report 11`, `--report 24` e `--report both`. Em VM sem `coretemp`/`k10temp`, o daemon pisca `88` (E1); use bare metal para a temperatura real.

### 🛠 Correções (v0.1.0)
- Adiciona flag `--system` para instalação system-wide (`/usr/bin` + systemd system service)
- `have_systemd_system()` verifica systemd do sistema (não user session)
- `status` e `doctor` auto-detectam modo de instalação
- `install.sh` valida ELF antes de instalar, fallback compila se release indisponível
- **Hardening**: temp file race fix (O_EXCL, per-user), signal handling (SIGTERM/SIGINT), EINTR retry, SHA256 verify, build hardening flags (-fstack-protector-strong, _FORTIFY_SOURCE=2)
- Report ID handling: only sends report ID byte if device declares one

### 🛠 Correções (v0.0.2)
- Corrige a leitura de temperatura que podia descartar núcleos após um label ausente (`errno` não zerado no `strtol`).
- Prioriza o report de 11 bytes anunciado pelo descritor; `--report 24` e `--report both` testam a variante da engenharia reversa.
- `--device hidrawN` (sem `/dev/`) agora é aceito.
- Instalador mais enxuto: detecção por gerenciador de pacotes, `doctor` reutiliza o `--probe`, `enable` reutiliza o serviço systemd.
- Workflow publica os três assets automaticamente a cada tag.

### 🛠 Correções (v0.0.1)
- Lançamento inicial: daemon Linux para display Rise Mode Aura Ice/Husky
- Protocolo HID reversado (VID:AA88 PID:8666, byte[1]=temp 0-99°C)
- Leitura de temp CPU: Intel (média cores) / AMD (Tdie/Tccd > Tctl)
- Instalação via systemd user service + udev rule
- Binário estático C11 (musl), zero dependências runtime

### 🛠 Dependências para Compilar
Apenas um compilador C. O instalador baixa `build-essential`/`gcc` se precisar compilar.

**Ubuntu/Debian:** `sudo apt install build-essential`
**Fedora:** `sudo dnf install gcc glibc-devel`
**Arch:** `sudo pacman -S gcc`
**openSUSE:** `sudo zypper install gcc glibc-devel`

### 📋 Requisitos Runtime
- Linux kernel 4.0+ com `hidraw`
- Módulos `coretemp` (Intel) ou `k10temp` (AMD)
- Udev rule para acesso sem root (instalada pelo `install.sh` ou `--install`)
- systemd (user ou system)

### 📄 License
MIT