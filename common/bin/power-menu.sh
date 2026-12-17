#!/bin/sh
# Power menu — opened from niri (Mod+Shift+X) and from the waybar power button.
# Uses fuzzel in dmenu mode.

set -u

chosen=$(
    printf '%s\n' \
        $'\uf023  Lock' \
        $'\uf08b  Logout' \
        $'\uf186  Suspend' \
        $'\uf01e  Reboot' \
        $'\uf011  Shutdown' \
        | fuzzel --dmenu --lines 5 --width 22 --prompt 'power > '
) || exit 0

case "$chosen" in
    *Lock*)     ~/.local/bin/lock-screen.sh ;;
    *Logout*)   niri msg action quit --skip-confirmation ;;
    *Suspend*)  systemctl suspend ;;
    *Reboot*)   systemctl reboot ;;
    *Shutdown*) systemctl poweroff ;;
esac
