#!/bin/sh
# Красивый локскрин: снимает рабочий стол, размывает его и показывает
# под индикатором swaylock (фиолетовый акцент в тон бару).
#
#   lock-screen.sh          заблокировать экран
#   LOCK_BLUR=0 lock-screen.sh   без блюра, просто затемнённый снимок
set -u

export XDG_SESSION_TYPE=wayland

# акцент — тот же, что в баре (@define-color accent в waybar/style.css)
ACCENT=$(sed -n 's/.*@define-color accent #\([0-9a-fA-F]\{6\}\).*/\1/p' \
    "${HOME}/.config/waybar/style.css" 2>/dev/null | head -1)
[ -n "$ACCENT" ] || ACCENT=8f36c9

img="${XDG_RUNTIME_DIR:-/tmp}/lockscreen.png"
raw="${img}.raw.png"

fallback() {
    rm -f "$raw"
    exec swaylock -f -c 1e1e2e
}

# ── снимок экрана (если niri недоступен — просто тёмный фон) ──
grim "$raw" 2>/dev/null || fallback
[ -s "$raw" ] || fallback

# ── блюр: уменьшить → размыть → вернуть размер (быстро и без артефактов) ──
if [ "${LOCK_BLUR:-1}" = "1" ]; then
    if ! ffmpeg -loglevel error -y -i "$raw" \
        -vf "scale=480:-2:flags=bilinear,boxblur=8:3,scale=iw*4:ih*4:flags=bilinear,vignette=angle=PI/5,eq=brightness=-0.05:saturation=0.9,colorbalance=bs=0.06:bm=0.03" \
        -frames:v 1 "$img" 2>/dev/null; then
        mv "$raw" "$img"
    fi
else
    if ! ffmpeg -loglevel error -y -i "$raw" -vf "eq=brightness=-0.15:saturation=0.8" \
        -frames:v 1 "$img" 2>/dev/null; then
        mv "$raw" "$img"
    fi
fi
rm -f "$raw"

exec swaylock -f -s fill -i "$img" -c 1e1e2e \
    --font "Geist" --font-size 15 \
    --indicator-radius 130 --indicator-thickness 5 \
    --ring-color ${ACCENT}ff --ring-ver-color ${ACCENT}ff --ring-wrong-color f38ba8ff \
    --ring-clear-color a6e3a1ff --ring-caps-lock-color f9e2afff \
    --inside-color 1e1e2e4d --inside-ver-color 1e1e2e99 --inside-wrong-color 1e1e2e99 \
    --inside-clear-color 1e1e2e99 --inside-caps-lock-color 1e1e2e99 \
    --line-color 1e1e2e00 --line-ver-color 1e1e2e00 --line-wrong-color 1e1e2e00 \
    --line-clear-color 1e1e2e00 --line-caps-lock-color 1e1e2e00 \
    --key-hl-color ${ACCENT}b3 --bs-hl-color f38ba8b3 \
    --separator-color 1e1e2e00 \
    --text-color cdd6f4ff --text-ver-color cdd6f4ff --text-wrong-color f38ba8ff \
    --layout-text-color cdd6f4ff \
    --indicator-caps-lock --show-failed-attempts
