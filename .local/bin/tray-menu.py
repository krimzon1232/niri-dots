#!/usr/bin/env python3
"""Меню трея через fuzzel.

Показывает StatusNotifierItem'ы (иконки трея) с иконками; при выборе:
- если у приложения есть DBusMenu — показывает его пункты в fuzzel и
  «кликает» выбранный пункт через com.canonical.dbusmenu.Event;
- иначе активирует приложение (StatusNotifierItem.Activate).

    tray-menu.py            открыть меню трея
    tray-menu.py --items    показать список айтемов (отладка)
"""
import json
import os
import subprocess
import sys
import time


def _busctl(*args, timeout=10):
    try:
        res = subprocess.run(["busctl", "--user", "--json=short", *args],
                             capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if res.returncode != 0:
        return None
    try:
        return json.loads(res.stdout)
    except ValueError:
        return None


def _gdbus(dest, path, method, *args, timeout=10):
    try:
        return subprocess.run(
            ["gdbus", "call", "--session", "--dest", dest, "--object-path", path,
             "--method", method, *args],
            capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def _prop(payload, key, default=""):
    try:
        entry = payload.get(key) or {}
        if isinstance(entry, dict):
            return entry.get("data", default)
    except AttributeError:
        pass
    return default


def tray_items():
    watcher = _busctl("get-property", "org.kde.StatusNotifierWatcher",
                      "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
                      "RegisteredStatusNotifierItems")
    if not watcher:
        return []
    items = []
    for spec in watcher.get("data") or []:
        bus, _, rest = spec.partition("/")
        path = "/" + rest
        props = _busctl("call", bus, path, "org.freedesktop.DBus.Properties",
                        "GetAll", "s", "org.kde.StatusNotifierItem")
        data = props["data"][0] if props and props.get("data") else {}
        title = _prop(data, "Title") or _prop(data, "Id") or spec
        items.append({
            "spec": spec, "bus": bus, "path": path,
            "id": str(_prop(data, "Id")),
            "title": str(title).strip(),
            "icon": str(_prop(data, "IconName")),
            "menu": str(_prop(data, "Menu") or ""),
            "is_menu": bool(_prop(data, "ItemIsMenu")),
        })
    return items


def pick(prompt, options):
    if not options:
        return None
    lines = []
    for item in options:
        if isinstance(item, tuple):
            label, icon = item
            lines.append("%s\x00icon\x1f%s" % (label, icon) if icon else label)
        else:
            lines.append(item)
    result = subprocess.run(
        ["fuzzel", "--dmenu", "--lines", "16", "--width", "52", "--prompt", prompt + " > "],
        input="\n".join(lines) + "\n", capture_output=True, text=True)
    return result.stdout.split("\x00")[0].strip() or None


def flatten_layout(children, prefix=""):
    out = []
    for entry in children or []:
        node = entry.get("data") if isinstance(entry, dict) else entry
        if not node or len(node) < 3:
            continue
        node_id, props, kids = node[0], node[1] or {}, node[2]
        label = str(_prop(props, "label"))
        kind = _prop(props, "type") or "standard"
        visible = _prop(props, "visible", True)
        enabled = _prop(props, "enabled", True)
        if kind == "separator" or not label:
            continue
        if visible is False:
            continue
        label = label.replace("_", "").replace("&&", "\x00").replace("&", "")
        label = label.replace("\x00", "&")
        full = prefix + label
        if enabled is not False:
            out.append((node_id, full))
        out.extend(flatten_layout(kids, full + " › "))
    return out


def item_menu(item):
    bus, path = item["bus"], item["menu"] or "/MenuBar"
    layout = _busctl("call", bus, path, "com.canonical.dbusmenu", "GetLayout",
                     "iias", "0", "--", "-1", "0")
    if not layout or not layout.get("data"):
        return []
    root = layout["data"][1]
    return flatten_layout(root[2])


def activate(item):
    _gdbus(item["bus"], item["path"], "org.kde.StatusNotifierItem.Activate", "0", "0")


def click(item, item_id):
    _gdbus(item["bus"], item["menu"] or "/MenuBar", "com.canonical.dbusmenu.Event",
           str(item_id), "clicked", "<int32 0>", str(int(time.time())))


def main():
    items = tray_items()
    if "--items-json" in sys.argv:
        print(json.dumps(items, ensure_ascii=False))
        return
    if "--items" in sys.argv:
        for item in items:
            print(item["title"], "|", item["icon"], "|", item["menu"])
        return
    hidden = set()
    try:
        states = json.load(open(os.path.join(os.path.expanduser("~"), ".config/niri-settings/tray-icons.json")))
        hidden = {key for key, mode in states.items() if mode == "скрыто"}
    except (OSError, ValueError):
        pass
    if hidden:
        items = [i for i in items
                 if i.get("id") not in hidden and i.get("title") not in hidden]
    if not items:
        pick("трей", ["В трее нет иконок"])
        return
    entries = []
    for item in items:
        label = item["title"] or item["spec"]
        entries.append((label, item["icon"]) if item["icon"] else label)
    chosen = pick("трей", entries)
    if not chosen:
        return
    item = next((i for i in items if (i["title"] or i["spec"]) == chosen), None)
    if not item:
        return
    menu = item_menu(item)
    if not menu:
        activate(item)
        return
    labels = {label: node_id for node_id, label in menu}
    chosen_menu = pick(item["title"], list(labels))
    if chosen_menu:
        click(item, labels[chosen_menu])


if __name__ == "__main__":
    main()
