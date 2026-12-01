#!/bin/bash
# install.sh — Rise Mode Linux Display Daemon
# Modo interativo: ./install.sh
# Modo automático: curl -sSL ... | bash

set -euo pipefail

# ===== INTERACTIVE MODE DETECTION =====
# Se está num terminal real, usa menu interativo
# Se é pipe (curl | bash), roda instalação direta
if [[ -t 0 ]]; then
    INTERACTIVE=1
else
    INTERACTIVE=0
fi

# Permite forçar modo
[[ "${1:-}" == "--interactive" ]] && INTERACTIVE=1
[[ "${1:-}" == "--non-interactive" ]] && INTERACTIVE=0

# ===== CONFIG =====
REPO="SrPivete/risemode-linux-display"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
UDEV_RULE="/etc/udev/rules.d/99-rise-mode-lcd.rules"
AUTOSTART_DIR="$HOME/.config/autostart"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

log() { echo -e "\033[1;32m[*] $*\033[0m"; }
warn() { echo -e "\033[1;33m[!] $*\033[0m"; }
err() { echo -e "\033[1;31m[✗] $*\033[0m" >&2; }

need_root() {
    if [[ $EUID -ne 0 ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

detect_distro() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        echo "$ID"
    else
        echo "unknown"
    fi
}

install_deps() {
    local distro=$(detect_distro)
    log "Detectado: $distro — instalando dependências..."

    case "$distro" in
        ubuntu|debian|linuxmint|pop)
            need_root apt-get update -qq
            need_root apt-get install -y -qq \
                build-essential pkg-config \
                libayatana-appindicator3-dev \
                libgtk-3-dev \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        fedora|rhel|centos|rocky|almalinux)
            need_root dnf install -y -q \
                gcc pkgconf-pkg-config \
                libappindicator-gtk3-devel \
                gtk3-devel \
                appimagetool \
                fuse-libs \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        arch|manjaro|endeavouros)
            need_root pacman -Sy --noconfirm --needed \
                base-devel pkgconf \
                libayatana-appindicator \
                gtk3 \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        opensuse*)
            need_root zypper install -y -q \
                gcc pkg-config \
                libayatana-appindicator3-devel \
                gtk3-devel \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        *)
            warn "Distro não reconhecida. Instale manualmente: build-essential, libayatana-appindicator3-dev, gtk3, appimagetool, fuse2"
            ;;
    esac
}

download_binary() {
    local target="$1"
    local url="https://github.com/SrPivete/risemode-linux-display/releases/latest/download/${target}"
    log "Baixando ${target}..."
    
    # Try curl first, fallback to wget
    if command -v curl >/dev/null 2>&1; then
        curl -sSL "$url" -o "${INSTALL_DIR}/${target}" || {
            err "Falha ao baixar. Verifique releases no GitHub."
            return 1
        }
    elif command -v wget >/dev/null 2>&1; then
        wget -q "$url" -O "${INSTALL_DIR}/${target}" || {
            err "Falha ao baixar. Verifique releases no GitHub."
            return 1
        }
    else
        err "Nem curl nem wget encontrados. Instale um dos dois."
        return 1
    fi
    
    chmod +x "${INSTALL_DIR}/${target}"
}

install_udev() {
    log "Instalando regra udev..."
    need_root tee /etc/udev/rules.d/99-rise-mode-lcd.rules >/dev/null <<'EOF'
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"
EOF
    need_root udevadm control --reload
    need_root udevadm trigger --subsystem-match=hidraw
    log "Regra udev instalada"
}

install_systemd() {
    mkdir -p "$SERVICE_DIR"
    local bin_path="${INSTALL_DIR}/${BIN}"
    cat > "${SERVICE_DIR}/rise-mode-lcd.service" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
Documentation=https://github.com/SrPivete/risemode-linux-display
After=graphical-session.target

[Service]
Type=simple
ExecStart=${bin_path} --tray
Restart=always
RestartSec=2
Environment=DISPLAY=:0

[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable --now rise-mode-lcd
    log "Systemd user service instalado e ativado"
}

install_autostart() {
    mkdir -p "$AUTOSTART_DIR"
    cat > "${AUTOSTART_DIR}/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Comment=CPU temperature on Rise Mode Aura Ice display
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Autostart criado"
}

# ===== CORE FUNCTIONS =====
REPO="SrPivete/risemode-linux-display"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
UDEV_RULE="/etc/udev/rules.d/99-rise-mode-lcd.rules"
AUTOSTART_DIR="$HOME/.config/autostart"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

cmd_install() {
    log "=== Instalando Rise Mode Linux Display ==="
    mkdir -p "$INSTALL_DIR" "$SERVICE_DIR" "$AUTOSTART_DIR"

    install_deps
    download_binary "$BIN"
    download_binary "$BIN_DEBUG" || warn "Debug binary não encontrado"
    install_udev
    install_systemd
    install_autostart

    log "=== Instalação concluída ==="
    echo ""
    echo "Comandos: ${INSTALL_DIR}/${BIN} --probe | --threshold 80 --heartbeat"
    echo "Daemon inicia automaticamente no login."
    [[ $INTERACTIVE -eq 1 ]] && pause
}

cmd_update() {
    log "=== Atualizando ==="
    download_binary "$BIN"
    download_binary "$BIN_DEBUG" || warn "Debug binary não encontrado"
    systemctl --user restart rise-mode-lcd 2>/dev/null || true
    log "Atualizado."
    [[ $INTERACTIVE -eq 1 ]] && pause
}

cmd_uninstall() {
    log "=== Desinstalando ==="
    systemctl --user disable --now rise-mode-lcd 2>/dev/null || true
    rm -f "${SERVICE_DIR}/rise-mode-lcd.service"
    rm -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop"
    rm -f "${INSTALL_DIR}/${BIN}"
    rm -f "${INSTALL_DIR}/${BIN_DEBUG}"
    need_root rm -f /etc/udev/rules.d/99-rise-mode-lcd.rules
    need_root udevadm control --reload
    need_root udevadm trigger --subsystem-match=hidraw
    systemctl --user daemon-reload
    log "Desinstalado."
    [[ $INTERACTIVE -eq 1 ]] && pause
}

cmd_doctor() {
    log "=== Diagnóstico ==="
    echo ""

    log "1. USB..."
    if lsusb | grep -qi "aa88:8666"; then
        echo "   ✓ $(lsusb | grep -i aa88:8666 | head -1)"
    else
        echo "   ✗ Não encontrado (VID:AA88 PID:8666)"
    fi

    echo ""
    log "2. hidraw..."
    if ls /dev/hidraw* >/dev/null 2>&1; then
        for h in /dev/hidraw*; do
            if udevadm info -q property -n "$h" 2>/dev/null | grep -q "ID_VENDOR_ID=aa88"; then
                echo "   ✓ $h"
                udevadm info -q property -n "$h" 2>/dev/null | grep -E "HID_|ID_"
            fi
        done
    else
        echo "   ✗ Nenhum hidraw"
    fi

    echo ""
    log "3. Sensores CPU..."
    if [[ -d /sys/class/hwmon ]]; then
        for d in /sys/class/hwmon/hwmon*; do
            name=$(cat "$d/name" 2>/dev/null || echo "?")
            if [[ "$name" =~ ^(coretemp|k10temp|zenpower)$ ]]; then
                echo "   ✓ $d ($name)"
                for t in "$d"/temp*_input; do
                    [[ -f "$t" ]] || continue
                    label=$(cat "${t/_input/_label}" 2>/dev/null || echo "")
                    val=$(cat "$t" 2>/dev/null)
                    echo "      - ${label:-$(basename $t)}: $((val/1000))°C"
                done
            fi
        done
    else
        echo "   ✗ hwmon indisponível"
    fi

    echo ""
    log "4. Instalação..."
    [[ -f "${INSTALL_DIR}/${BIN}" ]] && echo "   ✓ ${INSTALL_DIR}/${BIN}" || echo "   ✗ Binário ausente"
    [[ -f /etc/udev/rules.d/99-rise-mode-lcd.rules ]] && echo "   ✓ Udev" || echo "   ✗ Udev ausente"
    systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1 && echo "   ✓ Systemd" || echo "   ✗ Systemd"
    [[ -f "$HOME/.config/autostart/rise-mode-lcd.desktop" ]] && echo "   ✓ Autostart" || echo "   ✗ Autostart"

    echo ""
    log "5. Teste display (42°C)..."
    [[ -f "${INSTALL_DIR}/${BIN}" ]] && sudo "${INSTALL_DIR}/${BIN}" --temp 42 --once 2>&1 | head -3
    [[ $INTERACTIVE -eq 1 ]] && pause
}

cmd_test_temp() {
    echo -n "Temperatura (0-99) [Enter=42]: "
    read -r temp
    temp=${temp:-42}
    if ! [[ "$temp" =~ ^[0-9]+$ ]] || [[ $temp -lt 0 ]] || [[ $temp -gt 99 ]]; then
        err "Inválido: $temp (0-99)"
        pause
        return
    fi
    [[ -f "${INSTALL_DIR}/${BIN}" ]] || { err "Não instalado"; pause; return; }
    log "Enviando ${temp}°C..."
    sudo "${INSTALL_DIR}/${BIN}" --temp "$temp" --once
    pause
}

cmd_enable() {
    systemctl --user enable --now rise-mode-lcd
    mkdir -p "$HOME/.config/autostart"
    cat > "$HOME/.config/autostart/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Auto-start habilitado."
    pause
}

cmd_disable() {
    systemctl --user disable --now rise-mode-lcd 2>/dev/null || true
    rm -f "$HOME/.config/autostart/rise-mode-lcd.desktop"
    log "Auto-start desabilitado."
    pause
}

pause() {
    [[ $INTERACTIVE -eq 1 ]] && read -rp "Pressione Enter para continuar..." _
}

show_menu() {
    clear
    echo -e "\033[1;36m"
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║        Rise Mode Linux Display — Gerenciador v1.0.0          ║"
    echo "║         Rise Mode Aura Ice / Husky 7-seg Display             ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo -e "\033[0m"
    echo ""
    echo "  1) 📦 Instalação Completa"
    echo "  2) 🔄 Atualizar"
    echo "  3) 🗑️  Desinstalar"
    echo "  4) 🩺 Diagnóstico (doctor)"
    echo "  5) 🌡️  Testar Temperatura"
    echo "  6) ✅ Habilitar Auto-Start"
    echo "  7) ❌ Desabilitar Auto-Start"
    echo "  8) ℹ️  Status"
    echo "  0) 🚪 Sair"
    echo ""
}

main_loop() {
    while true; do
        show_menu
        echo -n "Escolha [0-8]: "
        read -r choice
        
        case "$choice" in
            1) cmd_install ;;
            2) cmd_update ;;
            3) 
                echo -n "Confirmar? [s/N]: "
                read -r confirm
                [[ "$confirm" =~ ^[sS]$ ]] && cmd_uninstall
                ;;
            4) cmd_doctor ;;
            5) 
                echo -n "Temperatura [Enter=42]: "
                read -r temp
                temp=${temp:-42}
                if [[ "$temp" =~ ^[0-9]+$ ]] && [[ $temp -ge 0 ]] && [[ $temp -le 99 ]]; then
                    [[ -f "${INSTALL_DIR}/${BIN}" ]] && sudo "${INSTALL_DIR}/${BIN}" --temp "$temp" --once || err "Não instalado"
                else
                    err "Inválido"
                fi
                pause
                ;;
            6) cmd_enable ;;
            7) cmd_disable ;;
            8) 
                log "=== Status ==="
                [[ -f "${INSTALL_DIR}/${BIN}" ]] && echo "✓ Binário" || echo "✗ Binário"
                [[ -f /etc/udev/rules.d/99-rise-mode-lcd.rules ]] && echo "✓ Udev" || echo "✗ Udev"
                systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1 && echo "✓ Systemd" || echo "✗ Systemd"
                [[ -f "$HOME/.config/autostart/rise-mode-lcd.desktop" ]] && echo "✓ Autostart" || echo "✗ Autostart"
                pause
                ;;
            0) log "Saindo..."; exit 0 ;;
            *) warn "Inválido"; sleep 1 ;;
        esac
    done
}

# ===== ENTRY POINT =====
REPO="SrPivete/risemode-linux-display"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
AUTOSTART_DIR="$HOME/.config/autostart"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

log() { echo -e "\033[1;32m[*] $*\033[0m"; }
warn() { echo -e "\033[1;33m[!] $*\033[0m"; }
err() { echo -e "\033[1;31m[✗] $*\033[0m" >&2; }

need_root() {
    if [[ $EUID -ne 0 ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

detect_distro() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        echo "$ID"
    else
        echo "unknown"
    fi
}

INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
AUTOSTART_DIR="$HOME/.config/autostart"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

# Non-interactive mode (curl | bash) -> auto install
if [[ $INTERACTIVE -eq 0 ]]; then
    log "Modo automático — instalando..."
    cmd_install
    exit 0
fi

# Interactive mode
log "Rise Mode Linux Display v1.0.0"
log "Repo: https://github.com/SrPivete/risemode-linux-display"
echo ""
main_loop