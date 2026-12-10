#!/bin/sh
# Иконка стрелки трея: вниз, если шторка открыта, иначе вверх.
if pgrep -f "waybar -c $HOME/.config/waybar/tray-popup.jsonc" >/dev/null 2>&1; then
    printf '\uf107\n'   # chevron-down
else
    printf '\uf106\n'   # chevron-up
fi
