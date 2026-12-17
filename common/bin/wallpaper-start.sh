#!/bin/sh
# Starts the configured wallpaper on every niri output.
#
# Config file: ~/.config/wallpaper/current, one line:
#   WE|<workshop-id>      Wallpaper Engine scene/video/web via linux-wallpaperengine
#   STATIC|<image-path>   plain image via swaybg
#   VIDEO|<video-path>    mp4/webm/mkv via mpvpaper (fallback: первый кадр в swaybg)
#
# Both renderers are killed first, so switching never leaves two wallpapers stacked.
set -u

# When launched from a session this is already set; when tested over SSH it is
# "tty", which makes linux-wallpaperengine pick no driver at all.
export XDG_SESSION_TYPE=wayland

CFG="$HOME/.config/wallpaper/current"

# Wallpaper Engine may live in any Steam library; fall back to the usual places.
WS=/disk1/Steam/steamapps/workshop/content/431960
if [ ! -d "$WS" ]; then
    for lib in /disk1/Steam /disk1/steam "$HOME/.local/share/Steam" "$HOME/.steam/steam"; do
        if [ -d "$lib/steamapps/workshop/content/431960" ]; then
            WS="$lib/steamapps/workshop/content/431960"
            break
        fi
    done
fi
# общие настройки WE (редактируются из меню настроек)
WE_CONF="$HOME/.config/wallpaper/we.conf"
WE_FPS=30; WE_SILENT=1; WE_SCALING=fill
if [ -f "$WE_CONF" ]; then
    while IFS='=' read -r _k _v; do
        case "$_k" in
            fps) WE_FPS=$_v ;;
            silent) WE_SILENT=$_v ;;
            scaling) WE_SCALING=$_v ;;
        esac
    done < "$WE_CONF"
fi

ASSETS="$(dirname "$(dirname "$(dirname "$WS")")")/common/wallpaper_engine/assets"
DEFAULT_STATIC="$HOME/.local/share/wallpapers/Ant-Dark-wallpapers/Ant-Dark.jpg"
WE_BIN=$(command -v linux-wallpaperengine 2>/dev/null || true)
[ -n "$WE_BIN" ] || WE_BIN="$HOME/.local/bin/linux-wallpaperengine"
[ -x "$WE_BIN" ] || WE_BIN=/usr/local/bin/linux-wallpaperengine

VIDEO_BIN=$(command -v mpvpaper 2>/dev/null || true)

mkdir -p "$(dirname "$CFG")"
[ -s "$CFG" ] || printf 'STATIC|%s\n' "$DEFAULT_STATIC" > "$CFG"

line=$(head -1 "$CFG")
kind=${line%%|*}
value=${line#*|}

# `niri msg outputs` lines look like:
#   Output "Some Make Model Unknown" (DP-3)
# i.e. the connector name is the parenthesised bit at the end.
outs=$(niri msg outputs 2>/dev/null | sed -n 's/^Output ".*" (\(.*\))$/\1/p')

# имя процесса обрезано до 15 символов, поэтому -x по полному имени не срабатывал
# (из-за этого рендереры наслаивались друг на друга)
# Останавливаем предыдущий рендерер. we-pause-watch может держать его в SIGSTOP,
# поэтому сначала CONT, затем TERM, затем KILL — иначе процесс не умирает.
for _name in linux-wallpaperengine swaybg mpvpaper; do
    pkill -CONT -x "$_name" 2>/dev/null
    pkill -TERM -x "$_name" 2>/dev/null
done
pkill -CONT -f 'linux-wallpaperengine --assets-dir' 2>/dev/null
pkill -f 'linux-wallpaperengine --assets-dir' 2>/dev/null
sleep 0.3
for _name in linux-wallpaperengine swaybg mpvpaper; do
    pkill -KILL -x "$_name" 2>/dev/null
done

# Если акцент выбран «из обоев» — пересчитываем его под новые обои.
if [ -f "$HOME/.config/niri-settings/accent" ] \
        && [ "$(head -1 "$HOME/.config/niri-settings/accent" 2>/dev/null)" = "обои" ]; then
    ( sleep 0.5; "$HOME/.local/bin/niri-settings" --wallpaper-accent >/dev/null 2>&1 ) &
fi

case "$kind" in
    WE)
        if [ ! -x "$WE_BIN" ] || [ ! -d "$WS/$value" ]; then
            # Renderer or item missing: fall back to a static wallpaper, not a black screen.
            exec swaybg -i "$DEFAULT_STATIC"
        fi
        set -- --assets-dir "$ASSETS" --fps "$WE_FPS" --scaling "$WE_SCALING" --layer background
        [ "$WE_SILENT" = "1" ] && set -- "$@" --silent
        if [ -n "$outs" ]; then
            for o in $outs; do
                set -- "$@" --screen-root "$o" --bg "$value"
            done
        else
            set -- "$@" --screen-root DP-3 --bg "$value"
        fi
        # per-wallpaper settings (edited with we-props) → --set-property
        PROP_FILE="$HOME/.config/wallpaper/props/$value.conf"
        if [ -f "$PROP_FILE" ]; then
            while IFS='=' read -r prop_key prop_val; do
                case "$prop_key" in
                    ""|"#"*) continue ;;
                esac
                set -- "$@" --set-property "$prop_key=$prop_val"
            done < "$PROP_FILE"
        fi
        exec "$WE_BIN" "$@"
        ;;
    VIDEO)
        if [ -n "$VIDEO_BIN" ] && [ -f "$value" ]; then
            # без -f: процесс остаётся дочерним, его легко прибить при переключении
            exec "$VIDEO_BIN" -l background \
                -o "no-audio loop hwdec=auto panscan=1.0" '*' "$value"
        fi
        # mpvpaper нет или файл не найден — показываем первый кадр статикой
        FRAME="$HOME/.cache/wallpaper-video-frame.jpg"
        if command -v ffmpeg >/dev/null 2>&1 && [ -f "$value" ] \
                && ffmpeg -y -loglevel error -i "$value" -frames:v 1 "$FRAME" 2>/dev/null; then
            exec swaybg -i "$FRAME"
        fi
        exec swaybg -i "$DEFAULT_STATIC"
        ;;
    *)
        exec swaybg -i "${value:-$DEFAULT_STATIC}"
        ;;
esac
