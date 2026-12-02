#!/bin/sh
# build.sh — compila o binário release e o debug em dist/
set -eu
cd "$(dirname "$0")"

CC=${CC:-cc}
CFLAGS="-std=c11 -O2 -Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2"
mkdir -p dist

build() {
    out=$1
    shift
    if $CC $CFLAGS "$@" -static -o "$out" src/*.c 2>/dev/null; then
        echo "built $out (static)"
    else
        $CC $CFLAGS "$@" -o "$out" src/*.c
        echo "built $out (dynamic)"
    fi
}

build dist/rise-mode-lcd-x86_64 -s
build dist/rise-mode-lcd-x86_64-debug -g

echo
echo "Teste:"
echo "  dist/rise-mode-lcd-x86_64 --probe"
echo "  dist/rise-mode-lcd-x86_64 --temp 42 --once"