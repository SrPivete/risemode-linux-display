# risemode-linux-display

Daemon Linux para mostrar a temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID.

> **Origem:** Este projeto nasceu de **engenharia reversa** do software oficial Windows ("Rise Mode Temp CPU Driver R2.2") usando **REA (Reverse Engineering Analyzer)**. A base de conhecimento veio do driver original da Rise Mode, complementada por IA para arquitetura e testes, mas **validada 100% em hardware real** por mim (humano).

![Display funcionando](docs/demo.gif)
*Placeholder para GIF do display funcionando — 42°C no cooler*

![Boot animation](docs/boot.gif)
*Placeholder para GIF da animação de boot (velocímetro 00→99→00)*

---

## ✨ Features

- **Temperatura real**: Lê `coretemp` (Intel) / `k10temp` `zenpower` (AMD) — média dos cores no Intel, Tdie/Tctl no AMD
- **Protocolo HID**: Envia report 24 bytes (byte[1] = °C 0-99) no dispositivo `0xAA88:0x8666`
- **Zero dependências**: Binário estático musl (~1.6 MB) — roda em qualquer Linux
- **Daemon systemd**: Inicia no boot, restart automático, logs no journalctl
- **Alertas visuais**: `--threshold 80` pisca 2Hz se ≥ 80°C | `--heartbeat` pisca 1Hz (watchdog)
- **Boot animation**: Velocímetro 00→99→00 + 3 piscadas de confirmação
- **Códigos de erro no display**: E1=sensor, E2=USB, E3=temp inválida (padrão de piscadas)
- **Instalação 1-linha**: `curl -sSL .../install.sh | bash`

---

## 🚀 Instalação Rápida

```bash
# Opção 1: Script automático (baixa binário + configura tudo)
curl -sSL https://github.com/SrPivete/risemode-linux-display/releases/latest/download/install.sh | bash

# Opção 2: Manual
wget https://github.com/SrPivete/risemode-linux-display/releases/download/v1.0.0/rise-mode-lcd-x86_64
chmod +x rise-mode-lcd-x86_64
sudo ./rise-mode-lcd-x86_64 --install
```

> **Testado em:** Ubuntu 22.04+, Debian 12+, Fedora 38+, Arch Linux (kernel 6.x)

---

## 📦 Release v1.0.0

| Asset | Descrição |
|-------|-----------|
| `rise-mode-lcd-x86_64` | **Produção** — static, headless, 1.6 MB |
| `rise-mode-lcd-x86_64-debug` | Debug — símbolos + logs `[DEBUG]`, 5.2 MB |
| `install.sh` | Instalador universal (Ubuntu/Debian/Fedora/Arch) |

---

## 🛠 Dependências para Compilar

**Ubuntu / Debian / Linux Mint / Pop!_OS:**
```bash
sudo apt install build-essential pkg-config libayatana-appindicator3-dev libgtk-3-dev appimagetool libfuse2
```

**Fedora / RHEL / CentOS / Rocky / AlmaLinux:**
```bash
sudo dnf install gcc pkgconf-pkg-config libappindicator-gtk3-devel gtk3-devel appimagetool fuse-libs
```

**Arch / Manjaro / EndeavourOS:**
```bash
sudo pacman -S base-devel pkgconf libayatana-appindicator gtk3 appimagetool libfuse2
```

**openSUSE:**
```bash
sudo zypper install gcc pkg-config libayatana-appindicator3-devel gtk3-devel appimagetool libfuse2
```

---

## 🎮 Uso

```bash
# Teste rápido (valor fixo 42°C)
sudo ./rise-mode-lcd-x86_64 --temp 42 --once

# Diagnóstico completo
./rise-mode-lcd-x86_64 --probe

# Daemon com alerta térmico + watchdog
./rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Apenas headless (sem tray)
./rise-mode-lcd-x86_64 --headless

# Intervalo customizado (500ms)
./rise-mode-lcd-x86_64 --interval 500

# Forçar dispositivo hidraw específico
./rise-mode-lcd-x86_64 --device /dev/hidraw3
```

### Flags disponíveis

| Flag | Descrição |
|------|-----------|
| `--once` | Envia 1 relatório e sai |
| `--probe` | Lista sensores hwmon + hidraws |
| `--temp N` | Temperatura fixa 0-99 (VM/teste) |
| `--threshold N` | Pisca 2Hz se CPU ≥ N°C |
| `--heartbeat` | Pisca 1Hz (watchdog visual) |
| `--interval MS` | Intervalo de atualização (padrão 1000ms) |
| `--device PATH` | Força hidraw específico |
| `--install` | Instala udev + systemd + autostart |
| `--uninstall` | Remove tudo |
| `-h, --help` | Ajuda |

---

## 🩺 Diagnóstico (`doctor`)

```bash
./install.sh doctor
```

Verifica:
- Dispositivo USB (VID:AA88 PID:8666)
- Interface hidraw correspondente
- Sensores CPU (`coretemp`/`k10temp`/`zenpower`)
- Instalação (binário, udev, systemd, autostart)
- Teste de envio (42°C)

---

## ⚙️ Gerenciamento via `install.sh`

```bash
./install.sh install     # Instalação completa
./install.sh update      # Atualiza para última versão
./install.sh uninstall   # Remove tudo
./install.sh doctor      # Diagnóstico completo
./install.sh enable      # Habilita auto-start
./install.sh disable     # Desabilita auto-start
./install.sh version     # Versão instalada
```

---

## 📋 Requisitos Runtime

- Linux kernel 4.0+ com suporte `hidraw`
- Módulos `coretemp` (Intel) ou `k10temp` (AMD) carregados
- `systemd` (para daemon user service)
- Udev rule para acesso sem root (instalada via `--install`)

---

## 🐛 Problemas Conhecidos

| Problema | Solução |
|----------|---------|
| `device aa88:8666 not found` | Feche app Windows antes do passthrough VM. Verifique `lsusb` e `ls /dev/hidraw*` |
| `Permission denied` | Rode `--install` ou teste com `sudo` |
| `no CPU temperature sensor found` | `sudo modprobe coretemp` (Intel) ou `sudo modprobe k10temp` (AMD). Em VM use `--temp` |
| Tray não aparece no GNOME | Instale extensão AppIndicator (`gnome-shell-extension-appindicator`) ou use `--headless` |
| Display não muda | Rode `--probe`, confira `output=24`. Se 2 nós, force com `--device` |
| OpenRGB conflita | Feche OpenRGB ou configure para ignorar o dispositivo |

---

## 🔧 Compilação Local

```bash
# Build simples (headless static)
./build.sh

# Build completo + AppImage (precisa appimagetool)
./build-appimage.sh --debug
```

Gera:
- `dist/rise-mode-lcd-x86_64` (release)
- `dist/rise-mode-lcd-x86_64-debug` (debug)
- `rise-mode-lcd-x86_64.AppImage` (se appimagetool disponível)

---

## 📸 Placeholders para Evidências

> **Adicionar após testes:**

```
![Display 42°C](docs/42c.jpg)
![Boot animation](docs/boot.gif)
![Threshold alert](docs/threshold.gif)
![Doctor output](docs/doctor.png)
```

---

## 📄 License

MIT — veja [LICENSE](LICENSE)

---

## 🙏 Créditos

- **Engenharia reversa**: REA (Reverse Engineering Analyzer) no driver Windows "Rise Mode Temp CPU Driver R2.2"
- **Protocolo HID**: Recuperado via análise estática/dinâmica do `SendTemp.exe` + `MainForm.Timer_Tick`
- **Temperatura CPU**: Lógica Intel (média cores) / AMD (Tdie > Tctl) baseada em `hwmon` Linux
- **Desenvolvimento**: IA assistida (arquitetura, código, scripts) + **validação humana em hardware real**
- **Hardware testado**: Rise Mode Aura Ice / Husky 7-seg display (VID:AA88 PID:8666)