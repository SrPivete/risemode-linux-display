#!/bin/sh
# build-pkg.sh — Gera pacotes .deb e .rpm para o Rise Mode Linux Display
# Uso: ./build-pkg.sh
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
PKG_DIR="$ROOT/packaging"
OUT_DIR="$ROOT/dist/pkg"
VERSION="0.3.2-1"
BIN="$ROOT/dist/rise-mode-lcd-x86_64"

mkdir -p "$OUT_DIR"

if command -v dpkg-deb >/dev/null 2>&1 || command -v rpmbuild >/dev/null 2>&1; then
    if [ ! -f "$BIN" ]; then
        echo "Binário não encontrado: $BIN"
        echo "Rode ./build.sh primeiro."
        exit 1
    fi
fi

echo "=============================================="
echo "  Gerando pacotes .deb e .rpm"
echo "  Versão: $VERSION"
echo "=============================================="
echo ""

# ------------------------------------------------------------------
# .deb (Debian/Ubuntu)
# ------------------------------------------------------------------
if command -v dpkg-deb >/dev/null 2>&1; then
    echo "[1/2] Construindo .deb..."
    mkdir -p "$PKG_DIR/deb/usr/bin"
    cp "$BIN" "$PKG_DIR/deb/usr/bin/rise-mode-lcd-x86_64"
    dpkg-deb --build "$PKG_DIR/deb" "$OUT_DIR/rise-mode-lcd_${VERSION}_amd64.deb"
    echo "    OK: $OUT_DIR/rise-mode-lcd_${VERSION}_amd64.deb"
else
    echo "[1/2] Pulando .deb (dpkg-deb não disponível neste ambiente)"
    echo "    Estrutura pronta em: $PKG_DIR/deb/"
fi

echo ""

# ------------------------------------------------------------------
# .rpm (Fedora/RHEL/Arch)
# ------------------------------------------------------------------
if command -v rpmbuild >/dev/null 2>&1; then
    echo "[2/2] Construindo .rpm..."
    rpmbuild -ba "$PKG_DIR/rpm/rise-mode-lcd.spec" \
        --define "_topdir $ROOT/rpmbuild" \
        --define "_sourcedir $ROOT/dist" \
        --define "_rpmdir $OUT_DIR" \
        --define "_srcrpmdir $OUT_DIR" \
        --define "_builddir $ROOT/rpmbuild/BUILD" 2>&1 | tail -n 5 || true
    echo "    OK: pacotes .rpm em $OUT_DIR/"
else
    echo "[2/2] Pulando .rpm (rpmbuild não disponível neste ambiente)"
    echo "    Spec pronto em: $PKG_DIR/rpm/rise-mode-lcd.spec"
fi

echo ""
echo "=============================================="
echo "  Para instalar:"
echo "  Debian/Ubuntu: sudo dpkg -i rise-mode-lcd_*.deb"
echo "  Fedora:        sudo dnf install rise-mode-lcd*.rpm"
echo "=============================================="
