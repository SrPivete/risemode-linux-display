#!/usr/bin/env bash
# install.sh — Rise Mode Linux Display 1.1.0
#
# Auto:      curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
# Menu:      git clone https://github.com/SrPivete/risemode-linux-display && cd risemode-linux-display && ./install.sh
# Comandos:  ./install.sh {install|update|uninstall|doctor|enable|disable|status|test} [--system]

set -uo pipefail

VERSION="1.1.0"
REPO="SrPivete/risemode-linux-display"

# Binário por arquitetura: x86_64 (principal) e aarch64 (alpha — sem display testado).
case "$(uname -m)" in
    x86_64)        BIN="rise-mode-lcd-x86_64" ;;
    aarch64|arm64) BIN="rise-mode-lcd-aarch64" ;;
    *) echo "Arquitetura não suportada: $(uname -m). Binários disponíveis: x86_64, aarch64." >&2; exit 2 ;;
esac

INSTALL_MODE="user"

set_paths() {
    if [[ "$INSTALL_MODE" == "system" ]]; then
        BIN_DIR="/usr/bin"
        SERVICE_DIR="/etc/systemd/system"
        SERVICE_NAME="rise-mode-lcd.service"
        AUTOSTART_DIR=""
        MODE_FLAG=" --system"
    else
        BIN_DIR="$HOME/.local/bin"
        SERVICE_DIR="$HOME/.config/systemd/user"
        SERVICE_NAME="rise-mode-lcd.service"
        AUTOSTART_DIR="$HOME/.config/autostart"
        MODE_FLAG=""
    fi
    BIN_PATH="$BIN_DIR/$BIN"
    SERVICE_PATH="$SERVICE_DIR/$SERVICE_NAME"
    AUTOSTART_PATH="$AUTOSTART_DIR/rise-mode-lcd.desktop"
    UDEV_RULE="/etc/udev/rules.d/99-rise-mode-lcd.rules"
    # Fontes fixadas na tag da versao: o fallback de compilacao instala o MESMO
    # codigo da VERSION, nao o estado atual da branch main.
    RAW_URL="https://raw.githubusercontent.com/$REPO/$VERSION"
    # 0.x releases are pre-release, so /releases/latest/download returns 404.
    RELEASE_URL="https://github.com/$REPO/releases/download/$VERSION"
}

set_paths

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
  install.sh install        Instala binário + udev + serviço (user)
  install.sh install --system  Instala em /usr/bin + systemd system service
  install.sh update         Atualiza o binário e reinicia o serviço
  install.sh uninstall      Remove tudo
  install.sh doctor         Diagnóstico completo
  install.sh enable         Habilita o auto-start
  install.sh disable        Desabilita o auto-start
  install.sh status         Mostra o estado atual
  install.sh test [N]       Envia uma temperatura fixa (0-99, padrão 42)

Sem terminal (curl | bash): instala automaticamente (modo user).
Repositório: https://github.com/$REPO
EOF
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

# systemctl com o escopo certo; system mode exige root (via as_root).
run_sd() {
    if [[ "$INSTALL_MODE" == "system" ]]; then
        as_root systemctl "$@"
    else
        systemctl --user "$@"
    fi
}

# Consultas somente leitura do systemctl funcionam sem root.
run_sd_ro() {
    if [[ "$INSTALL_MODE" == "system" ]]; then
        systemctl "$@"
    else
        systemctl --user "$@"
    fi
}

# O modo system grava em /usr/bin, /etc e usa systemctl do sistema.
require_root() {
    if [[ "$INSTALL_MODE" == "system" && $EUID -ne 0 ]] && ! command -v sudo >/dev/null 2>&1; then
        err "Modo --system precisa de root e o sudo não está instalado."
        return 1
    fi
}

fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 15 --max-time 120 "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q --timeout=20 --tries=3 "$1" -O "$2"
    else
        err "curl ou wget é necessário."
        return 1
    fi
}

SRC_MODULES="main.c util.c hid.c sensors.c display.c"
SRC_HEADERS="util.h hid.h sensors.h display.h"

fetch_sources() {
    # raw.githubusercontent primeiro (sem rate limit); API do GitHub só como fallback
    local dir="$1" f
    mkdir -p "$dir"
    for f in $SRC_MODULES $SRC_HEADERS; do
        if fetch "$RAW_URL/src/$f" "$dir/$f" 2>/dev/null; then
            continue
        fi
        if command -v curl >/dev/null 2>&1; then
            curl -fsSL --connect-timeout 15 \
                -H "Accept: application/vnd.github.raw" \
                "https://api.github.com/repos/$REPO/contents/src/$f" -o "$dir/$f" 2>/dev/null || return 1
        else
            return 1
        fi
    done
    grep -q 'int main' "$dir/main.c" 2>/dev/null
}

# Imprime o sha256 do arquivo; vazio se nenhuma ferramenta estiver disponível.
hash_file() {
    local f="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$f" | cut -d' ' -f1
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$f" | awk '{print $NF}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$f" | cut -d' ' -f1
    fi
}

sha256_verify() {
    local file="$1"
    # Checksum vem do asset SHA256SUMS da própria release (não é fixo no script)
    local sums="$file.sums" expected actual
    if ! fetch "$RELEASE_URL/SHA256SUMS" "$sums" 2>/dev/null; then
        rm -f "$sums"
        warn "SHA256SUMS indisponível na release; verificando apenas assinatura ELF"
        return 0
    fi
    expected=$(grep -E "(^|[[:space:]])$BIN\$" "$sums" 2>/dev/null | awk '{print $1}' | head -n1)
    rm -f "$sums"
    if [[ -z "$expected" ]]; then
        warn "Binário não listado em SHA256SUMS; verificando apenas assinatura ELF"
        return 0
    fi
    # Fail-closed: o SUMS existe, então a verificação é obrigatória.
    actual=$(hash_file "$file")
    if [[ -z "$actual" ]]; then
        rm -f "$file"
        err "SHA256SUMS baixado, mas nenhuma ferramenta de hash (sha256sum/openssl/shasum) disponível."
        return 1
    fi
    if [[ "$actual" != "$expected" ]]; then
        err "Checksum SHA256 não confere: esperado $expected, obtido $actual"
        return 1
    fi
    log "Checksum SHA256 OK."
    return 0
}

is_elf() {
    [[ -s "$1" ]] || return 1
    [[ "$(head -c 4 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')" == "7f454c46" ]]
}

have_systemd() {
    command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1
}

have_systemd_system() {
    command -v systemctl >/dev/null 2>&1 && systemctl show-environment >/dev/null 2>&1
}

pause() {
    [[ -t 0 ]] || return 0
    read -rp $'\nPressione Enter para continuar...' _ || true
}

find_cc() {
    if [[ -n "${CC:-}" ]] && command -v "$CC" >/dev/null 2>&1; then
        printf '%s' "$CC"
        return 0
    fi
    command -v cc || command -v gcc || command -v clang
}

install_build_deps() {
    find_cc >/dev/null 2>&1 && return 0
    log "Instalando compilador C..."
    if command -v apt-get >/dev/null 2>&1; then
        as_root apt-get update -qq && as_root apt-get install -y -qq build-essential
    elif command -v dnf >/dev/null 2>&1; then
        as_root dnf install -y -q gcc glibc-devel
    elif command -v pacman >/dev/null 2>&1; then
        as_root pacman -Sy --noconfirm --needed gcc
    elif command -v zypper >/dev/null 2>&1; then
        as_root zypper install -y -q gcc glibc-devel
    else
        err "Instale o gcc manualmente (apt/dnf/pacman/zypper não encontrados)."
        return 1
    fi
    find_cc >/dev/null 2>&1
}

download_release() {
    local tmp
    mkdir -p "$BIN_DIR"
    tmp=$(mktemp "$BIN_DIR/.${BIN}.download.XXXXXX") || return 1
    log "Baixando binário da release..."
    if ! fetch "$RELEASE_URL/$BIN" "$tmp" 2>/dev/null; then
        rm -f "$tmp"
        return 1
    fi
    if ! is_elf "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    if ! sha256_verify "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    chmod +x "$tmp"
    mv -f "$tmp" "$BIN_PATH"
    log "Binário instalado em $BIN_PATH"
}

compile_source() {
    local tmpdir srcdir logfile tmpbin compiler self_dir
    install_build_deps || return 1
    compiler=$(find_cc) || { err "Nenhum compilador C encontrado."; return 1; }
    tmpdir=$(mktemp -d) || return 1
    srcdir="$tmpdir/src"
    logfile="$tmpdir/build.log"
    mkdir -p "$BIN_DIR" "$srcdir"

    self_dir=""
    if [[ -f "$0" ]]; then
        self_dir=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
    fi
    if [[ -n "$self_dir" && -f "$self_dir/src/main.c" ]]; then
        log "Usando src/ local..."
        cp "$self_dir"/src/*.c "$self_dir"/src/*.h "$srcdir/" || {
            rm -rf "$tmpdir"
            err "Não foi possível copiar src/ local."
            return 1
        }
    else
        log "Baixando código-fonte..."
        if ! fetch_sources "$srcdir"; then
            rm -rf "$tmpdir"
            err "Não foi possível baixar src/"
            return 1
        fi
    fi
    if ! grep -q 'int main' "$srcdir/main.c" 2>/dev/null || ! grep -q 'rise-mode' "$srcdir/main.c" 2>/dev/null; then
        rm -rf "$tmpdir"
        err "O código baixado não parece ser o src/ deste projeto."
        return 1
    fi

    tmpbin=$(mktemp "$BIN_DIR/.${BIN}.build.XXXXXX") || { rm -rf "$tmpdir"; return 1; }
    log "Compilando (isso leva alguns segundos)..."
    if ! "$compiler" -std=c11 -O2 -Wall -Wextra -fstack-protector-strong -D_FORTIFY_SOURCE=2 -I"$srcdir" -o "$tmpbin" "$srcdir"/*.c 2>"$logfile"; then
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

install_udev() {
    if [[ ! -d /etc/udev/rules.d ]]; then
        warn "udev não encontrado; regra de permissão ignorada."
        return 0
    fi
    log "Instalando regra udev..."
    # Escrita atômica: /tmp + install(1), sem deixá-la pela metade.
    local tmp
    tmp=$(mktemp) || return 1
    printf '%s\n' 'SUBSYSTEM=="hidraw", ATTRS{idVendor}=="aa88", ATTRS{idProduct}=="8666", TAG+="uaccess"' > "$tmp"
    as_root install -m 644 "$tmp" "$UDEV_RULE" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
    if command -v udevadm >/dev/null 2>&1; then
        as_root udevadm control --reload 2>/dev/null || true
        as_root udevadm trigger --subsystem-match=hidraw 2>/dev/null || true
    fi
    log "Regra udev instalada."
}

write_service() {
    mkdir -p "$SERVICE_DIR"
    local wanted="default.target"
    if [[ "$INSTALL_MODE" == "system" ]]; then
        wanted="multi-user.target"
    fi
    # Escrita atômica: tmp + mv; sem permissão no diretório, /tmp + install(1).
    local tmp in_target=0
    if tmp=$(mktemp "$SERVICE_PATH.XXXXXX" 2>/dev/null); then
        in_target=1
    else
        tmp=$(mktemp) || return 1
    fi
    cat > "$tmp" <<EOF
[Unit]
Description=Rise Mode Aura Ice LCD CPU Temperature
Documentation=https://github.com/$REPO

[Service]
Type=simple
ExecStart=$BIN_PATH
Restart=always
RestartSec=2

[Install]
WantedBy=$wanted
EOF
    if ((in_target)); then
        mv -f "$tmp" "$SERVICE_PATH" || { rm -f "$tmp"; return 1; }
    else
        as_root install -m 644 "$tmp" "$SERVICE_PATH" || { rm -f "$tmp"; return 1; }
        rm -f "$tmp"
    fi
}

install_autostart() {
    mkdir -p "$AUTOSTART_DIR"
    local tmp
    tmp=$(mktemp "$AUTOSTART_PATH.XXXXXX") || return 1
    cat > "$tmp" <<EOF
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Comment=CPU temperature on Rise Mode Aura Ice display
Exec=$BIN_PATH
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
    mv -f "$tmp" "$AUTOSTART_PATH" || { rm -f "$tmp"; return 1; }
    log "Autostart .desktop criado."
}

install_service() {
    local has_systemd=0
    if [[ "$INSTALL_MODE" == "system" ]]; then
        have_systemd_system && has_systemd=1
    else
        have_systemd && has_systemd=1
    fi
    if ! ((has_systemd)); then
        if [[ "$INSTALL_MODE" == "system" ]]; then
            err "systemd não disponível; não é possível instalar serviço system-wide."
            return 1
        fi
        warn "systemd de usuário indisponível; usando autostart .desktop."
        install_autostart
        return 0
    fi
    write_service || return 1
    rm -f "$AUTOSTART_PATH"
    run_sd daemon-reload || return 1
    run_sd enable "$SERVICE_NAME" || warn "Não foi possível habilitar no boot."
    if run_sd restart "$SERVICE_NAME"; then
        log "Serviço systemd ativo."
    else
        warn "Não foi possível iniciar agora; rode: ./install.sh enable${MODE_FLAG}"
    fi
}

disable_service() {
    local has_systemd=0
    if [[ "$INSTALL_MODE" == "system" ]]; then
        have_systemd_system && has_systemd=1
    else
        have_systemd && has_systemd=1
    fi
    if ((has_systemd)); then
        run_sd disable --now "$SERVICE_NAME" 2>/dev/null || true
        run_sd daemon-reload 2>/dev/null || true
    fi
    if [[ "$INSTALL_MODE" == "user" ]]; then
        rm -f "$AUTOSTART_PATH"
    fi
}

do_install() {
    require_root || return 1
    log "=== Rise Mode Linux Display v$VERSION ==="
    install_binary || { err "Instalação do binário falhou."; return 1; }
    install_udev || warn "Regra udev não instalada; o display pode exigir sudo."
    install_service || warn "Serviço não configurado; rode ./install.sh doctor."
    if [[ "$INSTALL_MODE" == "user" ]]; then
        case ":$PATH:" in
            *":$BIN_DIR:"*) ;;
            *) warn "Adicione $BIN_DIR ao PATH para rodar '$BIN' direto." ;;
        esac
    fi
    echo
    log "Instalação concluída (modo: $INSTALL_MODE)."
    echo "  Testar:   $BIN_PATH --temp 42 --once"
    echo "  Sensores: $BIN_PATH --probe"
    echo "  Status:   ./install.sh status"
}

do_update() {
    require_root || return 1
    install_binary || { err "Atualização falhou."; return 1; }
    local has_systemd=0
    if [[ "$INSTALL_MODE" == "system" ]]; then
        have_systemd_system && has_systemd=1
    else
        have_systemd && has_systemd=1
    fi
    if ((has_systemd)); then
        if run_sd is-active --quiet "$SERVICE_NAME"; then
            run_sd restart "$SERVICE_NAME" && log "Serviço reiniciado."
        fi
    fi
    log "Atualização concluída."
}

do_uninstall() {
    require_root || return 1
    log "Removendo Rise Mode Linux Display..."
    disable_service
    if [[ "$INSTALL_MODE" == "system" ]]; then
        as_root rm -f "$SERVICE_PATH" \
                      "$BIN_PATH" \
                      "$BIN_DIR/rise-mode-lcd-x86_64-debug" \
                      "$BIN_DIR/rise-mode-lcd"
    else
        rm -f "$SERVICE_PATH" \
              "$BIN_PATH" \
              "$BIN_DIR/rise-mode-lcd-x86_64-debug" \
              "$BIN_DIR/rise-mode-lcd"
        rm -f "$AUTOSTART_PATH"
    fi
    if [[ -f "$UDEV_RULE" ]]; then
        as_root rm -f "$UDEV_RULE" || true
        if command -v udevadm >/dev/null 2>&1; then
            as_root udevadm control --reload 2>/dev/null || true
            as_root udevadm trigger --subsystem-match=hidraw 2>/dev/null || true
        fi
    fi
    log "Removido."
}

do_doctor() {
    echo "=== Diagnóstico Rise Mode Linux Display ==="
    echo
    echo "Modo: $INSTALL_MODE"

    echo "[1] Binário"
    if [[ -x "$BIN_PATH" ]]; then
        echo "    OK  $BIN_PATH"
    else
        echo "    --  não instalado ($BIN_PATH)"
        echo
        echo "Rode: ./install.sh install${MODE_FLAG}"
        return 1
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

    echo "[3] Sensores e interface hidraw"
    "$BIN_PATH" --probe
    echo

    echo "[4] Instalação"
    [[ -f "$UDEV_RULE" ]] && echo "    OK  regra udev" || echo "    --  regra udev ausente"
    local has_systemd=0
    if [[ "$INSTALL_MODE" == "system" ]]; then
        have_systemd_system && has_systemd=1
    else
        have_systemd && has_systemd=1
    fi
    if ((has_systemd)); then
        run_sd_ro is-active --quiet "$SERVICE_NAME" \
            && echo "    OK  serviço ativo" || echo "    --  serviço parado"
    else
        [[ -f "$AUTOSTART_PATH" ]] && echo "    OK  autostart .desktop" || echo "    --  sem systemd/autostart"
    fi
    echo

    echo "[5] Teste de envio (42 C)"
    if "$BIN_PATH" --temp 42 --once; then
        echo "    OK"
    else
        echo "    !!  falha; após instalar a regra udev, saia e entre de novo na sessão"
        echo "        ou teste com: sudo $BIN_PATH --temp 42 --once"
    fi
}

do_status() {
    local detected_mode="$INSTALL_MODE"
    if [[ "$INSTALL_MODE" == "user" ]] && [[ -f "/usr/bin/$BIN" ]] && [[ -f "/etc/systemd/system/$SERVICE_NAME" ]]; then
        detected_mode="system"
    fi
    # run_sd precisa do modo detectado (status nunca pede root para ler).
    INSTALL_MODE="$detected_mode"
    echo "=== Rise Mode Linux Display v$VERSION ==="
    echo "Modo: $detected_mode"
    local bin_path="$BIN_PATH"
    if [[ "$detected_mode" == "system" ]]; then
        bin_path="/usr/bin/$BIN"
    fi
    [[ -x "$bin_path" ]] && echo "Binário : $bin_path" || echo "Binário : não instalado"
    [[ -f "$UDEV_RULE" ]] && echo "Udev    : instalada" || echo "Udev    : ausente"
    local has_systemd=0
    if [[ "$detected_mode" == "system" ]]; then
        have_systemd_system && has_systemd=1
    else
        have_systemd && has_systemd=1
    fi
    if ((has_systemd)); then
        echo "Serviço : $(run_sd_ro is-active "$SERVICE_NAME" 2>/dev/null || echo inactive) / $(run_sd_ro is-enabled "$SERVICE_NAME" 2>/dev/null || echo disabled)"
    else
        [[ -f "$AUTOSTART_PATH" ]] && echo "Autostart: ativo" || echo "Autostart: inativo"
    fi
    if [[ -x "$bin_path" ]]; then
        "$bin_path" --probe 2>/dev/null | grep -E '=> CPU|match' | sed 's/^ */  /' || true
    fi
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
        err "Binário não instalado. Rode: ./install.sh install${MODE_FLAG}"
        return 1
    fi
    if "$BIN_PATH" --temp "$t" --once; then
        return 0
    fi
    warn "Falhou. Sem permissão? Refaça login após instalar a regra udev ou use: sudo $BIN_PATH --temp $t --once"
    return 1
}

do_enable() {
    require_root || return 1
    [[ -x "$BIN_PATH" ]] || { err "Instale primeiro: ./install.sh install${MODE_FLAG}"; return 1; }
    install_service || return 1
    log "Auto-start habilitado."
}

do_disable() {
    require_root || return 1
    disable_service
    log "Auto-start desabilitado."
}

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

args=()
for arg in "$@"; do
    if [[ "$arg" == "--system" ]]; then
        INSTALL_MODE="system"
        set_paths
    else
        args+=("$arg")
    fi
done
set -- "${args[@]+"${args[@]}"}"

ACTION="${1:-}"
case "$ACTION" in
    "")
        if [[ -t 0 ]]; then ACTION="menu"; else ACTION="install"; fi
        ;;
    --auto|auto|install) ACTION="install" ;;
    -h|--help|help) usage; exit 0 ;;
    --interactive|interactive|menu) ACTION="menu" ;;
    update|uninstall|remove|doctor|enable|disable|status|test) ;;
    *) err "Opção desconhecida: $ACTION"; usage; exit 2 ;;
esac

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
