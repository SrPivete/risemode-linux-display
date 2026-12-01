#!/bin/bash
# install.sh — Rise Mode Linux Display Daemon
# Uso: curl -sSL https://github.com/SrPivete/risemode-linux-display/releases/latest/download/install.sh | bash
#      ./install.sh install|update|uninstall|doctor|enable|disable

set -euo pipefail

REPO="SrPivete/risemode-linux-display"
BIN="rise-mode-lcd-x86_64"
BIN_DEBUG="rise-mode-lcd-x86_64-debug"
INSTALL_DIR="$HOME/.local/bin"
SERVICE_DIR="$HOME/.config/systemd/user"
UDEV_RULE="/etc/udev/rules.d/99-rise-mode-lcd.rules"
AUTOSTART_DIR="$HOME/.config/autostart"

GITHUB_API="https://api.github.com/repos/${REPO}"
GITHUB_RELEASES="https://github.com/${REPO}/releases"

log() { echo -e "\033[1;32m[*] $*\033[0m"; }
warn() { echo -e "\033[1;33m[!] $*\033[0m"; }
err() { echo -e "\033[1;31m[✗] $*\033[0m" >&2; }

need_root() {
    if [[ $EUID -ne 0 ]]; then
        err "Precisa de sudo para: $*"
        return 1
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
            apt-get update -qq
            apt-get install -y -qq \
                build-essential pkg-config \
                libayatana-appindicator3-dev \
                libgtk-3-dev \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        fedora|rhel|centos|rocky|almalinux)
            dnf install -y -q \
                gcc pkgconf-pkg-config \
                libappindicator-gtk3-devel \
                gtk3-devel \
                appimagetool \
                fuse-libs \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        arch|manjaro|endeavouros)
            pacman -Sy --noconfirm --needed \
                base-devel pkgconf \
                libayatana-appindicator \
                gtk3 \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        opensuse*)
            zypper install -y -q \
                gcc pkg-config \
                libayatana-appindicator3-devel \
                gtk3-devel \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        *)
            warn "Distro não reconhecida ($distro). Instale manualmente:"
            echo "  build-essential/pkg-config, libayatana-appindicator3-dev, gtk3, appimagetool, fuse2"
            ;;
    esac
}

download_binary() {
    local target="$1"
    local url="${GITHUB_RELEASES}/latest/download/${target}"
    log "Baixando ${target}..."
    curl -sSL "$url" -o "${INSTALL_DIR}/${target}" || {
        err "Falha ao baixar. Verifique: ${GITHUB_RELEASES}"
        return 1
    }
    chmod +x "${INSTALL_DIR}/${target}"
}

install_udev() {
    need_root "instalar regra udev" || return 1
    cat > "$UDEV_RULE" <<'EOF'
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"
EOF
    udevadm control --reload
    udevadm trigger --subsystem-match=hidraw
    log "Regra udev instalada: $UDEV_RULE"
}

install_systemd() {
    mkdir -p "$SERVICE_DIR"
    local bin_path="${INSTALL_DIR}/${BIN}"
    cat > "${SERVICE_DIR}/rise-mode-lcd.service" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
Documentation=https://github.com/${REPO}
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
    log "Autostart criado: ${AUTOSTART_DIR}/rise-mode-lcd.desktop"
}

cmd_install() {
    log "=== Instalando Rise Mode Linux Display ==="
    mkdir -p "$INSTALL_DIR" "$SERVICE_DIR" "$AUTOSTART_DIR"

    install_deps
    download_binary "$BIN"
    download_binary "$BIN_DEBUG" || warn "Debug binary não encontrado no release"
    install_udev
    install_systemd
    install_autostart

    log "=== Instalação concluída ==="
    echo ""
    echo "Comandos úteis:"
    echo "  ${INSTALL_DIR}/${BIN} --probe       # Diagnóstico completo"
    echo "  ${INSTALL_DIR}/${BIN} --threshold 80 --heartbeat  # Com alertas"
    echo "  systemctl --user status rise-mode-lcd  # Ver status"
    echo "  journalctl --user -u rise-mode-lcd -f  # Ver logs"
    echo ""
    echo "O daemon iniciará automaticamente no próximo login."
}

cmd_update() {
    log "=== Atualizando Rise Mode Linux Display ==="
    local current_version=""
    if [[ -f "${INSTALL_DIR}/${BIN}" ]]; then
        current_version=$("${INSTALL_DIR}/${BIN}" --version 2>/dev/null || echo "unknown")
    fi
    log "Versão atual: $current_version"
    download_binary "$BIN"
    download_binary "$BIN_DEBUG" || warn "Debug binary não encontrado"
    systemctl --user restart rise-mode-lcd 2>/dev/null || true
    log "Atualização concluída. Reiniciado."
}

cmd_uninstall() {
    log "=== Desinstalando Rise Mode Linux Display ==="
    systemctl --user disable --now rise-mode-lcd 2>/dev/null || true
    rm -f "${SERVICE_DIR}/rise-mode-lcd.service"
    rm -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop"
    rm -f "${INSTALL_DIR}/${BIN}"
    rm -f "${INSTALL_DIR}/${BIN_DEBUG}"
    need_root "remover regra udev" && {
        rm -f "$UDEV_RULE"
        udevadm control --reload
        udevadm trigger --subsystem-match=hidraw
    }
    systemctl --user daemon-reload
    log "Desinstalação concluída."
}

cmd_doctor() {
    log "=== Diagnóstico Rise Mode Linux Display ==="
    echo ""

    log "1. Verificando dispositivo USB..."
    if lsusb | grep -qi "aa88:8666"; then
        echo "   ✓ Dispositivo encontrado: $(lsusb | grep -i aa88:8666 | head -1)"
    else
        echo "   ✗ Dispositivo NÃO encontrado (VID:AA88 PID:8666)"
        echo "      - Verifique cabo USB e passthrough VM"
        echo "      - Feche app Windows antes de passar para VM"
    fi

    echo ""
    log "2. Verificando hidraw..."
    if ls /dev/hidraw* >/dev/null 2>&1; then
        for h in /dev/hidraw*; do
            if udevadm info -q property -n "$h" 2>/dev/null | grep -q "ID_VENDOR_ID=aa88"; then
                echo "   ✓ Encontrado: $h"
                udevadm info -q property -n "$h" 2>/dev/null | grep -E "HID_|ID_"
            fi
        done
    else
        echo "   ✗ Nenhum hidraw encontrado"
    fi

    echo ""
    log "3. Verificando sensores CPU..."
    if [[ -d /sys/class/hwmon ]]; then
        for d in /sys/class/hwmon/hwmon*; do
            name=$(cat "$d/name" 2>/dev/null || echo "?")
            if [[ "$name" =~ ^(coretemp|k10temp|zenpower)$ ]]; then
                echo "   ✓ Sensor CPU: $d ($name)"
                for t in "$d"/temp*_input; do
                    [[ -f "$t" ]] || continue
                    label=$(cat "${t/_input/_label}" 2>/dev/null || echo "")
                    val=$(cat "$t" 2>/dev/null)
                    echo "      - ${label:-$(basename $t)}: $((val/1000))°C"
                done
            fi
        done
    else
        echo "   ✗ hwmon não disponível"
    fi

    echo ""
    log "4. Verificando instalação..."
    if [[ -f "${INSTALL_DIR}/${BIN}" ]]; then
        echo "   ✓ Binário: ${INSTALL_DIR}/${BIN}"
        "${INSTALL_DIR}/${BIN}" --version 2>/dev/null || echo "      (sem --version)"
    else
        echo "   ✗ Binário não encontrado em ${INSTALL_DIR}"
    fi

    if [[ -f "${UDEV_RULE}" ]]; then
        echo "   ✓ Udev rule: $UDEV_RULE"
    else
        echo "   ✗ Udev rule ausente"
    fi

    if systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1; then
        echo "   ✓ Systemd service: habilitado"
        systemctl --user status rise-mode-lcd --no-pager | head -5
    else
        echo "   ✗ Systemd service: desabilitado"
    fi

    if [[ -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop" ]]; then
        echo "   ✓ Autostart: ${AUTOSTART_DIR}/rise-mode-lcd.desktop"
    else
        echo "   ✗ Autostart ausente"
    fi

    echo ""
    log "5. Teste rápido do display..."
    if [[ -f "${INSTALL_DIR}/${BIN}" ]]; then
        echo "   Enviando 42°C para teste..."
        sudo "${INSTALL_DIR}/${BIN}" --temp 42 --once 2>&1 | head -3
    fi
}

cmd_enable() {
    log "Habilitando auto-start..."
    systemctl --user enable --now rise-mode-lcd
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
    log "Auto-start habilitado."
}

cmd_disable() {
    log "Desabilitando auto-start..."
    systemctl --user disable --now rise-mode-lcd 2>/dev/null || true
    rm -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop"
    log "Auto-start desabilitado."
}

cmd_version() {
    if [[ -f "${INSTALL_DIR}/${BIN}" ]]; then
        "${INSTALL_DIR}/${BIN}" --version 2>/dev/null || echo "v1.0.0 (sem --version no binário)"
    else
        echo "Não instalado"
    fi
}

usage() {
    cat <<EOF
Rise Mode Linux Display — Installer
Uso: $0 {install|update|uninstall|doctor|enable|disable|version}

Comandos:
  install    Instala completo (deps + binário + udev + systemd + autostart)
  update     Atualiza binários para última versão do GitHub
  uninstall  Remove tudo (binários, udev, systemd, autostart)
  doctor     Diagnóstico completo (USB, hidraw, sensores, instalação)
  enable     Habilita auto-start (systemd + autostart desktop)
  disable    Desabilita auto-start
  version    Mostra versão instalada

Exemplos:
  curl -sSL https://github.com/SrPivete/risemode-linux-display/releases/latest/download/install.sh | bash
  ./install.sh install
  ./install.sh doctor
  ./install.sh update

Requisitos: sudo (para udev), systemd, Linux kernel 4.0+
Testado em: Ubuntu 22.04+, Debian 12+, Fedora 38+, Arch
EOF
}

main() {
    case "${1:-}" in
        install) cmd_install ;;
        update) cmd_update ;;
        uninstall) cmd_uninstall ;;
        doctor) cmd_doctor ;;
        enable) cmd_enable ;;
        disable) cmd_disable ;;
        version) cmd_version ;;
        *) usage; exit 1 ;;
    esac
}

main "$@"