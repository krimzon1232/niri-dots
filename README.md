# niri-dots

Мой конфиг niri + waybar (Arch Linux, Wayland) для двух машин: ноутбука и десктопа.
Всё уже настроено и проверено: бар, уведомления, эмодзи, капс-индикатор, пипетка,
автопрофили питания и интеграция Wallpaper Engine с галереей обоев.

![бар](docs/bar.png)

## Установка одной командой

```bash
curl -fsSL https://raw.githubusercontent.com/krimzon1232/niri-dots/main/bootstrap.sh | bash
```

Скрипт скачивает репозиторий во временный каталог и запускает `install.sh`:
он сам определяет ноутбук/десктоп (по батарее), монитор и режим через
`niri msg outputs`, делает бэкап существующих конфигов в
`~/.config/.dotfiles-backup-*` и раскладывает то, что уже лежит в репозитории.

Полезные варианты:

```bash
# только конфиги, без установки пакетов (по умолчанию)
curl -fsSL .../bootstrap.sh | bash

# вместе с пакетами (нужен sudo)
curl -fsSL .../bootstrap.sh | bash -s -- --packages

# посмотреть, что будет сделано
curl -fsSL .../bootstrap.sh | bash -s -- --dry-run
```

### Поддерживаемые дистрибутивы

| Семейство | Пакетный менеджер | Примеры |
|---|---|---|
| Arch | `pacman` | Arch, CachyOS, EndeavourOS, Manjaro, Artix, Garuda |
| Fedora | `dnf` | Fedora, Nobara |
| Debian/Ubuntu | `apt` | Ubuntu, Debian, Mint, Pop!_OS |
| openSUSE | `zypper` | openSUSE Tumbleweed/Leap |

Конфиги, скрипты и шаблоны от дистрибутива не зависят — различается только шаг
`--packages` (у каждого семейства свой список имён). Определение автоматическое
по `/etc/os-release`, можно переопределить: `NIRI_DOTS_DISTRO=fedora ./install.sh --packages`,
а посмотреть список без установки — `./install.sh --print-packages`.

Оговорки:
- **Ubuntu/Debian**: пакета `niri` в официальных репозиториях нет — поставь его
  отдельно (PPA/сборка); установщик об этом предупредит.
- `xwayland-satellite` есть только в Arch-репозиториях; на других системах XWayland
  обычно уже входит в состав niri-пакета или ставится отдельно.
- `mpvpaper` (видео-обои) — AUR; на Fedora/openSUSE собирается из исходников.


## Что внутри

Репозиторий — классические dotfiles: корень зеркалит `$HOME`, а `hosts/<имя>/`
содержит перекрытия для конкретной машины (тот же относительный путь).

```
.
├── .config/                 # → ~/.config/  (waybar, mako, fuzzel, qt6ct, gtk)
├── .local/bin/              # → ~/.local/bin/ (скрипты и меню)
├── hosts/
│   ├── laptop/.config/      # niri/config.kdl, waybar/config.jsonc (ноут)
│   └── desktop/.config/     #   …то же для ПК
├── docs/                    # скриншоты для README
├── tools/                   # сборка linux-wallpaperengine
├── install.sh               # копирует dotfiles + перекрытия хоста, рендерит __HOME__/__OUTPUT__/__MODE__
└── bootstrap.sh             # скачивает репозиторий и запускает install.sh
```

| Компонент | Файлы |
|---|---|
| niri | `hosts/{laptop,desktop}/.config/niri/config.kdl` |
| waybar (конфиг + тема) | `hosts/*/.config/waybar/config.jsonc`, `.config/waybar/style.css` |
| уведомления | `.config/mako/config` |
| лаунчер | `.config/fuzzel/fuzzel.ini` |
| скрипты | `.local/bin/*` → `~/.local/bin/` |
| автопрофили питания | `.config/power-profile/config`, `.config/systemd/user/power-profile-auto.service` |
| локскрин | `.local/bin/lock-screen.sh` (снимок экрана → блюр → тема swaylock) |
| пауза обоев в играх | `.local/bin/we-pause-watch`, `.config/wallpaper/pause-{apps,mode}`, `.config/systemd/user/we-pause-watch.service` |
| GTK/Qt/Telegram | `.config/gtk-{3,4}.0/gtk.css`, `.config/qt6ct/…`, `.config/systemd/user/app-org.telegram.desktop@autostart.service.d/delay.conf` |
| сборка Wallpaper Engine | `tools/build-linux-wallpaperengine.sh` |

Мелочи, которые уже работают:

- **эмодзи** — `Mod+Period` (fuzzel, ~3960 эмодзи с названиями, результат в буфер)
- **капс-индикатор** — плашка `CAPS` в баре (читает LED клавиатуры через sysfs)
- **фиолетовый акцент в GTK** — `accent-color purple` + CSS-переменные Adwaita
- **пипетка** — `Mod+Shift+G`, hex в буфер + уведомление
- **история буфера** — `Mod+Shift+C` (cliphist; текст, **картинки с превью**, **файлы** `text/uri-list`; выбор возвращает правильный MIME)
- **скриншот области** — `Mod+Shift+S` (grim + slurp)
- **профили питания** (ноут) — на зарядке `performance`, на батарее `balanced`, ниже 20% `power-saver`
- **галерея обоев** — `Mod+Shift+W` (превью из папок Workshop, без пререндера)

## Требования

- Arch Linux (пакеты ставятся через `pacman`)
- Wayland-сессия niri, вход через SDDM (`niri.desktop`)
- Nerd Font: `GeistMono Nerd Font Propo` для бара (установщик скачает сам в `~/.local/share/fonts`),
  `JetBrainsMono Nerd Font` — фолбэк

## Установка

```bash
git clone <этот репозиторий> ~/niri-dots
cd ~/niri-dots
./install.sh --dry-run          # посмотреть, что будет сделано
./install.sh                    # только конфиги (пакеты доставить самому)
```

Полная установка на чистую систему:

```bash
./install.sh --packages                       # + pacman-пакеты
./install.sh --packages --we                  # + сборка linux-wallpaperengine
```

Полезные опции:

| Опция | Что делает |
|---|---|
| `--host laptop\|desktop` | выбрать профиль вручную (по умолчанию — по наличию батареи) |
| `--output DP-3` | имя монитора |
| `--mode 1920x1080@180` | режим, Hz учитывается |
| `--wallpaper /path.jpg` | картинка для `swaybg` (профиль laptop) |
| `--packages` | доставить пакеты через `pacman` |
| `--we` | собрать `linux-wallpaperengine` |
| `--dry-run` | ничего не менять, только показать |

Монитор и режим при запущенном niri определяются автоматически (`niri msg outputs`),
иначе берутся дефолты профиля. Старые конфиги складываются в
`~/.config/.dotfiles-backup-<дата>`.

## Меню настроек

`niri-settings` — меню на fuzzel (открывается по `Mod+I` или шестерёнкой в баре):

| Раздел | Что настраивает |
|---|---|
| Внешний вид | прозрачность, скругление, шрифт бара, иконки, цвет акцента (список со цветными кружками — fuzzel умеет иконки в dmenu) (6 готовых + свой hex, сохраняется; GTK + Qt/KDE через kdeglobals; в баре — CSS-переменная `@accent`, которой заданы и текст, и обводка) |
| Внешний вид → Топ-панель | элементы бара (вкл/выкл модулей), высота, отступы по краям, зазор между плашками, размер и гарнитура шрифта |
| Раскладка | отступы (gaps), центрирование колонки |
| Экран | монитор и режимы, частота (60/120/180 Гц), масштаб, яркость |
| Обои | **три источника**: Wallpaper Engine, файл (zenity), папки Pictures/Downloads/Wallpapers |
| Клавиши | список хоткеев, открыть конфиг в micro, оверлей хоткеев |
| Ввод | раскладка клавиатуры, тап/natural-scroll/dwt, numlock |
| Система | профиль питания, перезагрузка waybar, перечитывание конфига |

Правки стиля идут напрямую в `~/.config/{waybar,mako,fuzzel}`, правки niri — с
валидацией: если `niri validate` не прошёл, конфиг откатывается к прежнему.

**Почему не GTK-окно.** Проверял: GTK4-окно на Wayland не становится по-настоящему
прозрачным (поверхность непрозрачная, CSS-альфа не помогает), а «стеклянный» вид —
главное требование. Fuzzel уже в нашей теме (прозрачность 70%, радиус 14, фиолетовый
акцент), поэтому меню выглядит единообразно и не требует своего окна.

## Горячие клавиши

`Mod` = Super.

| Клавиши | Действие |
|---|---|
| `Mod+T` / `Mod+D` | kitty / fuzzel |
| `Mod+Q` | закрыть окно |
| `Mod+O` | обзор рабочих столов |
| `Mod+H/J/K/L` | фокус по колонкам/окнам |
| `Mod+1…9` | рабочий стол |
| `Mod+R` | ширина колонки (пресеты) |
| `Mod+V` | плавающее окно |
| `Mod+Shift+Slash` | все хоткеи (оверлей niri) |
| `Mod+Period` | эмодзи → буфер |
| `Mod+I` | настройки niri (меню) |
| `Mod+Shift+Period` | выкинуть окно из колонки |
| `Mod+Shift+G` | пипетка (цвет → буфер) |
| `Mod+Shift+S` | скрин области → буфер |
| `Mod+Shift+C` | история буфера |
| `Mod+Shift+X` | меню питания |
| `Mod+Shift+W` | галерея обоев (только desktop, если собран WE) |
| `Mod+Shift+B` | профиль питания: perf → balanced → saver (ноут) |
| `Print` / `Ctrl+Print` / `Alt+Print` | скрин UI / экрана / окна |

## Профили машин

| | laptop | desktop |
|---|---|---|
| конфиг niri | `output` = `eDP-1`, режим 60 Гц, яркость, батарея | `output` = `DP-3`, 180 Гц, без яркости/батареи |
| waybar | модули `backlight`, `battery`, `custom/power-profile` | без них |
| обои | `swaybg` со статичной картинкой | Wallpaper Engine (`wallpaper-start.sh`) + галерея |
| простой | локскрин через 5 мин, экран гаснет на 10 мин | **без автолока**, столько сколько нужно |
| питание | `power-profile-auto.service` | — |

## Пауза обоев в играх и фуллскрине

`we-pause-watch` (systemd user service) выключает рендерер обоев, когда это нужно:

| Что происходит | Действие (режим `auto`) |
|---|---|
| GameMode активен (`gamemoded -s`) | рендерер **завершается** — VRAM свободна для игры |
| процесс игры из `~/.config/wallpaper/pause-apps` | то же |
| окно во весь экран (niri `tile_size` == размер выхода) | рендерер **замораживается** (`SIGSTOP`) |
| всё закончилось | обои возвращаются сами |

Режим задаётся в `~/.config/wallpaper/pause-mode`: `auto` (по умолчанию),
`stop` (всегда завершать), `freeze` (всегда замораживать).
Список игр — `~/.config/wallpaper/pause-apps` (подстрока в командной строке).

```bash
~/.local/bin/we-pause-watch --status     # что видит вотчер и в каком состоянии рендерер
systemctl --user restart we-pause-watch  # после правки конфигов
```

Своя пауза понадобилась потому, что `linux-wallpaperengine --fullscreen-pause`
опирается на `wlr-foreign-toplevel`, а niri этот протокол не отдаёт — встроенная
пауза не срабатывала (рендерер молотил 40% CPU в фуллскрине).

## Wallpaper Engine

`linux-wallpaperengine` рендерит сцены/видео/веб-обои из Steam Workshop нативно,
через `wlr-layer-shell` (niri это поддерживает), без Wine.

```bash
./install.sh --we        # сборка + установка
```

Скрипт сборки специально:

- собирает под generic x86-64 — бинарник `linux-wallpaperengine-v3-bin` из AUR
  требует x86-64-v3 и на старых CPU падает с `CPU ISA level is lower than required`;
- патчит `CMakeModules/DownloadCEF.cmake` (CMake 4 считает пустой `EXPECTED_HASH`
  ошибкой скачивания CEF);
- копирует `output/` с `cp -aL`, иначе симлинки ведут в сборочную папку и ломается
  `libkissfft-float.so.131`.

Пути к библиотеке Steam определяются автоматически (`steamapps/libraryfolders.vdf`)
с фолбэком на `/disk1/Steam`.

### Настройки обоев

У сцен/веб-обоев есть свои свойства (включить дождь, цвета, визуализатор).

```bash
~/.local/bin/we-props              # список свойств текущих обоев → выбор → значение
~/.local/bin/we-props --print      # просто показать, что нашлось
```

Правый клик по плитке в галерее тоже открывает настройки для этих обоев.
Выбранные значения лежат в `~/.config/wallpaper/props/<id>.conf` и передаются
рендереру как `--set-property name=value` при каждом запуске.

Обои выбираются в галерее (`Mod+Shift+W`): сетка превью из `preview.jpg`/`.gif`
внутри папок Workshop, поиск, клик — применить. Статичная картинка — первая плитка.

## Решение проблем

**Приложения считают тему светлой, меню в трее белые.** Портал настроек отдаёт
`prefer-light`. Проверить:

```bash
gdbus call --session --dest org.freedesktop.portal.Desktop \
  --object-path /org/freedesktop/portal/desktop \
  --method org.freedesktop.portal.Settings.Read \
  org.freedesktop.appearance color-scheme     # 1 = dark, 2 = light
```

Лечится `~/.config/xdg-desktop-portal/niri-portals.conf` с
`org.freedesktop.impl.portal.Settings=gtk` и перезапуском
`systemctl --user restart xdg-desktop-portal`.

**`gtk-theme` указывает на неустановленную тему** (например `Breeze` без пакета
`breeze`) — GTK молча уходит в светлую Adwaita. Проверить:
`gsettings get org.gnome.desktop.interface gtk-theme`, `ls /usr/share/themes`.

**Рендереры обоев наслаиваются друг на друга.** Имя процесса обрезается ядром до
15 символов (`linux-wallpaper`), поэтому `pkill -x linux-wallpaperengine` ничего не
убивает. Используй `pkill -f 'linux-wallpaperengine --assets-dir'` (в
`wallpaper-start.sh` уже так).

**У другого пользователя уведомления выглядят «как в niri», а не в KDE.** Пакет
`mako` ставит systemd-user юнит с `BusName=org.freedesktop.Notifications`, поэтому
D-Bus поднимает его любому пользователю, и в Plasma он перехватывает уведомления у
`plasmashell`. Лечится подменой юнита у этого пользователя на пустышку без `BusName`:

```bash
sudo tee /home/USER/.config/systemd/user/mako.service >/dev/null <<'EOF'
[Unit]
Description=mako disabled for this user (Plasma owns notifications)
[Service]
Type=oneshot
ExecStart=/bin/true
EOF
sudo chown USER:USER /home/USER/.config/systemd/user/mako.service
sudo -u USER XDG_RUNTIME_DIR=/run/user/$(id -u USER) systemctl --user daemon-reload
```

После этого один раз перезапустить `plasmashell` у этого пользователя, чтобы он занял
имя `org.freedesktop.Notifications`.

**Акцент GTK не применяется (всё синее).** Причина — переменная `GTK_THEME` в
окружении сессии: с ней GTK4/libadwaita игнорируют `accent-color`. Уберите её из
`environment { }` в конфиге niri, тёмная тема и так задаётся через `gsettings`
(`gtk-theme=Adwaita`, `color-scheme=prefer-dark`).

**Модуль waybar не видит скрипт.** niri не всегда прокидывает `~/.local/bin` в PATH
потомкам — в конфигах пути абсолютные, менять их только вместе с `$HOME`.

## Обновление

```bash
cd ~/niri-dots && git pull && ./install.sh
```

## Благодарности

- [niri](https://github.com/YaLTeR/niri), [waybar](https://github.com/Alexays/Waybar)
- [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) — рендер WE на Linux
