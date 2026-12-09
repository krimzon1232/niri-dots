#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  Сборка linux-wallpaperengine (нативный рендер Wallpaper Engine для Linux)
#
#  Зачем свой билд: готовый AUR-пакет linux-wallpaperengine-v3-bin собран под
#  x86-64-v3 и на старых CPU падает с "CPU ISA level is lower than required".
#  Сборка из исходников даёт generic x86-64.
#
#  Использование:  ./build-linux-wallpaperengine.sh [--jobs N] [--dir PATH]
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

JOBS=$(nproc 2>/dev/null || echo 2)
SRC_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/linux-wallpaperengine-build"
DEST="$HOME/.local/share/linux-wallpaperengine"
BIN_DIR="$HOME/.local/bin"
REPO_URL="https://github.com/Almamu/linux-wallpaperengine.git"

C_OK=$'\033[1;35m'; C_OFF=$'\033[0m'
step() { printf '\n%s==> %s%s\n' "$C_OK" "$*" "$C_OFF"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --jobs) JOBS=${2:?}; shift 2 ;;
        --dir) SRC_DIR=${2:?}; shift 2 ;;
        -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
        *) echo "неизвестный аргумент: $1" >&2; exit 1 ;;
    esac
done

[ "$(id -u)" -eq 0 ] && { echo "не запускай от root" >&2; exit 1; }

step "зависимости (pacman)"
sudo pacman -S --needed --noconfirm \
    base-devel git cmake \
    lz4 ffmpeg mpv glfw glew freeglut libpulse libcups \
    at-spi2-core nss libxcomposite libxdamage nspr \
    sdl2 glm wayland-protocols xorg-xrandr kissfft

step "исходники → $SRC_DIR"
rm -rf "$SRC_DIR"
git clone --depth 1 "$REPO_URL" "$SRC_DIR"
cd "$SRC_DIR"
git submodule update --init --recursive --depth 1 --jobs 2

step "патч CEF: CMake 4 падает на пустом EXPECTED_HASH"
sed -i 's/EXPECTED_HASH SHA1=${CEF_SHA1}//' CMakeModules/DownloadCEF.cmake
grep -n "EXPECTED_HASH" CMakeModules/DownloadCEF.cmake || echo "    hash check removed"

step "конфигурация и сборка (-j$JOBS)"
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release .. > "$SRC_DIR/configure.log" 2>&1 \
    || { tail -30 "$SRC_DIR/configure.log"; exit 1; }
make -j"$JOBS" > "$SRC_DIR/make.log" 2>&1 || { tail -40 "$SRC_DIR/make.log"; exit 1; }

step "установка → $DEST"
rm -rf "$DEST"
mkdir -p "$DEST"
# -L: разыменовать симлинки, иначе после удаления сборочной папки ломается libkissfft
cp -aL output/. "$DEST"/
mkdir -p "$BIN_DIR"
cat > "$BIN_DIR/linux-wallpaperengine" <<EOF
#!/bin/sh
# linux-wallpaperengine — собран из исходников (generic x86-64)
cd "$DEST" || exit 1
exec ./linux-wallpaperengine "\$@"
EOF
chmod 755 "$BIN_DIR/linux-wallpaperengine"

step "проверка"
cd "$DEST"
if ldd ./linux-wallpaperengine 2>/dev/null | grep -q "not found"; then
    echo "    ВНИМАНИЕ: не хватает библиотек:"
    ldd ./linux-wallpaperengine | grep "not found"
    echo "    поставь их пакетами pacman (или kissfft)"
else
    echo "    все библиотеки найдены"
fi
"$BIN_DIR/linux-wallpaperengine" --help >/dev/null 2>&1 \
    && echo "    бинарник запускается" \
    || echo "    бинарник не запустился — смотри вывод выше"

cat <<EOF

Готово. Дальше:
  ~/.local/bin/wallpaper-start.sh            # запустить обои из конфига
  ~/.config/wallpaper/current                # WE|<id> или STATIC|<путь>
  Mod+Shift+W в niri                          # галерея обоев

Сборочную папку можно удалить: rm -rf "$SRC_DIR"
EOF
