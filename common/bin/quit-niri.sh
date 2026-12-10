#!/bin/sh
# Выход из niri с подтверждением: случайный Mod+Shift+E больше не убивает сессию.
choice=$(printf 'нет\nда, выйти из niri' | fuzzel --dmenu --lines 2 --width 30 \
    --prompt "Выйти из niri? > ")
case "$choice" in
    *выйти*) niri msg action quit ;;
    *) : ;;
esac
