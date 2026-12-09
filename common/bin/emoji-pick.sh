#!/bin/sh
# Emoji picker: fuzzel over the Unicode emoji list, result goes to the clipboard.
set -u

CACHE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/emoji"
CACHE="$CACHE_DIR/emoji.tsv"
mkdir -p "$CACHE_DIR"

# Build the cache once from the official Unicode list (names are searchable).
if [ ! -s "$CACHE" ]; then
    tmp=$(mktemp)
    if curl -fsSL --max-time 25 https://unicode.org/Public/emoji/latest/emoji-test.txt -o "$tmp" 2>/dev/null; then
        awk -F'# ' '/; fully-qualified/ {
            split($2, f, " ");
            name = $2;
            sub(/^[^ ]+ [^ ]+ /, "", name);
            printf "%s\t%s\n", f[1], name
        }' "$tmp" > "$CACHE"
    fi
    rm -f "$tmp"
fi

# Offline fallback: a small hand-picked set.
if [ ! -s "$CACHE" ]; then
    printf '%s\t%s\n' \
        "😀" "grinning face" "😂" "joy" "❤️" "red heart" "👍" "thumbs up" \
        "🔥" "fire" "🎉" "party popper" "🚀" "rocket" "✅" "check mark" \
        "❌" "cross mark" "⭐" "star" "🙏" "folded hands" "😍" "heart eyes" \
        "🤔" "thinking" "😎" "sunglasses" "😭" "loudly crying" "💀" "skull" \
        "👀" "eyes" "🤝" "handshake" "💡" "light bulb" "📌" "pushpin" \
        > "$CACHE"
fi

[ "${1:-}" = "--list" ] && { cut -f1,2 "$CACHE"; exit 0; }

sel=$(awk -F'\t' '{ printf "%s  %s\n", $1, $2 }' "$CACHE" \
    | fuzzel --dmenu --lines 12 --width 42 --prompt 'emoji > ')
[ -z "$sel" ] && exit 0

emoji=${sel%% *}
printf '%s' "$emoji" | wl-copy
notify-send -a emoji "Эмодзи скопирован" "$emoji"
