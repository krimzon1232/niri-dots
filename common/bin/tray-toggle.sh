#!/bin/sh
# Трей-«шторка»: открывает/закрывает отдельную панель waybar с иконками трея.
set -u
CONF="$HOME/.config/waybar/tray-popup.jsonc"
STYLE="$HOME/.config/waybar/tray-popup.css"

if pgrep -f "waybar -c $CONF" >/dev/null 2>&1; then
    pkill -f "waybar -c $CONF"
    exit 0
fi

# авто-закрытие через 20 с, если не закрыли руками
setsid timeout 20 waybar -c "$CONF" -s "$STYLE" >/dev/null 2>&1 &
