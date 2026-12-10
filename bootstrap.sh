#!/usr/bin/env bash
# Установка niri-dots одной командой:
#   curl -fsSL https://raw.githubusercontent.com/krimzon1232/niri-dots/main/bootstrap.sh | bash
# Аргументы прокидываются в install.sh, например:  ... | bash -s -- --packages --dry-run
set -euo pipefail

REPO="${NIRI_DOTS_REPO:-krimzon1232/niri-dots}"
REF="${NIRI_DOTS_REF:-main}"

say() { printf '\033[1;35m::\033[0m %s\n' "$*"; }

say "качаю $REPO@$REF"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

curl -fsSL "https://codeload.github.com/$REPO/tar.gz/$REF" \
    | tar -xz -C "$TMP" --strip-components=1

[ -f "$TMP/install.sh" ] || { echo "install.sh не найден в архиве" >&2; exit 1; }

say "запускаю install.sh ${*:-}"
# stdin переводим на терминал: он занят скриптом из curl (важно для sudo-пароля)
bash "$TMP/install.sh" "$@" < /dev/tty
