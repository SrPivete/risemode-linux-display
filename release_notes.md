## Rise Mode Linux Display v1.0.0

Daemon Linux para mostrar temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID (VID:AA88 PID:8666).

### ✨ Features
- Lê temperatura CPU (Intel `coretemp`, AMD `k10temp`/`zenpower`) — **média dos cores** no Intel
- Envia via HID report 24 bytes (byte[1] = °C, 0-99)
- Binário estático **zero dependências** (musl libc, ~1.6 MB)
- Modo daemon (systemd user service + udev rule)
- Alertas visuais: `--threshold 80` (pisca 2Hz) + `--heartbeat` (pisca 1Hz watchdog)
- Boot animation: velocímetro 00→99→00
- Códigos de erro no display: E1=sensor, E2=USB, E3=temp inválida

### 📦 Downloads
| Arquivo | Uso |
|---------|-----|
| `rise-mode-lcd-x86_64` | **Produção** (static, headless, 1.6 MB) |
| `rise-mode-lcd-x86_64-debug` | Debug com símbolos (5.2 MB) |
| `install.sh` | Instalação 1-linha (udev + systemd + autostart) |

### 🚀 Instalação Rápida
```bash
curl -sSL https://github.com/SrPivete/risemode-linux-display/releases/latest/download/install.sh | bash
```

### 🛠 Dependências para Compilar
**Ubuntu/Debian:** `sudo apt install build-essential pkg-config libayatana-appindicator3-dev libgtk-3-dev appimagetool libfuse2`
**Fedora:** `sudo dnf install gcc pkgconf-pkg-config libappindicator-gtk3-devel gtk3-devel appimagetool fuse-libs`
**Arch:** `sudo pacman -S base-devel pkgconf libayatana-appindicator gtk3 appimagetool libfuse2`

### 📋 Requisitos Runtime
- Linux kernel 4.0+ com `hidraw`
- Módulos `coretemp` (Intel) ou `k10temp` (AMD)
- Udev rule para acesso sem root (instalada via `--install`)

### 📄 License
MIT