#!/bin/bash
# install.sh — Rise Mode Linux Display Daemon (Interactive Menu)
# Uso: curl -sSL https://github.com/SrPivete/risemode-linux-display/raw/main/install.sh | bash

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
GITHUB_RAW="https://github.com/${REPO}/raw/main"

log() { echo -e "\033[1;32m[*] $*\033[0m"; }
warn() { echo -e "\033[1;33m[!] $*\033[0m"; }
err() { echo -e "\033[1;31m[✗] $*\033[0m" >&2; }
info() { echo -e "\033[1;36m[i] $*\033[0m"; }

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
    
    # Detecta se precisa sudo
    local SUDO=""
    if [[ $EUID -ne 0 ]]; then
        SUDO="sudo"
    fi

    case "$distro" in
        ubuntu|debian|linuxmint|pop)
            $SUDO apt-get update -qq
            $SUDO apt-get install -y -qq \
                build-essential pkg-config \
                libayatana-appindicator3-dev \
                libgtk-3-dev \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        fedora|rhel|centos|rocky|almalinux)
            $SUDO dnf install -y -q \
                gcc pkgconf-pkg-config \
                libappindicator-gtk3-devel \
                gtk3-devel \
                appimagetool \
                fuse-libs \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        arch|manjaro|endeavouros)
            $SUDO pacman -Sy --noconfirm --needed \
                base-devel pkgconf \
                libayatana-appindicator \
                gtk3 \
                appimagetool \
                libfuse2 \
                2>/dev/null || warn "Alguns pacotes opcionais falharam"
            ;;
        opensuse*)
            $SUDO zypper install -y -q \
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
    pause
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
    pause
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
    pause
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
    log "5. Teste rápido do display (42°C)..."
    if [[ -f "${INSTALL_DIR}/${BIN}" ]]; then
        sudo "${INSTALL_DIR}/${BIN}" --temp 42 --once 2>&1 | head -3
    fi
    pause
}

cmd_test_temp() {
    log "=== Teste Rápido de Temperatura no Display ==="
    echo ""
    echo "Digite a temperatura para testar (0-99) ou Enter para 42:"
    read -r temp
    temp=${temp:-42}
    
    if ! [[ "$temp" =~ ^[0-9]+$ ]] || [[ $temp -lt 0 ]] || [[ $temp -gt 99 ]]; then
        err "Temperatura inválida: $temp (deve ser 0-99)"
        pause
        return
    fi
    
    if [[ ! -f "${INSTALL_DIR}/${BIN}" ]]; then
        err "Binário não instalado. Rode 'Instalação Completa' primeiro."
        pause
        return
    fi
    
    log "Enviando ${temp}°C para o display..."
    sudo "${INSTALL_DIR}/${BIN}" --temp "$temp" --once
    log "Teste concluído. Verifique o display."
    pause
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
    pause
}

cmd_disable() {
    log "Desabilitando auto-start..."
    systemctl --user disable --now rise-mode-lcd 2>/dev/null || true
    rm -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop"
    log "Auto-start desabilitado."
    pause
}

pause() {
    echo ""
    read -rp "Pressione Enter para continuar..." _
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
    echo "  1) 📦 Instalação Completa (deps + binário + udev + systemd + autostart)"
    echo "  2) 🔄 Atualizar para última versão"
    echo "  3) 🗑️  Desinstalar Tudo"
    echo "  4) 🩺 Diagnóstico Completo (doctor)"
    echo "  5) 🌡️  Testar Temperatura no Display (--temp XX --once)"
    echo "  6) ✅ Habilitar Auto-Start (systemd + autostart)"
    echo "  7) ❌ Desabilitar Auto-Start"
    echo "  8) ℹ️  Ver Status da Instalação"
    echo "  0) 🚪 Sair"
    echo ""
}

main_loop() {
    while true; do
        show_menu
        echo -n "Escolha uma opção [0-8]: "
        read -r choice
        
        case "$choice" in
            1) cmd_install ;;
            2) cmd_update ;;
            3) 
                echo -n "⚠️  Confirma desinstalação completa? [s/N]: "
                read -r confirm
                [[ "$confirm" =~ ^[sS]$ ]] && cmd_uninstall
                ;;
            4) cmd_doctor ;;
            5) cmd_test_temp ;;
            6) cmd_enable ;;
            7) cmd_disable ;;
            8) 
                log "=== Status da Instalação ==="
                echo "Binário: $([[ -f ${INSTALL_DIR}/${BIN} ]] && echo '✓' || echo '✗') ${INSTALL_DIR}/${BIN}"
                echo "Udev rule: $([[ -f ${UDEV_RULE} ]] && echo '✓' || echo '✗') ${UDEV_RULE}"
                systemctl --user is-enabled rise-mode-lcd >/dev/null 2>&1 && echo "Systemd: ✓ Habilitado" || echo "Systemd: ✗ Desabilitado"
                [[ -f "${AUTOSTART_DIR}/rise-mode-lcd.desktop" ]] && echo "Autostart: ✓" || echo "Autostart: ✗"
                echo ""
                pause
                ;;
            0) 
                log "Saindo..."
                exit 0
                ;;
            *) 
                warn "Opção inválida: $choice"
                sleep 1
                ;;
        esac
    done
}

# Força terminal interativo se possível
if [[ ! -t 0 && -r /dev/tty ]]; then
    exec < /dev/tty
fi

# Verifica se é modo não-interativo forçado
if [[ "${1:-}" == "--non-interactive" ]] || [[ ! -t 0 && ! -r /dev/tty ]]; then
    log "Modo não-interativo — rodando instalação completa..."
    cmd_install
    exit 0
fi

# Modo interativo
log "Rise Mode Linux Display — Modo Interativo"
log "Repo: https://github.com/SrPivete/risemode-linux-display"
echo ""
main_loop