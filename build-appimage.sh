#!/bin/bash
# build-appimage.sh — LEGADO: o binário atual não tem tray/AppImage.
# Use ./build.sh para gerar dist/rise-mode-lcd-x86_64.
# Mantido apenas como referência histórica.
# Uso: chmod +x build-appimage.sh && ./build-appimage.sh [--debug]
#       ou: curl -sSL <url> | bash -s -- --debug

set -euo pipefail

DEBUG_BUILD=false
if [[ "${1:-}" == "--debug" ]]; then
    DEBUG_BUILD=true
    echo "=== MODO DEBUG: símbolos de depuração incluídos ==="
fi

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

# -----------------------------------------------------------------------------
# Detecta distro e instala dependências
# -----------------------------------------------------------------------------
install_deps() {
    echo "=== Instalando dependências ==="
    if command -v apt-get >/dev/null 2>&1; then
        # Debian/Ubuntu
        apt-get update
        apt-get install -y \
            build-essential pkg-config \
            libayatana-appindicator3-dev \
            libgtk-3-dev \
            appimagetool \
            2>/dev/null || {
            echo "Tentando instalar appimagetool via download..."
            install_appimagetool_manual
        }
    elif command -v dnf >/dev/null 2>&1; then
        # Fedora/RHEL
        dnf install -y \
            gcc pkgconf-pkg-config \
            libappindicator-gtk3-devel \
            gtk3-devel \
            appimagetool \
            2>/dev/null || install_appimagetool_manual
    elif command -v pacman >/dev/null 2>&1; then
        # Arch/Manjaro
        pacman -Sy --noconfirm \
            base-devel pkgconf \
            libayatana-appindicator \
            gtk3 \
            appimagetool \
            2>/dev/null || install_appimagetool_manual
    elif command -v zypper >/dev/null 2>&1; then
        # openSUSE
        zypper install -y \
            gcc pkg-config \
            libayatana-appindicator3-devel \
            gtk3-devel \
            appimagetool \
            2>/dev/null || install_appimagetool_manual
    else
        echo "Distro não reconhecida. Instale manualmente:"
        echo "  gcc, pkg-config, libayatana-appindicator3-dev, gtk3-dev, appimagetool"
        exit 1
    fi
}

install_appimagetool_manual() {
    echo "Baixando appimagetool..."
    local arch="x86_64"
    local url="https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-${arch}.AppImage"
    curl -L -o /usr/local/bin/appimagetool "$url"
    chmod +x /usr/local/bin/appimagetool
}

# -----------------------------------------------------------------------------
# Compila o binário
# -----------------------------------------------------------------------------
build_binary() {
    echo "=== Compilando rise-mode-lcd ==="
    local CC="${CC:-cc}"
    local CFLAGS="-O2 -Wall -Wextra"
    
    if [[ "$DEBUG_BUILD" == true ]]; then
        CFLAGS="-O0 -g3 -Wall -Wextra -DDEBUG"
        echo "Flags de debug: $CFLAGS"
    else
        CFLAGS="$CFLAGS -s"
    fi

    # Detecta appindicator
    local TRAY_CFLAGS="" TRAY_LIBS="" TRAY_DEF=""
    if pkg-config --exists ayatana-appindicator3-0.1 2>/dev/null; then
        TRAY_CFLAGS=$(pkg-config --cflags ayatana-appindicator3-0.1)
        TRAY_LIBS=$(pkg-config --libs ayatana-appindicator3-0.1)
        TRAY_DEF="-DHAVE_TRAY -DUSE_AYATANA"
        echo "Usando ayatana-appindicator3"
    elif pkg-config --exists appindicator3-0.1 2>/dev/null; then
        TRAY_CFLAGS=$(pkg-config --cflags appindicator3-0.1)
        TRAY_LIBS=$(pkg-config --libs appindicator3-0.1)
        TRAY_DEF="-DHAVE_TRAY"
        echo "Usando appindicator3 (legacy)"
    else
        echo "AVISO: appindicator não encontrado — build será headless"
    fi

    if [[ -n "$TRAY_DEF" ]]; then
        # shellcheck disable=SC2086
        $CC $CFLAGS $TRAY_DEF $TRAY_CFLAGS -o rise-mode-lcd src/main.c $TRAY_LIBS
        echo "Compilado com suporte a tray"
    else
        $CC $CFLAGS -static -o rise-mode-lcd src/main.c 2>/dev/null || \
            $CC $CFLAGS -o rise-mode-lcd src/main.c
        echo "Compilado headless (static: $(ldd rise-mode-lcd 2>/dev/null | grep -q 'not a dynamic executable' && echo sim || echo não))"
    fi

    # Selftest
    echo "=== Rodando selftest ==="
    ./rise-mode-lcd --selftest
}

# -----------------------------------------------------------------------------
# Monta AppDir
# -----------------------------------------------------------------------------
setup_appdir() {
    echo "=== Montando AppDir ==="
    rm -rf AppDir
    mkdir -p AppDir/usr/bin
    mkdir -p AppDir/usr/lib
    mkdir -p AppDir/usr/share/icons/hicolor/scalable/apps
    mkdir -p AppDir/usr/share/applications
    mkdir -p AppDir/usr/share/metainfo

    # Binário
    install -m755 rise-mode-lcd AppDir/usr/bin/rise-mode-lcd

    # Desktop entry
    cat > AppDir/rise-mode-lcd.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Rise Mode LCD
Comment=CPU temperature on the Rise Mode Aura Ice display
Exec=rise-mode-lcd --tray
Icon=rise-mode-lcd
Terminal=false
StartupNotify=false
Categories=Utility;System;Monitor;
X-AppImage-Version=1.0
EOF
    install -m644 AppDir/rise-mode-lcd.desktop AppDir/usr/share/applications/rise-mode-lcd.desktop

    # Ícone
    install -m644 packaging/rise-mode-lcd.svg AppDir/rise-mode-lcd.svg
    install -m644 packaging/rise-mode-lcd.svg AppDir/usr/share/icons/hicolor/scalable/apps/rise-mode-lcd.svg
    cp AppDir/rise-mode-lcd.svg AppDir/.DirIcon

    # Metainfo (opcional, para integração com app stores)
    cat > AppDir/usr/share/metainfo/rise-mode-lcd.metainfo.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<component type="desktop-application">
  <id>rise-mode-lcd</id>
  <name>Rise Mode LCD</name>
  <summary>CPU temperature display for Rise Mode Aura Ice water cooler</summary>
  <description>
    <p>Shows CPU temperature on the built-in LCD of Rise Mode Aura Ice / Husky water coolers.</p>
    <p>Reads hwmon sensors (coretemp, k10temp, zenpower) and sends the hottest core temperature via HID.</p>
  </description>
  <project_license>MIT</project_license>
  <url type="homepage">https://github.com/usuario/rise-mode-lcd</url>
  <launchable type="desktop-id">rise-mode-lcd.desktop</launchable>
  <provides>
    <binary>rise-mode-lcd</binary>
  </provides>
</component>
EOF

    # AppRun
    cat > AppDir/AppRun <<'EOF'
#!/bin/bash
# AppRun entry point for rise-mode-lcd AppImage
set -euo pipefail

HERE="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
export LD_LIBRARY_PATH="${HERE}/usr/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
export PATH="${HERE}/usr/bin${PATH:+:${PATH}}"

# Se chamado sem args e com display, tenta tray; senão headless
if [[ $# -eq 0 ]] && [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]]; then
    exec "${HERE}/usr/bin/rise-mode-lcd" --tray "$@"
else
    exec "${HERE}/usr/bin/rise-mode-lcd" "$@"
fi
EOF
    chmod +x AppDir/AppRun

    # Bundle libs do appindicator (GTK3 vem do host)
    if command -v ldd >/dev/null 2>&1; then
        echo "=== Copiando bibliotecas do appindicator ==="
        for lib in $(ldd rise-mode-lcd 2>/dev/null | awk '/=> \// {print $3}'); do
            case "$(basename "$lib")" in
                libayatana-appindicator3.so.*|libappindicator3.so.*|libayatana-indicator3.so.*|libayatana-ido3*.so.*|libdbusmenu-gtk3.so.*|libdbusmenu-glib.so.*)
                    cp -L "$lib" AppDir/usr/lib/
                    echo "  Bundled: $(basename "$lib")"
                    ;;
            esac
        done
    fi
}

# -----------------------------------------------------------------------------
# Gera AppImage
# -----------------------------------------------------------------------------
build_appimage() {
    echo "=== Gerando AppImage ==="
    if ! command -v appimagetool >/dev/null 2>&1; then
        echo "ERRO: appimagetool não encontrado no PATH"
        exit 1
    fi

    local OUT="rise-mode-lcd-x86_64.AppImage"
    rm -f "$OUT"

    # appimagetool precisa de FUSE; usa --appimage-extract-and-run se não tiver
    if command -v fuse-overlayfs >/dev/null 2>&1 || [[ -e /dev/fuse ]]; then
        ARCH=x86_64 appimagetool AppDir "$OUT"
    else
        echo "FUSE não detectado, usando --appimage-extract-and-run"
        ARCH=x86_64 appimagetool --appimage-extract-and-run AppDir "$OUT"
    fi

    echo ""
    echo "=== SUCESSO ==="
    echo "AppImage criado: $OUT"
    ls -lh "$OUT"
    echo ""
    echo "Para testar:"
    echo "  chmod +x $OUT"
    echo "  ./$OUT --probe"
    echo "  ./$OUT --temp 42 --once"
    echo "  ./$OUT --tray          # modo bandeja (precisa display)"
    echo "  ./$OUT --install       # instala udev + autostart"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
main() {
    echo "========================================="
    echo "  rise-mode-lcd AppImage Builder"
    echo "  Debug mode: $DEBUG_BUILD"
    echo "========================================="
    echo ""

    # Verifica se está no Linux
    if [[ "$(uname -s)" != "Linux" ]]; then
        echo "ERRO: Este script deve rodar no Linux (não no Windows/macOS)"
        exit 1
    fi

    install_deps
    build_binary
    setup_appdir
    build_appimage
}

main "$@"