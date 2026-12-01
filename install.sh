#!/usr/bin/env bash
# install.sh — Rise Mode Linux Display v1.0.0
#
# Auto:      curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
# Menu:      git clone https://github.com/SrPivete/risemode-linux-display && cd risemode-linux-display && ./install.sh
# Comandos:  ./install.sh {install|update|uninstall|doctor|enable|disable|status|test}

set -uo pipefail

VERSION="1.0.0"
REPO="SrPivete/risemode-linux-display"
BIN="rise-mode-lcd-x86_64"
BIN_DIR="$HOME/.local/bin"
BIN_PATH="$BIN_DIR/$BIN"
SERVICE_NAME="rise-mode-lcd.service"
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_PATH="$SERVICE_DIR/$SERVICE_NAME"
AUTOSTART_DIR="$HOME/.config/autostart"
AUTOSTART_PATH="$AUTOSTART_DIR/rise-mode-lcd.desktop"
UDEV_RULE="/etc/udev/rules.d/99-rise-mode-lcd.rules"
RAW_URL="https://raw.githubusercontent.com/$REPO/main"
RELEASE_URL="https://github.com/$REPO/releases/latest/download"

if [[ -t 1 ]]; then
    C_OK=$'\033[1;32m'; C_WARN=$'\033[1;33m'; C_ERR=$'\033[1;31m'; C_OFF=$'\033[0m'
else
    C_OK=""; C_WARN=""; C_ERR=""; C_OFF=""
fi

log()  { printf '%s[*]%s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn() { printf '%s[!]%s %s\n' "$C_WARN" "$C_OFF" "$*" >&2; }
err()  { printf '%s[x]%s %s\n' "$C_ERR" "$C_OFF" "$*" >&2; }

usage() {
    cat <<EOF
Rise Mode Linux Display v$VERSION

Uso:
  install.sh                Menu interativo (terminal)
  install.sh install        Instala binário + udev + serviço
  install.sh update         Atualiza o binário e reinicia o serviço
  install.sh uninstall      Remove tudo
  install.sh doctor         Diagnóstico completo
  install.sh enable         Habilita o auto-start
  install.sh disable        Desabilita o auto-start
  install.sh status         Mostra o estado atual
  install.sh test [N]       Envia uma temperatura fixa (0-99, padrão 42)

Sem terminal (curl | bash): instala automaticamente.
Repositório: https://github.com/$REPO
EOF
}

detect_distro() {
    local id="unknown"
    if [[ -r /etc/os-release ]]; then
        id=$(. /etc/os-release 2>/dev/null; printf '%s' "${ID:-unknown}")
    fi
    printf '%s' "$id"
}

as_root() {
    if [[ $EUID -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        err "Precisa de root e o sudo não está instalado."
        return 1
    fi
}

fetch() {
    # fetch URL DESTINO
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 15 "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q --timeout=20 "$1" -O "$2"
    else
        err "curl ou wget é necessário."
        return 1
    fi
}

fetch_source() {
    # A API entrega o conteúdo sem o cache do raw.githubusercontent.com.
    if command -v curl >/dev/null 2>&1; then
        if curl -fsSL --connect-timeout 15 \
            -H "Accept: application/vnd.github.raw" \
            "https://api.github.com/repos/$REPO/contents/src/main.c" -o "$1" 2>/dev/null \
            && grep -q 'int main' "$1" 2>/dev/null; then
            return 0
        fi
    elif command -v wget >/dev/null 2>&1; then
        if wget -q --timeout=20 --header="Accept: application/vnd.github.raw" \
            -O "$1" "https://api.github.com/repos/$REPO/contents/src/main.c" 2>/dev/null \
            && grep -q 'int main' "$1" 2>/dev/null; then
            return 0
        fi
    fi
    fetch "$RAW_URL/src/main.c" "$1"
}

is_elf() {
    [[ -s "$1" ]] || return 1
    [[ "$(head -c 4 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')" == "7f454c46" ]]
}

have_systemd() {
    command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1
}

pause() {
    [[ -t 0 ]] || return 0
    read -rp $'\nPressione Enter para continuar...' _ || true
}

# ============================================================
# BINÁRIO
# ============================================================

find_cc() {
    if [[ -n "${CC:-}" ]] && command -v "$CC" >/dev/null 2>&1; then
        printf '%s' "$CC"
        return 0
    fi
    command -v cc || command -v gcc || command -v clang
}

install_build_deps() {
    if find_cc >/dev/null 2>&1; then
        return 0
    fi
    local distro
    distro=$(detect_distro)
    log "Instalando compilador C ($distro)..."
    case "$distro" in
        debian|ubuntu|linuxmint|pop|kali|elementary|zorin|mint|neon)
            as_root apt-get update -qq && as_root apt-get install -y -qq build-essential
            ;;
        fedora|rhel|centos|rocky|almalinux|nobara)
            as_root dnf install -y -q gcc glibc-devel
            ;;
        arch|manjaro|endeavouros|garuda|artix)
            as_root pacman -Sy --noconfirm --needed gcc
            ;;
        opensuse*|suse|tumbleweed|sles)
            as_root zypper install -y -q gcc glibc-devel
            ;;
        alpine)
            as_root apk add --no-cache gcc musl-dev
            ;;
        *)
            err "Distro não reconhecida ($distro). Instale o gcc manualmente."
            return 1
            ;;
    esac
    find_cc >/dev/null 2>&1
}

download_release() {
    local tmp="$BIN_DIR/.$BIN.download"
    mkdir -p "$BIN_DIR"
    log "Baixando binário da release..."
    if ! fetch "$RELEASE_URL/$BIN" "$tmp" 2>/dev/null; then
        rm -f "$tmp"
        return 1
    fi
    if ! is_elf "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    chmod +x "$tmp"
    mv -f "$tmp" "$BIN_PATH"
    log "Binário instalado em $BIN_PATH"
}

compile_source() {
    local tmpdir src logfile tmpbin compiler self_dir
    install_build_deps || return 1
    compiler=$(find_cc) || { err "Nenhum compilador C encontrado."; return 1; }
    tmpdir=$(mktemp -d) || return 1
    src="$tmpdir/main.c"
    logfile="$tmpdir/build.log"
    tmpbin="$BIN_DIR/.$BIN.build"

    # Quem clonou o repositório compila o fonte local (sem depender do raw).
    self_dir=""
    if [[ -f "$0" ]]; then
        self_dir=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
    fi
    if [[ -n "$self_dir" && -f "$self_dir/src/main.c" ]]; then
        log "Usando src/main.c local..."
        cp "$self_dir/src/main.c" "$src"
    else
        log "Baixando código-fonte..."
        if ! fetch_source "$src"; then
            rm -rf "$tmpdir"
            err "Não foi possível baixar src/main.c"
            return 1
        fi
    fi
    if ! grep -q 'int main' "$src" 2>/dev/null; then
        rm -rf "$tmpdir"
        err "O arquivo de código não parece ser um main.c válido."
        return 1
    fi

    log "Compilando (isso leva alguns segundos)..."
    if ! "$compiler" -std=c11 -O2 -Wall -Wextra -o "$tmpbin" "$src" 2>"$logfile"; then
        err "Falha na compilação:"
        tail -n 15 "$logfile" >&2
        rm -rf "$tmpdir"
        rm -f "$tmpbin"
        return 1
    fi
    rm -rf "$tmpdir"
    chmod +x "$tmpbin"
    mv -f "$tmpbin" "$BIN_PATH"
    log "Binário compilado em $BIN_PATH"
}

install_binary() {
    mkdir -p "$BIN_DIR"
    if download_release; then
        return 0
    fi
    warn "Release indisponível; compilando do código-fonte..."
    compile_source
}

# ============================================================
# UDEV / SERVIÇO / AUTOSTART
# ============================================================

install_udev() {
    if [[ ! -d /etc/udev/rules.d ]]; then
        warn "udev não encontrado; regra de permissão ignorada."
        return 0
    fi
    log "Instalando regra udev..."
    printf '%s\n' 'SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"' \
        | as_root tee "$UDEV_RULE" >/dev/null || return 1
    if command -v udevadm >/dev/null 2>&1; then
        as_root udevadm control --reload 2>/dev/null || true
        as_root udevadm trigger --subsystem-match=hidraw 2>/dev/null || true
    fi
    log "Regra udev instalada."
}

write_service() {
    mkdir -p "$SERVICE_DIR"
    cat > "$SERVICE_PATH" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
Documentation=https://github.com/$REPO

[Service]
Type=simple
ExecStart=$BIN_PATH
Restart=always
RestartSec=2

[Install]
WantedBy=default.target
EOF
}

install_autostart() {
    mkdir -p "$AUTOSTART_DIR"
    cat > "$AUTOSTART_PATH" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Comment=CPU temperature on Rise Mode Aura Ice display
Exec=$BIN_PATH
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    log "Autostart .desktop criado."
}

install_service() {
    if ! have_systemd; then
        warn "systemd de usuário indisponível; usando autostart .desktop."
        install_autostart
        return 0
    fi
    write_service
    rm -f "$AUTOSTART_PATH"   # evita dois processos disputando o display
    systemctl --user daemon-reload || return 1
    systemctl --user enable "$SERVICE_NAME" || warn "Não foi possível habilitar no boot."
    if systemctl --user restart "$SERVICE_NAME"; then
        log "Serviço systemd ativo."
    else
        warn "Não foi possível iniciar agora; rode: systemctl --user restart $SERVICE_NAME"
    fi
}

disable_service() {
    if have_systemd; then
        systemctl --user disable --now "$SERVICE_NAME" 2>/dev/null || true
        systemctl --user daemon-reload 2>/dev/null || true
    fi
    rm -f "$AUTOSTART_PATH"
}

# ============================================================
# AÇÕES
# ============================================================

do_install() {
    log "=== Rise Mode Linux Display v$VERSION ==="
    install_binary || { err "Instalação do binário falhou."; return 1; }
    install_udev
    install_service
    case ":$PATH:" in
        *":$BIN_DIR:"*) ;;
        *) warn "Adicione $BIN_DIR ao PATH para rodar '$BIN' direto." ;;
    esac
    echo
    log "Instalação concluída."
    echo "  Testar:   $BIN_PATH --temp 42 --once"
    echo "  Sensores: $BIN_PATH --probe"
    echo "  Status:   $BIN_PATH (serviço em segundo plano)"
}

do_update() {
    install_binary || { err "Atualização falhou."; return 1; }
    if have_systemd && systemctl --user is-active --quiet "$SERVICE_NAME"; then
        systemctl --user restart "$SERVICE_NAME" && log "Serviço reiniciado."
    fi
    log "Atualização concluída."
}

do_uninstall() {
    log "Removendo Rise Mode Linux Display..."
    disable_service
    rm -f "$SERVICE_PATH" \
          "$BIN_PATH" \
          "$BIN_DIR/rise-mode-lcd-x86_64-debug" \
          "$BIN_DIR/rise-mode-lcd" \
          "$BIN_DIR/rise-mode-lcd.AppImage" \
          "$AUTOSTART_PATH"
    if [[ -f "$UDEV_RULE" ]]; then
        as_root rm -f "$UDEV_RULE" || true
        if command -v udevadm >/dev/null 2>&1; then
            as_root udevadm control --reload 2>/dev/null || true
            as_root udevadm trigger --subsystem-match=hidraw 2>/dev/null || true
        fi
    fi
    log "Removido."
}

# ============================================================
# DIAGNÓSTICO
# ============================================================

find_hidraw_dev() {
    local u
    for u in /sys/class/hidraw/hidraw*/device/uevent; do
        [[ -f "$u" ]] || continue
        if grep -qiE 'HID_ID=.*aa88.*8666' "$u"; then
            basename "$(dirname "$(dirname "$u")")"
            return 0
        fi
    done
    return 1
}

find_sensor_driver() {
    local d n
    for d in /sys/class/hwmon/hwmon*; do
        [[ -r "$d/name" ]] || continue
        n=$(cat "$d/name" 2>/dev/null)
        case "$n" in
            coretemp|k10temp|zenpower) printf '%s' "$n"; return 0 ;;
        esac
    done
    return 1
}

do_doctor() {
    local dev sensor
    echo "=== Diagnóstico Rise Mode Linux Display ==="
    echo

    echo "[1] Binário"
    if [[ -x "$BIN_PATH" ]]; then
        echo "    OK  $BIN_PATH"
    else
        echo "    --  não instalado ($BIN_PATH)"
    fi
    echo

    echo "[2] Dispositivo USB (aa88:8666)"
    if command -v lsusb >/dev/null 2>&1 && lsusb 2>/dev/null | grep -qi 'aa88:8666'; then
        echo "    OK  $(lsusb 2>/dev/null | grep -i 'aa88:8666' | head -n1)"
    elif grep -rqi 'aa88' /sys/bus/usb/devices/*/idVendor 2>/dev/null; then
        echo "    OK  encontrado no sysfs"
    else
        echo "    --  não encontrado (cabo/USB ou passthrough da VM?)"
    fi
    echo

    echo "[3] Interface hidraw"
    if dev=$(find_hidraw_dev); then
        if [[ -r "/dev/$dev" ]]; then
            echo "    OK  /dev/$dev (acessível)"
        else
            echo "    !!  /dev/$dev (sem permissão; refaça login após instalar a regra udev)"
        fi
    else
        echo "    --  nenhuma interface aa88:8666"
    fi
    echo

    echo "[4] Sensores da CPU"
    if sensor=$(find_sensor_driver); then
        echo "    OK  driver $sensor"
        local d label val
        for d in /sys/class/hwmon/hwmon*; do
            [[ "$(cat "$d/name" 2>/dev/null)" == "$sensor" ]] || continue
            for f in "$d"/temp*_input; do
                [[ -f "$f" ]] || continue
                label=$(cat "${f/_input/_label}" 2>/dev/null)
                val=$(cat "$f" 2>/dev/null)
                [[ -n "$val" ]] && printf '        %-12s %d C\n' "${label:-$(basename "$f")}" "$((val / 1000))"
            done
        done
    else
        echo "    --  coretemp/k10temp não encontrado"
        echo "        Intel: sudo modprobe coretemp | AMD: sudo modprobe k10temp"
    fi
    echo

    echo "[5] Instalação"
    [[ -f "$UDEV_RULE" ]] && echo "    OK  regra udev" || echo "    --  regra udev ausente"
    if have_systemd; then
        systemctl --user is-active --quiet "$SERVICE_NAME" \
            && echo "    OK  serviço ativo" || echo "    --  serviço parado"
    else
        [[ -f "$AUTOSTART_PATH" ]] && echo "    OK  autostart .desktop" || echo "    --  sem systemd/autostart"
    fi
    echo

    echo "[6] Teste de envio (42 C)"
    if [[ -x "$BIN_PATH" ]] && [[ -n "${dev:-}" ]]; then
        if "$BIN_PATH" --temp 42 --once; then
            echo "    OK"
        else
            echo "    !!  falha ao escrever; teste com: sudo $BIN_PATH --temp 42 --once"
        fi
    else
        echo "    --  pulado (binário ou dispositivo ausente)"
    fi
}

do_status() {
    echo "=== Rise Mode Linux Display v$VERSION ==="
    [[ -x "$BIN_PATH" ]] && echo "Binário : $BIN_PATH" || echo "Binário : não instalado"
    [[ -f "$UDEV_RULE" ]] && echo "Udev    : instalada" || echo "Udev    : ausente"
    if have_systemd; then
        echo "Serviço : $(systemctl --user is-active "$SERVICE_NAME" 2>/dev/null || echo inactive) / $(systemctl --user is-enabled "$SERVICE_NAME" 2>/dev/null || echo disabled)"
    else
        [[ -f "$AUTOSTART_PATH" ]] && echo "Autostart: ativo" || echo "Autostart: inativo"
    fi
    local dev sensor
    dev=$(find_hidraw_dev 2>/dev/null) || dev=""
    [[ -n "$dev" ]] && echo "Display : /dev/$dev" || echo "Display : não encontrado"
    sensor=$(find_sensor_driver 2>/dev/null) || sensor=""
    [[ -n "$sensor" ]] && echo "Sensor  : $sensor" || echo "Sensor  : não encontrado"
}

do_test() {
    local t="${1:-}"
    if [[ -z "$t" && -t 0 ]]; then
        read -rp "Temperatura 0-99 [42]: " t || true
    fi
    t=${t:-42}
    if ! [[ "$t" =~ ^[0-9]+$ ]] || (( 10#$t < 0 || 10#$t > 99 )); then
        err "Temperatura inválida: use um número de 0 a 99."
        return 1
    fi
    t=$((10#$t))
    if [[ ! -x "$BIN_PATH" ]]; then
        err "Binário não instalado. Rode: ./install.sh install"
        return 1
    fi
    if "$BIN_PATH" --temp "$t" --once; then
        return 0
    fi
    warn "Falhou. Sem permissão? Refaça login após instalar a regra udev ou use: sudo $BIN_PATH --temp $t --once"
    return 1
}

do_enable() {
    if [[ ! -x "$BIN_PATH" ]]; then
        err "Instale primeiro: ./install.sh install"
        return 1
    fi
    if have_systemd; then
        write_service
        rm -f "$AUTOSTART_PATH"
        systemctl --user daemon-reload || return 1
        systemctl --user enable "$SERVICE_NAME" || return 1
        systemctl --user restart "$SERVICE_NAME" && log "Auto-start habilitado."
    else
        install_autostart
    fi
}

do_disable() {
    disable_service
    log "Auto-start desabilitado."
}

# ============================================================
# MENU
# ============================================================

main_menu() {
    local choice confirm t
    while true; do
        clear 2>/dev/null || true
        printf '%s' "$C_OK"
        echo "=============================================================="
        echo "  Rise Mode Linux Display — Gerenciador v$VERSION"
        echo "  Rise Mode Aura Ice / Husky — display 7 segmentos"
        echo "=============================================================="
        printf '%s' "$C_OFF"
        echo
        echo "  1) Instalação completa"
        echo "  2) Atualizar"
        echo "  3) Desinstalar"
        echo "  4) Diagnóstico (doctor)"
        echo "  5) Testar temperatura"
        echo "  6) Habilitar auto-start"
        echo "  7) Desabilitar auto-start"
        echo "  8) Status"
        echo "  0) Sair"
        echo
        read -rp "Escolha [0-8]: " choice || return 0
        case "$choice" in
            1) do_install; pause ;;
            2) do_update; pause ;;
            3)
                read -rp "Confirmar remoção? [s/N]: " confirm || true
                if [[ "$confirm" =~ ^[sS]$ ]]; then do_uninstall; else echo "Cancelado."; fi
                pause
                ;;
            4) do_doctor; pause ;;
            5) do_test; pause ;;
            6) do_enable; pause ;;
            7) do_disable; pause ;;
            8) do_status; pause ;;
            0) exit 0 ;;
            *) warn "Opção inválida."; sleep 1 ;;
        esac
    done
}

# ============================================================
# ENTRADA
# ============================================================

ACTION="${1:-}"
case "$ACTION" in
    "")
        if [[ -t 0 ]]; then ACTION="menu"; else ACTION="install"; fi
        ;;
    --auto|auto|install) ACTION="install" ;;  # pipe: nunca abre menu
    -h|--help|help) usage; exit 0 ;;
    --interactive|interactive|menu) ACTION="menu" ;;
    update|uninstall|remove|doctor|enable|disable|status|test) ;;
    *) err "Opção desconhecida: $ACTION"; usage; exit 2 ;;
esac

# Menu precisa de stdin do terminal; quando veio de "curl | bash", reexecuta
# a partir de um arquivo com stdin em /dev/tty.
if [[ "$ACTION" == "menu" && ! -t 0 ]]; then
    if [[ -r /dev/tty ]]; then
        if [[ -f "$0" ]]; then
            exec bash "$0" --interactive </dev/tty
        fi
        script_tmp=$(mktemp 2>/dev/null) || script_tmp=""
        if [[ -n "$script_tmp" ]] && fetch "$RAW_URL/install.sh" "$script_tmp"; then
            exec bash "$script_tmp" --interactive </dev/tty
        fi
        [[ -n "$script_tmp" ]] && rm -f "$script_tmp"
    fi
    warn "Sem terminal interativo; seguindo com a instalação automática."
    ACTION="install"
fi

case "$ACTION" in
    menu) main_menu ;;
    install) do_install ;;
    update) do_update ;;
    uninstall|remove) do_uninstall ;;
    doctor) do_doctor ;;
    enable) do_enable ;;
    disable) do_disable ;;
    status) do_status ;;
    test) do_test "${2:-}" ;;
esac
