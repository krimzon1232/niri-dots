#!/bin/sh
# Держит layout-osd.py живым: если он упал — перезапускаем.
while :; do
    "$HOME/.local/bin/layout-osd.py"
    sleep 1
done
