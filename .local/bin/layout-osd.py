#!/usr/bin/env python3
"""Маленький OSD при смене раскладки (GTK3 + gtk-layer-shell).

Конфиг: ~/.config/layout-osd/config
    anchor=bottom-center      top-left | top-center | top-right | center
    margin=24                 bottom-left | bottom-center | bottom-right
    timeout=900
    font-size=18
"""
import json
import os
import subprocess
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("GtkLayerShell", "0.1")
from gi.repository import GLib, Gtk, GtkLayerShell  # noqa: E402

CONFIG = os.path.expanduser("~/.config/layout-osd/config")
WAYBAR_CSS = os.path.expanduser("~/.config/waybar/style.css")
DEFAULTS = {"anchor": "bottom-center", "margin": "24", "timeout": "900", "font-size": "18"}

EDGES = {
    "top-left": ((GtkLayerShell.Edge.TOP, GtkLayerShell.Edge.LEFT)),
    "top-center": ((GtkLayerShell.Edge.TOP,)),
    "top-right": ((GtkLayerShell.Edge.TOP, GtkLayerShell.Edge.RIGHT)),
    "center": (),
    "bottom-left": ((GtkLayerShell.Edge.BOTTOM, GtkLayerShell.Edge.LEFT)),
    "bottom-center": ((GtkLayerShell.Edge.BOTTOM,)),
    "bottom-right": ((GtkLayerShell.Edge.BOTTOM, GtkLayerShell.Edge.RIGHT)),
}


def config():
    values = dict(DEFAULTS)
    try:
        for line in open(CONFIG):
            line = line.strip()
            if "=" in line and not line.startswith("#"):
                key, _, value = line.partition("=")
                values[key.strip()] = value.strip()
    except OSError:
        pass
    return values


def accent_rgb():
    """Акцент берём из того же места, что и бар (@define-color accent)."""
    try:
        import re
        text = open(WAYBAR_CSS).read()
        match = re.search(r"@define-color accent #([0-9a-fA-F]{6})", text)
        if match:
            value = match.group(1)
            return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))
    except OSError:
        pass
    return (143, 54, 201)


def current_layout():
    try:
        result = subprocess.run(["niri", "msg", "--json", "keyboard-layouts"],
                                capture_output=True, text=True, timeout=5)
        data = json.loads(result.stdout or "{}")
        names = data.get("names") or []
        index = data.get("current_idx", 0)
        if 0 <= index < len(names):
            return names[index]
    except (OSError, subprocess.TimeoutExpired, ValueError):
        pass
    return None


class Osd:
    def __init__(self, cfg):
        self.cfg = cfg
        self.hide_source = None

        self.window = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
        self.window.set_decorated(False)
        self.window.set_app_paintable(True)
        screen = self.window.get_screen()
        visual = screen.get_rgba_visual() if screen else None
        if visual:
            self.window.set_visual(visual)

        font = int(cfg.get("font-size", "18"))
        r, g, b = accent_rgb()
        css = ("""
        window { background: transparent; }
        #osd {
            background-color: rgba(24, 20, 31, 0.90);
            border: 1px solid rgba(%d, %d, %d, 0.70);
            border-radius: 14px;
            padding: 6px 22px;
            color: #ffffff;
            font-size: %dpx;
            font-weight: 600;
        }
        """ % (r, g, b, font)).encode()
        provider = Gtk.CssProvider()
        provider.load_from_data(css)
        Gtk.StyleContext.add_provider_for_screen(
            screen, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        GtkLayerShell.init_for_window(self.window)
        GtkLayerShell.set_namespace(self.window, "layout-osd")
        GtkLayerShell.set_layer(self.window, GtkLayerShell.Layer.OVERLAY)

        margin = int(cfg.get("margin", "24"))
        for edge in EDGES.get(cfg.get("anchor", "bottom-center"), EDGES["bottom-center"]):
            GtkLayerShell.set_anchor(self.window, edge, True)
        for edge in (GtkLayerShell.Edge.LEFT, GtkLayerShell.Edge.RIGHT,
                     GtkLayerShell.Edge.TOP, GtkLayerShell.Edge.BOTTOM):
            GtkLayerShell.set_margin(self.window, edge, margin)

        box = Gtk.Box()
        box.set_name("osd")
        self.label = Gtk.Label()
        box.pack_start(self.label, False, False, 0)
        self.window.add(box)
        self.window.show_all()
        self.window.hide()

    def rebuild(self):
        """Пересобрать окно после смены конфига (якорь/отступ/шрифт)."""
        self.window.destroy()
        self.__init__(config())

    def show(self, text):
        self.label.set_text(text)
        self.window.show_all()
        if self.hide_source is not None:
            GLib.source_remove(self.hide_source)
        self.hide_source = GLib.timeout_add(
            int(self.cfg.get("timeout", "900")), self.hide)

    def hide(self):
        self.window.hide()
        self.hide_source = None
        return False


def main():
    if "--once" in sys.argv:
        cfg = config()
        osd = Osd(cfg)
        text = current_layout()
        if text:
            osd.show(text)
            GLib.timeout_add(int(cfg.get("timeout", "900")), Gtk.main_quit)
            Gtk.main()
        return

    cfg = config()
    osd = Osd(cfg)
    state = {
        "last": current_layout(),
        "mtime": os.path.getmtime(CONFIG) if os.path.exists(CONFIG) else 0,
        "css_mtime": os.path.getmtime(WAYBAR_CSS) if os.path.exists(WAYBAR_CSS) else 0,
    }

    def poll():
        try:
            mtime = os.path.getmtime(CONFIG)
        except OSError:
            mtime = 0
        try:
            css_mtime = os.path.getmtime(WAYBAR_CSS)
        except OSError:
            css_mtime = 0
        if mtime != state["mtime"] or css_mtime != state["css_mtime"]:
            state["mtime"] = mtime
            state["css_mtime"] = css_mtime
            osd.rebuild()
        text = current_layout()
        if text and text != state["last"]:
            state["last"] = text
            osd.show(text)
        return True

    GLib.timeout_add(500, poll)
    Gtk.main()


if __name__ == "__main__":
    main()
