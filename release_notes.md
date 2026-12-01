## Rise Mode Linux Display v1.0.1

Daemon Linux para mostrar temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID (VID:AA88 PID:8666).

### ✨ Features
- Lê temperatura CPU (Intel `coretemp`, AMD `k10temp`/`zenpower`) — **média dos cores** no Intel
- Envia o report do descritor HID (11 bytes nesta unidade; `--report 24`/`both` para diagnosticar variantes), byte[1] = °C (0-99)
- Binário estático **zero dependências** (musl libc, ~68 KB)
- Modo daemon (systemd user service + udev rule)
- Alertas visuais: `--threshold 80` (pisca 2Hz) + `--heartbeat` (pisca 1Hz watchdog)
- Boot animation: velocímetro 00→99→00
- Erros no display: pisca `88` em padrões E1 (sensor), E2 (USB) e E3 (temp inválida)

### 📦 Downloads
| Arquivo | Uso |
|---------|-----|
| `rise-mode-lcd-x86_64` | **Produção** (static, headless, 68 KB) |
| `rise-mode-lcd-x86_64-debug` | Debug com símbolos (1.6 MB) |
| `install.sh` | Instalação 1-linha (binário + udev + systemd) |

### 🚀 Instalação Rápida
```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

O instalador usa o binário da release; se o asset não existir, compila `src/main.c` automaticamente.
Para o menu interativo: baixe o `install.sh` e rode `bash install.sh`.

> **Teste manual:** o `--once` pausa o daemon por 5s; para garantir, pare antes (`systemctl --user stop rise-mode-lcd`). Se o display não mudar, teste `--report 11`, `--report 24` e `--report both`. Em VM sem `coretemp`/`k10temp`, o daemon pisca `88` (E1); use bare metal para a temperatura real.

### 🛠 Correções (v1.0.1)
- Corrige a leitura de temperatura que podia descartar núcleos após um label ausente (`errno` não zerado no `strtol`).
- Prioriza o report de 11 bytes anunciado pelo descritor; `--report 24` e `--report both` testam a variante da engenharia reversa.
- `--device hidrawN` (sem `/dev/`) agora é aceito.
- Instalador mais enxuto: detecção por gerenciador de pacotes, `doctor` reutiliza o `--probe`, `enable` reutiliza o serviço systemd.
- Workflow publica os três assets automaticamente a cada tag.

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

### 📄 License
MIT
