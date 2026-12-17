#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  niri-dots installer — niri + waybar + mako + fuzzel + мелкие удобства
#
#  Идемпотентен: старые конфиги складываются в ~/.config/.dotfiles-backup-<дата>
#  Ничего не делает от root: запускается обычным пользователем, sudo нужен
#  только для --packages.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

REPO_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOST="" OUTPUT="" MODE="" WALLPAPER=""
DO_PACKAGES=0 DO_WE=0 DRY=0 ASSUME_YES=0 PRINT_PACKAGES=0

C_OK=$'\033[1;35m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'

usage() {
    cat <<'EOF'
Использование: ./install.sh [опции]

  --host laptop|desktop   профиль (по умолчанию — автоопределение по батарее)
  --output NAME           имя монитора: DP-3, eDP-1, HDMI-A-1, ...
  --mode WxH@Hz           режим, например 1920x1080@180
  --wallpaper PATH        картинка для swaybg (профиль laptop)
  --packages              доставить пакеты (pacman/dnf/apt/zypper, спросит sudo)
  --print-packages        показать определённый дистрибутив и список пакетов
  --we                    собрать linux-wallpaperengine (Wallpaper Engine)
  --dry-run               показать, что будет сделано, ничего не меняя
  -y, --yes               не задавать вопросов
  -h, --help              эта справка

Примеры:
  ./install.sh                       # автоопределение, только конфиги
  ./install.sh --host desktop --packages
  ./install.sh --host laptop --output eDP-1 --mode 1920x1080@60
EOF
}

die() { printf '%s✗ %s%s\n' "$C_OK" "$*" "$C_OFF" >&2; exit 1; }
step() { printf '\n%s==> %s%s\n' "$C_OK" "$*" "$C_OFF"; }
note() { printf '%s    %s%s\n' "$C_DIM" "$*" "$C_OFF"; }
run() {
    if [ "$DRY" = 1 ]; then note "[dry] $*"; else "$@"; fi
}

while [ $# -gt 0 ]; do
    case "$1" in
        --host) HOST=${2:?} ; shift 2 ;;
        --output) OUTPUT=${2:?} ; shift 2 ;;
        --mode) MODE=${2:?} ; shift 2 ;;
        --wallpaper) WALLPAPER=${2:?} ; shift 2 ;;
        --packages) DO_PACKAGES=1 ; shift ;;
        --print-packages) PRINT_PACKAGES=1 ; shift ;;
        --we) DO_WE=1 ; shift ;;
        --dry-run) DRY=1 ; shift ;;
        -y|--yes) ASSUME_YES=1 ; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "неизвестный аргумент: $1 (см. --help)" ;;
    esac
done

[ "$(id -u)" -eq 0 ] && die "запусти от обычного пользователя, не от root"

# ─── профиль машины ─────────────────────────────────────────────────────────
if [ -z "$HOST" ]; then
    if compgen -G "/sys/class/power_supply/BAT*" >/dev/null; then
        HOST=laptop
    else
        HOST=desktop
    fi
    note "профиль определён автоматически: $HOST"
fi
case "$HOST" in laptop|desktop) ;; *) die "неизвестный профиль: $HOST" ;; esac
[ -d "$REPO_DIR/hosts/$HOST" ] || die "в репозитории нет профиля $HOST"

# ─── монитор и режим ────────────────────────────────────────────────────────
if [ -z "$OUTPUT" ] && command -v niri >/dev/null 2>&1 && niri msg outputs >/dev/null 2>&1; then
    OUTPUT=$(niri msg outputs | sed -n 's/^Output ".*" (\(.*\))$/\1/p' | head -1)
    note "монитор взят из работающего niri: $OUTPUT"
fi
if [ -z "$MODE" ] && command -v niri >/dev/null 2>&1 && niri msg outputs >/dev/null 2>&1; then
    MODE=$(niri msg outputs \
        | sed -n 's/.*Current mode: \([0-9]\+x[0-9]\+\) @ \([0-9.]\+\) Hz.*/\1@\2/p' \
        | head -1 | awk -F@ '{ printf "%s@%d", $1, $2 + 0.5 }')
    [ -n "$MODE" ] && note "режим взят из работающего niri: $MODE"
fi
case "$HOST" in
    laptop)  OUTPUT=${OUTPUT:-eDP-1}; MODE=${MODE:-1920x1080@60} ;;
    desktop) OUTPUT=${OUTPUT:-DP-3};  MODE=${MODE:-1920x1080@180} ;;
esac
note "итог: $HOST · $OUTPUT · $MODE"

# ─── пакеты (Arch / Fedora / Debian-Ubuntu / openSUSE) ──────────────────────
# Семейство можно переопределить: NIRI_DOTS_DISTRO=fedora ./install.sh --packages
distro_family() {
    local id="" like="" line
    if [ -n "${NIRI_DOTS_DISTRO:-}" ]; then
        id=$NIRI_DOTS_DISTRO
    elif [ -r /etc/os-release ]; then
        while IFS='=' read -r key value; do
            case "$key" in
                ID) id=${value//\"/} ;;
                ID_LIKE) like=${value//\"/} ;;
            esac
        done < /etc/os-release
    fi
    case "$id $like" in
        *cachyos*|*arch*|*endeavour*|*manjaro*|*artix*|*garuda*) echo arch ;;
        *fedora*|*nobara*|*centos*|*rhel*) echo fedora ;;
        *ubuntu*|*debian*|*mint*|*pop*) echo debian ;;
        *suse*) echo suse ;;
        *) echo unknown ;;
    esac
}

DISTRO_FAMILY=$(distro_family)
PKGS_LAPTOP=()
case "$DISTRO_FAMILY" in
    arch)
        PKGS_BASE=(niri waybar mako fuzzel swaybg swayidle swaylock xwayland-satellite
                   grim slurp wl-clipboard cliphist brightnessctl polkit-gnome jq
                   python python-gobject curl ttf-jetbrains-mono-nerd papirus-icon-theme
                   xdg-desktop-portal xdg-desktop-portal-gtk qt6ct)
        PKGS_LAPTOP=(power-profiles-daemon)
        PKG_CMD=(sudo pacman -S --needed --noconfirm)
        ;;
    fedora)
        PKGS_BASE=(niri waybar mako fuzzel swaybg swayidle swaylock grim slurp
                   wl-clipboard cliphist brightnessctl polkit-gnome jq python3
                   python3-gobject curl jetbrains-mono-fonts-all papirus-icon-theme
                   xdg-desktop-portal xdg-desktop-portal-gtk qt6ct)
        PKGS_LAPTOP=(power-profiles-daemon)
        PKG_CMD=(sudo dnf install -y)
        ;;
    debian)
        PKGS_BASE=(waybar mako-notifier fuzzel swaybg swayidle swaylock grim slurp
                   wl-clipboard cliphist brightnessctl polkit-gnome jq python3
                   python3-gi curl fonts-jetbrains-mono papirus-icon-theme
                   xdg-desktop-portal xdg-desktop-portal-gtk qt6ct)
        PKGS_LAPTOP=(power-profiles-daemon)
        PKG_CMD=(sudo apt-get install -y)
        ;;
    suse)
        PKGS_BASE=(waybar mako fuzzel swaybg swayidle swaylock grim slurp
                   wl-clipboard cliphist brightnessctl polkit-gnome jq python3
                   python3-gobject curl jetbrains-mono-fonts papirus-icon-theme
                   xdg-desktop-portal xdg-desktop-portal-gtk qt6ct)
        PKGS_LAPTOP=(power-profiles-daemon)
        PKG_CMD=(sudo zypper install -y)
        ;;
    *)
        PKGS_BASE=()
        PKG_CMD=(true)
        ;;
esac

if [ "$PRINT_PACKAGES" = 1 ]; then
    note "дистрибутив: $DISTRO_FAMILY"
    note "команда:     ${PKG_CMD[*]}"
    note "пакеты:      ${PKGS_BASE[*]:-—}"
    note "ноутбук:     ${PKGS_LAPTOP[*]:-—}"
    exit 0
fi

if [ "$DO_PACKAGES" = 1 ]; then
    [ "$DISTRO_FAMILY" = unknown ] && \
        die "неизвестный дистрибутив; поставь пакеты вручную (см. README)"
    step "пакеты ($DISTRO_FAMILY)"
    pkgs=("${PKGS_BASE[@]}")
    [ "$HOST" = laptop ] && pkgs+=("${PKGS_LAPTOP[@]}")
    if [ "$DISTRO_FAMILY" = debian ]; then
        note "в Ubuntu/Debian пакета niri нет — поставь отдельно (PPA или сборка)"
    fi
    # не падаем, если часть имён недоступна в этом репозитории
    run "${PKG_CMD[@]}" "${pkgs[@]}" || note "часть пакетов не установилась — проверь имена вручную"
fi

# ─── бэкап текущих конфигов ─────────────────────────────────────────────────
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.config/.dotfiles-backup-$STAMP"
step "бэкап текущих конфигов → $BACKUP"
for target in niri waybar mako fuzzel power-profile systemd/user/power-profile-auto.service; do
    src="$HOME/.config/$target"
    [ -e "$src" ] || continue
    note "backup: $target"
    if [ "$DRY" = 0 ]; then
        mkdir -p "$BACKUP/$(dirname "$target")"
        cp -a "$src" "$BACKUP/$target"
    fi
done

# ─── рендер шаблонов ────────────────────────────────────────────────────────
render() {
    sed -e "s|__HOME__|$HOME|g" \
        -e "s|__OUTPUT__|$OUTPUT|g" \
        -e "s|__MODE__|$MODE|g" "$1"
}
install_rendered() {
    local src=$1 dst=$2 mode=${3:-644}
    mkdir -p "$(dirname "$dst")"
    if [ "$DRY" = 1 ]; then
        note "[dry] $src → $dst"
        return 0
    fi
    render "$src" > "$dst"
    chmod "$mode" "$dst"
}

step "шрифт GeistMono Nerd Font (текст бара)"
if fc-list 2>/dev/null | grep -qi "GeistMono Nerd Font"; then
    note "уже установлен"
else
    if [ "$DRY" = 1 ]; then
        note "[dry] скачать GeistMono.tar.xz в ~/.local/share/fonts"
    else
        mkdir -p "$HOME/.local/share/fonts/GeistMonoNF"
        if curl -fsSL -o /tmp/geistmono.tar.xz \
            https://github.com/ryanoasis/nerd-fonts/releases/latest/download/GeistMono.tar.xz; then
            tar -xf /tmp/geistmono.tar.xz -C "$HOME/.local/share/fonts/GeistMonoNF"
            rm -f /tmp/geistmono.tar.xz
            fc-cache -f >/dev/null 2>&1
            note "шрифт установлен"
        else
            note "не удалось скачать — бар останется на JetBrainsMono NF (фолбэк)"
        fi
    fi
fi

step "акцент GTK под палитру"
for ver in 3.0 4.0; do
    file="$HOME/.config/gtk-$ver/gtk.css"
    src="$REPO_DIR/.config/gtk-$ver/gtk.css"
    if [ "$DRY" = 1 ]; then
        note "[dry] accent → $file"
        continue
    fi
    mkdir -p "$(dirname "$file")"; touch "$file"
    if ! grep -q "акцент под палитру" "$file"; then
        printf '\n' >> "$file"
        cat "$src" >> "$file"
        note "accent → $file"
    fi
done
if [ "$DRY" = 0 ] && command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface accent-color 'purple' 2>/dev/null || true
fi

step "конфиги"
# общие dotfiles из корня репозитория (зеркало ~)
install_rendered "$REPO_DIR/.config/waybar/style.css"          "$HOME/.config/waybar/style.css"
install_rendered "$REPO_DIR/.config/qt6ct/colors/niri-dots.conf" "$HOME/.config/qt6ct/colors/niri-dots.conf"
install_rendered "$REPO_DIR/.config/qt6ct/qt6ct.conf"          "$HOME/.config/qt6ct/qt6ct.conf"
install_rendered "$REPO_DIR/.config/mako/config"               "$HOME/.config/mako/config"
install_rendered "$REPO_DIR/.config/fuzzel/fuzzel.ini"         "$HOME/.config/fuzzel/fuzzel.ini"
# профиль машины: niri + waybar (перекрывает общие, если бы они были)
install_rendered "$REPO_DIR/hosts/$HOST/.config/niri/config.kdl"     "$HOME/.config/niri/config.kdl"
install_rendered "$REPO_DIR/hosts/$HOST/.config/waybar/config.jsonc" "$HOME/.config/waybar/config.jsonc"

if [ -n "$WALLPAPER" ] && [ "$DRY" = 0 ]; then
    note "swaybg → $WALLPAPER"
    sed -i "s|spawn-at-startup \"swaybg\".*|spawn-at-startup \"swaybg\" \"-i\" \"$WALLPAPER\"|" \
        "$HOME/.config/niri/config.kdl"
fi

step "скрипты → ~/.local/bin"
mkdir -p "$HOME/.local/bin"
for script in "$REPO_DIR"/.local/bin/*; do
    install_rendered "$script" "$HOME/.local/bin/$(basename "$script")" 755
done

# список процессов-игр: не перезаписываем, если пользователь его правил
if [ ! -f "$HOME/.config/wallpaper/pause-apps" ]; then
    step "конфиг пауз Wallpaper Engine"
    install_rendered "$REPO_DIR/.config/wallpaper/pause-apps" "$HOME/.config/wallpaper/pause-apps"
fi
if [ ! -f "$HOME/.config/wallpaper/pause-mode" ]; then
    install_rendered "$REPO_DIR/.config/wallpaper/pause-mode" "$HOME/.config/wallpaper/pause-mode"
fi

# конфиг профилей питания не перезаписываем, если пользователь его правил
if [ ! -f "$HOME/.config/power-profile/config" ]; then
    step "конфиг автопрофилей питания"
    install_rendered "$REPO_DIR/.config/power-profile/config" "$HOME/.config/power-profile/config"
else
    note "~/.config/power-profile/config уже есть — не трогаю"
fi

# ─── systemd (только ноут) ──────────────────────────────────────────────────
if [ "$HOST" = desktop ]; then
    step "systemd: пауза Wallpaper Engine в играх/фуллскрине"
    install_rendered "$REPO_DIR/.config/systemd/user/we-pause-watch.service" \
        "$HOME/.config/systemd/user/we-pause-watch.service"
    run systemctl --user daemon-reload
    run systemctl --user enable --now we-pause-watch.service
fi

if [ "$HOST" = laptop ]; then
    step "systemd: автопереключение профилей питания"
    install_rendered "$REPO_DIR/.config/systemd/user/power-profile-auto.service" \
        "$HOME/.config/systemd/user/power-profile-auto.service"
    run systemctl --user daemon-reload
    run systemctl --user enable --now power-profile-auto.service
fi

# Telegram: задержка автозапуска, чтобы он успел прочитать акцент (особенно
# если акцент берётся из обоев и пересчитывается после их запуска)
if [ -f "$HOME/.config/autostart/org.telegram.desktop.desktop" ]; then
    step "Telegram: задержка автозапуска (3 с)"
    install_rendered "$REPO_DIR/.config/systemd/user/app-org.telegram.desktop@autostart.service.d/delay.conf" \
        "$HOME/.config/systemd/user/app-org.telegram.desktop@autostart.service.d/delay.conf"
    run systemctl --user daemon-reload
fi

# дубликат bluetooth в трее: модуль waybar уже есть
if command -v blueman-applet >/dev/null 2>&1; then
    step "bluetooth: убрать иконку blueman из трея"
    run systemctl --user mask app-blueman@autostart.service
    run systemctl --user stop app-blueman@autostart.service
fi

# ─── проверки ───────────────────────────────────────────────────────────────
step "проверка"
if [ "$DRY" = 0 ] && command -v niri >/dev/null 2>&1; then
    if niri validate -c "$HOME/.config/niri/config.kdl" >/dev/null 2>&1; then
        note "niri config: valid"
    else
        note "niri config: ОШИБКА (niri validate -c ~/.config/niri/config.kdl)"
    fi
fi
if [ "$DRY" = 0 ] && command -v python3 >/dev/null 2>&1; then
    python3 -c "import json,sys;json.load(open('$HOME/.config/waybar/config.jsonc'))" \
        && note "waybar config: JSON ok"
fi

# ─── Wallpaper Engine ───────────────────────────────────────────────────────
if [ "$DO_WE" = 1 ]; then
    step "сборка linux-wallpaperengine"
    run bash "$REPO_DIR/tools/build-linux-wallpaperengine.sh"
fi

step "готово"
cat <<EOF
  профиль:  $HOST
  монитор:  $OUTPUT @ $MODE
  конфиги:  ~/.config/{niri,waybar,mako,fuzzel,power-profile}
  скрипты:  ~/.local/bin/{power-menu,wallpaper-*,emoji-pick,capslock-state,color-pick,power-profile*}
  бэкап:    $BACKUP

Дальше: выйти из сессии → в SDDM выбрать niri. Mod+Shift+/ — все горячие клавиши.
EOF
if [ "$HOST" = desktop ] && [ "$DO_WE" = 0 ]; then
    note "обои на десктопе берутся из Wallpaper Engine; без --we будет статичная картинка"
fi
