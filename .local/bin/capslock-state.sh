#!/bin/sh
# Caps Lock state for waybar, read from the keyboard LED in sysfs.
# niri updates these LEDs, so this follows the real Caps Lock state.
led=$(ls /sys/class/leds/*::capslock/brightness 2>/dev/null | head -1)

if [ -n "$led" ] && [ "$(cat "$led" 2>/dev/null)" = "1" ]; then
    printf '{"text":"CAPS","class":"on","tooltip":"Caps Lock включён"}\n'
else
    printf '{"text":"","class":"off"}\n'
fi
