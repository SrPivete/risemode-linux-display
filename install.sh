#!/bin/bash
# install.sh — Rise Mode Linux Display Daemon
# INTERATIVO: git clone ... && ./install.sh
# AUTOMÁTICO: curl -sSL ... | bash  OU  wget -qO- ... | bash

set -euo pipefail

# ===== CONFIG =====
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

need_root() { [[ $EUID -ne 0 ]] && sudo "$@" || "$@"; }
detect_distro() { . /etc/os-release 2>/dev/null && echo "$ID" || echo "unknown"; }

# ===== AUTO-DETECT MODE =====
# Se terminal interativo SEM args -> MENU
# Se pipe (curl|wget | bash) OU tem args -> AUTO
if [[ -t 0 && $# -eq 0 ]]; then
    INTERACTIVE=1
else
    INTERACTIVE=0
fi
for arg in "$@"; do
    case "$arg" in
        --interactive) INTERACTIVE=1 ;;
        --auto) INTERACTIVE=0 ;;
    esac
done

# ===== SHARED FUNCTIONS =====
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

need_root() { [[ $EUID -ne 0 ]] && sudo "$@" || "$@"; }
detect_distro() { . /etc/os-release 2>/dev/null && echo "$ID" || echo "unknown"; }

download_binary() {
    local target="$1" url="https://github.com/SrPivete/risemode-linux-display/releases/latest/download/${target}"
    log "Baixando ${target}..."
    if command -v curl >/dev/null; then curl -sSL "$url" -o "${INSTALL_DIR}/${target}"
    elif command -v wget >/dev/null; then wget -q "$url" -O "${INSTALL_DIR}/${target}"
    else err "curl ou wget necessário"; return 1; fi
    chmod +x "${INSTALL_DIR}/${target}"
}

install_deps() {
    local distro=$(detect_distro) SUDO="sudo"
    log "Detectado: $distro"
    case "$distro" in
        ubuntu|debian|linuxmint|pop) $SUDO apt-get update -qq && $SUDO apt-get install -y -qq build-essential pkg-config libayatana-appindicator3-dev libgtk-3-dev appimagetool libfuse2 ;;
        fedora|rhel|centos|rocky|almalinux) $SUDO dnf install -y -q gcc pkgconf-pkg-config libappindicator-gtk3-devel gtk3-devel appimagetool fuse-libs ;;
        arch|manjaro|endeavouros) $SUDO pacman -Sy --noconfirm --needed base-devel pkgconf libayatana-appindicator gtk3 appimagetool libfuse2 ;;
        opensuse*) $SUDO zypper install -y -q gcc pkg-config libayatana-appindicator3-devel gtk3-devel appimagetool libfuse2 ;;
        *) warn "Distro não reconhecida. Instale manualmente." ;;
    esac
}

install_udev() {
    log "Instalando udev..."
    need_root tee /etc/udev/rules.d/99-rise-mode-lcd.rules >/dev/null <<'EOF'
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"
EOF
    need_root udevadm control --reload
    need_root udevadm trigger --subsystem-match=hidraw
    log "Udev ok"
}

install_systemd() {
    mkdir -p "$SERVICE_DIR"
    local bin_path="${INSTALL_DIR}/${BIN}"
    cat > "${SERVICE_DIR}/rise-mode-lcd.service" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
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
    systemctl --user daemon-reload && systemctl --user enable --now rise-mode-lcd && log "Systemd ok"
}

install_autostart() {
    mkdir -p "$AUTOSTART_DIR"
    cat > "${AUTOSTART_DIR}/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Autostart ok"
}

pause() { read -rp $'\nPressione Enter para continuar...' _; }

# ===== AUTO MODE (curl|wget | bash or args) =====
if [[ $INTERACTIVE -eq 0 ]]; then
    log "Modo automático — instalando..."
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
    need_root() { [[ $EUID -ne 0 ]] && sudo "$@" || "$@"; }
    detect_distro() { . /etc/os-release 2>/dev/null && echo "$ID" || echo "unknown"; }

    log "=== Instalando Rise Mode Linux Display ==="
    mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user" "$HOME/.config/autostart"
    install_deps
    download_binary "rise-mode-lcd-x86_64"
    download_binary "rise-mode-lcd-x86_64-debug" || warn "Debug não encontrado"
    install_udev
    install_systemd
    install_autostart
    log "=== Concluído ==="
    echo "Use: ~/.local/bin/rise-mode-lcd-x86_64 --probe | --threshold 80 --heartbeat"
    exit 0
fi

# ===== SHARED FUNCTIONS (for auto mode) =====
INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
AUTOSTART_DIR="$HOME/.config/autostart"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

log() { echo -e "\033[1;32m[*] $*\033[0m"; }
warn() { echo -e "\033[1;33m[!] $*\033[0m"; }
err() { echo -e "\033[1;31m[✗] $*\033[0m" >&2; }
need_root() { [[ $EUID -ne 0 ]] && sudo "$@" || "$@"; }
detect_distro() { . /etc/os-release 2>/dev/null && echo "$ID" || echo "unknown"; }

download_binary() {
    local target="$1" url="https://github.com/SrPivete/risemode-linux-display/releases/latest/download/${target}"
    log "Baixando ${target}..."
    command -v curl >/dev/null && curl -sSL "$url" -o "${INSTALL_DIR}/${target}" || wget -q "$url" -O "${INSTALL_DIR}/${target}"
    chmod +x "${INSTALL_DIR}/${target}"
}

install_deps() {
    local distro=$(detect_distro) SUDO="sudo"
    log "Detectado: $distro"
    case "$distro" in
        ubuntu|debian|linuxmint|pop) $SUDO apt-get update -qq && $SUDO apt-get install -y -qq build-essential pkg-config libayatana-appindicator3-dev libgtk-3-dev appimagetool libfuse2 ;;
        fedora|rhel|centos|rocky|almalinux) $SUDO dnf install -y -q gcc pkgconf-pkg-config libappindicator-gtk3-devel gtk3-devel appimagetool fuse-libs ;;
        arch|manjaro|endeavouros) $SUDO pacman -Sy --noconfirm --needed base-devel pkgconf libayatana-appindicator gtk3 appimagetool libfuse2 ;;
        opensuse*) $SUDO zypper install -y -q gcc pkg-config libayatana-appindicator3-devel gtk3-devel appimagetool libfuse2 ;;
        *) warn "Distro não reconhecida" ;;
    esac
}
install_udev() { need_root tee /etc/udev/rules.d/99-rise-mode-lcd.rules >/dev/null <<<'SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"'; need_root udevadm control --reload; need_root udevadm trigger --subsystem-match=hidraw; log "Udev ok"; }
install_systemd() { mkdir -p "$SERVICE_DIR"; cat > "${SERVICE_DIR}/rise-mode-lcd.service" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
After=graphical-session.target
[Service]
Type=simple
ExecStart=${INSTALL_DIR}/${BIN} --tray
Restart=always
RestartSec=2
Environment=DISPLAY=:0
[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload && systemctl --user enable --now rise-mode-lcd && log "Systemd ok"; }
install_autostart() { mkdir -p "$AUTOSTART_DIR"; cat > "${AUTOSTART_DIR}/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Autostart ok"; }

# ===== INTERACTIVE MODE (./install.sh) =====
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
need_root() { [[ $EUID -ne 0 ]] && sudo "$@" || "$@"; }
detect_distro() { . /etc/os-release 2>/dev/null && echo "$ID" || echo "unknown"; }

INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
AUTOSTART_DIR="$HOME/.config/autostart"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
GITHUB_RELEASES="https://github.com/SrPivete/risemode-linux-display/releases"

download_binary() {
    local target="$1" url="https://github.com/SrPivete/risemode-linux-display/releases/latest/download/${target}"
    log "Baixando ${target}..."
    command -v curl >/dev/null && curl -sSL "$url" -o "${INSTALL_DIR}/${target}" || wget -q "$url" -O "${INSTALL_DIR}/${target}"
    chmod +x "${INSTALL_DIR}/${target}"
}

install_deps() {
    local distro=$(detect_distro) SUDO="sudo"
    log "Detectado: $distro"
    case "$distro" in
        ubuntu|debian|linuxmint|pop) $SUDO apt-get update -qq && $SUDO apt-get install -y -qq build-essential pkg-config libayatana-appindicator3-dev libgtk-3-dev appimagetool libfuse2 ;;
        fedora|rhel|centos|rocky|almalinux) $SUDO dnf install -y -q gcc pkgconf-pkg-config libappindicator-gtk3-devel gtk3-devel appimagetool fuse-libs ;;
        arch|manjaro|endeavouros) $SUDO pacman -Sy --noconfirm --needed base-devel pkgconf libayatana-appindicator gtk3 appimagetool libfuse2 ;;
        opensuse*) $SUDO zypper install -y -q gcc pkg-config libayatana-appindicator3-dev gtk3-devel appimagetool libfuse2 ;;
        *) warn "Distro não reconhecida" ;;
    esac
}
install_udev() { need_root tee /etc/udev/rules.d/99-rise-mode-lcd.rules >/dev/null <<<'SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"'; need_root udevadm control --reload; need_root udevadm trigger --subsystem-match=hidraw; log "Udev ok"; }
install_systemd() { mkdir -p "$SERVICE_DIR"; cat > "${SERVICE_DIR}/rise-mode-lcd.service" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
After=graphical-session.target
[Service]
Type=simple
ExecStart=${INSTALL_DIR}/${BIN} --tray
Restart=always
RestartSec=2
Environment=DISPLAY=:0
[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload && systemctl --user enable --now rise-mode-lcd && log "Systemd ok"; }
install_autostart() { mkdir -p "$AUTOSTART_DIR"; cat > "${AUTOSTART_DIR}/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Autostart ok"; }

cmd_install() { log "=== Instalando ==="; mkdir -p "$INSTALL_DIR" "$SERVICE_DIR" "$AUTOSTART_DIR"; install_deps; download_binary "$BIN"; download_binary "$BIN_DEBUG" || warn "Debug não encontrado"; install_udev; install_systemd; install_autostart; log "=== Concluído ==="; pause; }
cmd_update() { download_binary "$BIN"; download_binary "$BIN_DEBUG" || warn "Debug não encontrado"; systemctl --user restart rise-mode-lcd 2>/dev/null || true; log "Atualizado"; pause; }
cmd_uninstall() { systemctl --user disable --now rise-mode-lcd 2>/dev/null || true; rm -f "${SERVICE_DIR}/rise-mode-lcd.service" "${AUTOSTART_DIR}/rise-mode-lcd.desktop" "${INSTALL_DIR}/${BIN}" "${INSTALL_DIR}/${BIN_DEBUG}"; need_root rm -f /etc/udev/rules.d/99-rise-mode-lcd.rules; need_root udevadm control --reload; need_root udevadm trigger --subsystem-match=hidraw; systemctl --user daemon-reload; log "Desinstalado"; pause; }
cmd_doctor() { log "=== Diagnóstico ==="; echo; log "1. USB"; lsusb | grep -qi aa88:8666 && echo "   ✓ $(lsusb | grep -i aa88:8666 | head -1)" || echo "   ✗ Não encontrado"; echo; log "2. hidraw"; for h in /dev/hidraw*; do udevadm info -q property -n "$h" 2>/dev/null | grep -q ID_VENDOR_ID=aa88 && echo "   ✓ $h" && udevadm info -q property -n "$h" 2>/dev/null | grep -E "HID_|ID_"; done; echo; log "3. Sensores"; for d in /sys/class/hwmon/hwmon*; do name=$(cat "$d/name" 2>/dev/null || echo); [[ "$name" =~ ^(coretemp|k10temp|zenpower)$ ]] && echo "   ✓ $d ($name)" && for t in "$d"/temp*_input; do [[ -f "$t" ]] || continue; label=$(cat "${t/_input/_label}" 2>/dev/null || echo); val=$(cat "$t" 2>/dev/null); echo "      - ${label:-$(basename $t)}: $((val/1000))°C"; done; done; echo; log "4. Instalação"; [[ -f "${INSTALL_DIR}/${BIN}" ]] && echo "   ✓ Bin" || echo "   ✗ Bin"; [[ -f /etc/udev/rules.d/99-rise-mode-lcd.rules ]] && echo "   ✓ Udev" || echo "   ✗ Udev"; systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1 && echo "   ✓ Sys" || echo "   ✗ Sys"; [[ -f "$HOME/.config/autostart/rise-mode-lcd.desktop" ]] && echo "   ✓ Auto" || echo "   ✗ Auto"; echo; log "5. Teste 42°C"; sudo "${INSTALL_DIR}/${BIN}" --temp 42 --once 2>&1 | head -3; pause; }
cmd_test() { echo -n "Temp [Enter=42]: "; read -r t; t=${t:-42}; [[ "$t" =~ ^[0-9]+$ ]] && [[ $t -ge 0 ]] && [[ $t -le 99 ]] && sudo "${INSTALL_DIR}/${BIN}" --temp "$t" --once || err "Inválido"; pause; }
cmd_enable() { systemctl --user enable --now rise-mode-lcd; mkdir -p "$HOME/.config/autostart"; cat > "$HOME/.config/autostart/rise-mode-lcd.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Exec=${INSTALL_DIR}/${BIN} --tray
Icon=utilities-system-monitor
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Auto-start on"; pause; }
cmd_disable() { systemctl --user disable --now rise-mode-lcd 2>/dev/null || true; rm -f "$HOME/.config/autostart/rise-mode-lcd.desktop"; log "Auto-start off"; pause; }

main_loop() {
    while true; do
        clear
        echo -e "\033[1;36m╔══════════════════════════════════════════════════════════════╗"
        echo "║  Rise Mode Linux Display — Gerenciador v1.0.0               ║"
        echo "║  Rise Mode Aura Ice / Husky 7-seg Display                   ║"
        echo "╚══════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        echo "  1) Instalação Completa"
        echo "  2) Atualizar"
        echo "  3) Desinstalar"
        echo "  4) Diagnóstico (doctor)"
        echo "  5) Testar Temperatura"
        echo "  6) Habilitar Auto-Start"
        echo "  7) Desabilitar Auto-Start"
        echo "  8) Status"
        echo "  0) Sair"
        echo ""
        echo -n "Escolha [0-8]: "
        read -r choice
        case "$choice" in
            1) cmd_install ;;
            2) cmd_update ;;
            3) echo -n "Confirmar? [s/N]: "; read -r c; [[ "$c" =~ ^[sS]$ ]] && cmd_uninstall ;;
            4) cmd_doctor ;;
            5) echo -n "Temp [Enter=42]: "; read -r t; t=${t:-42}; [[ "$t" =~ ^[0-9]+$ ]] && [[ $t -ge 0 ]] && [[ $t -le 99 ]] && sudo "${INSTALL_DIR}/${BIN}" --temp "$t" --once || err "Inválido"; pause ;;
            6) cmd_enable ;;
            7) cmd_disable ;;
            8) log "Status"; [[ -f "${INSTALL_DIR}/${BIN}" ]] && echo "✓ Bin" || echo "✗ Bin"; [[ -f /etc/udev/rules.d/99-rise-mode-lcd.rules ]] && echo "✓ Udev" || echo "✗ Udev"; systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1 && echo "✓ Sys" || echo "✗ Sys"; [[ -f "$HOME/.config/autostart/rise-mode-lcd.desktop" ]] && echo "✓ Auto" || echo "✗ Auto"; pause ;;
            0) exit 0 ;;
            *) warn "Inválido"; sleep 1 ;;
        esac
    done
}

pause() { read -rp $'\nPressione Enter para continuar...' _; }
log "Rise Mode Linux Display v1.0.0"
log "Repo: https://github.com/SrPivete/risemode-linux-display"
echo ""
main_loop