#!/bin/sh
# Pick a colour from the screen (niri) and put its hex code in the clipboard.
set -u

color=$(niri msg pick-color 2>/dev/null | grep -oE '#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})' | head -1)
[ -z "$color" ] && exit 0

printf '%s' "$color" | wl-copy
notify-send -a niri "Цвет скопирован" "$color"
