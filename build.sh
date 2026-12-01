#!/bin/sh
set -eu
cd "$(dirname "$0")"

CC=${CC:-cc}
CFLAGS="-O2 -Wall -Wextra -s"
TRAY_CFLAGS=""
TRAY_LIBS=""
TRAY_DEF=""

if pkg-config --exists ayatana-appindicator3-0.1 2>/dev/null; then
    TRAY_CFLAGS=$(pkg-config --cflags ayatana-appindicator3-0.1)
    TRAY_LIBS=$(pkg-config --libs ayatana-appindicator3-0.1)
    TRAY_DEF="-DHAVE_TRAY -DUSE_AYATANA"
elif pkg-config --exists appindicator3-0.1 2>/dev/null; then
    TRAY_CFLAGS=$(pkg-config --cflags appindicator3-0.1)
    TRAY_LIBS=$(pkg-config --libs appindicator3-0.1)
    TRAY_DEF="-DHAVE_TRAY"
else
    echo "warning: appindicator dev package not found; building headless only"
    echo "  Debian/Ubuntu: sudo apt install libayatana-appindicator3-dev"
    echo "  Fedora:        sudo dnf install libappindicator-gtk3-devel"
    echo "  Arch:          sudo pacman -S libayatana-appindicator"
fi

if [ -n "$TRAY_DEF" ]; then
    # shellcheck disable=SC2086
    $CC $CFLAGS $TRAY_DEF $TRAY_CFLAGS -o rise-mode-lcd src/main.c $TRAY_LIBS
    echo "built rise-mode-lcd (tray)"
elif $CC $CFLAGS -static -o rise-mode-lcd src/main.c 2>/dev/null; then
    echo "built rise-mode-lcd (headless, static)"
else
    $CC $CFLAGS -o rise-mode-lcd src/main.c
    echo "built rise-mode-lcd (headless, dynamic)"
fi

./rise-mode-lcd --selftest

rm -rf AppDir
mkdir -p AppDir/usr/bin AppDir/usr/lib \
    AppDir/usr/share/icons/hicolor/scalable/apps
install -m755 rise-mode-lcd AppDir/usr/bin/rise-mode-lcd
install -m644 packaging/rise-mode-lcd.desktop AppDir/rise-mode-lcd.desktop
install -m644 packaging/rise-mode-lcd.svg \
    AppDir/usr/share/icons/hicolor/scalable/apps/rise-mode-lcd.svg
cp AppDir/usr/share/icons/hicolor/scalable/apps/rise-mode-lcd.svg \
    AppDir/rise-mode-lcd.svg
cp AppDir/rise-mode-lcd.svg AppDir/.DirIcon

# Bundle the tray libraries only; GTK3 comes from the host.
if command -v ldd >/dev/null 2>&1; then
    for lib in $(ldd rise-mode-lcd 2>/dev/null | awk '/=> \// {print $3}'); do
        case "$(basename "$lib")" in
            libayatana-appindicator3.so.*|libappindicator3.so.*|libayatana-indicator3.so.*|libayatana-ido3*.so.*|libdbusmenu-gtk3.so.*|libdbusmenu-glib.so.*)
                cp -L "$lib" AppDir/usr/lib/
                ;;
        esac
    done
fi

cat > AppDir/AppRun <<'EOF'
#!/bin/sh
export LD_LIBRARY_PATH="$APPDIR/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$APPDIR/usr/bin/rise-mode-lcd" "$@"
EOF
chmod +x AppDir/AppRun

if command -v appimagetool >/dev/null 2>&1; then
    ARCH=x86_64 appimagetool AppDir rise-mode-lcd-x86_64.AppImage
else
    echo
    echo "appimagetool not found. AppDir is ready."
    echo "Download it from https://github.com/AppImage/appimagetool/releases"
    echo "and run: ARCH=x86_64 appimagetool AppDir rise-mode-lcd-x86_64.AppImage"
fi
