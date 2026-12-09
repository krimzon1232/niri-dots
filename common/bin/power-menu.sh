#!/bin/sh
# Power menu — opened from niri (Mod+Shift+X) and from the waybar power button.
# Uses fuzzel in dmenu mode.

set -u

chosen=$(
    printf '%s\n' Lock Logout Suspend Reboot Shutdown \
        | fuzzel --dmenu --lines 5 --width 20 --prompt 'power > '
) || exit 0

case "$chosen" in
    Lock)     swaylock -f -c 1e1e2e ;;
    Logout)   niri msg action quit --skip-confirmation ;;
    Suspend)  systemctl suspend ;;
    Reboot)   systemctl reboot ;;
    Shutdown) systemctl poweroff ;;
esac
