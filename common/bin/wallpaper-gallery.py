#!/usr/bin/env python3
"""Wallpaper Engine gallery for niri.

Shows every subscribed Workshop wallpaper with the preview image that ships
inside each Workshop folder (preview.jpg / .png / .gif — animated GIFs are
played in the grid). No pre-rendering: we just read what Steam already has.

Click (or Enter / double-click) applies the wallpaper via wallpaper-start.sh.
"""

import json
import os
import subprocess
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import Gdk, GdkPixbuf, GLib, Gtk  # noqa: E402

import re


def find_workshop():
    """Locate the Wallpaper Engine Workshop folder in any Steam library."""
    candidates = []
    for base in (
        "~/.local/share/Steam",
        "~/.steam/steam",
        "~/.var/app/com.valvesoftware.Steam/.local/share/Steam",
        "~/snap/steam/common/.local/share/Steam",
    ):
        vdf = os.path.expanduser(os.path.join(base, "steamapps/libraryfolders.vdf"))
        try:
            with open(vdf, errors="ignore") as f:
                text = f.read()
        except OSError:
            continue
        for match in re.finditer(r'"path"\s*"([^"]+)"', text):
            candidates.append(
                os.path.join(match.group(1), "steamapps/workshop/content/431960")
            )
    candidates += [
        "/disk1/Steam/steamapps/workshop/content/431960",
        "/disk1/steam/steamapps/workshop/content/431960",
        "/mnt/Steam/steamapps/workshop/content/431960",
    ]
    for candidate in candidates:
        if os.path.isdir(candidate):
            return candidate
    return None


WS = find_workshop()
CFG = os.path.expanduser("~/.config/wallpaper/current")
START = os.path.expanduser("~/.local/bin/wallpaper-start.sh")
STATIC_IMG = os.path.expanduser(
    "~/.local/share/wallpapers/Ant-Dark-wallpapers/Ant-Dark.jpg"
)

THUMB_W, THUMB_H = 232, 131


def read_current():
    try:
        with open(CFG) as f:
            return f.readline().strip()
    except OSError:
        return ""


def collect():
    items = []

    # static image "wallpaper" first, so it is always reachable
    if os.path.exists(STATIC_IMG):
        items.append(
            {
                "kind": "STATIC",
                "id": "STATIC",
                "title": "Static: Ant-Dark",
                "type": "Image",
                "preview": STATIC_IMG,
            }
        )

    if not WS or not os.path.isdir(WS):
        return items

    for entry in sorted(os.listdir(WS)):
        folder = os.path.join(WS, entry)
        if not os.path.isdir(folder):
            continue
        title, kind, preview = entry, "", None
        project = os.path.join(folder, "project.json")
        try:
            with open(project) as f:
                data = json.load(f)
            title = data.get("title") or data.get("project", {}).get("title") or entry
            kind = (data.get("type") or "").capitalize()
            preview = data.get("preview")
        except (OSError, ValueError):
            pass
        if not preview:
            for candidate in ("preview.jpg", "preview.png", "preview.gif", "preview.webp"):
                if os.path.exists(os.path.join(folder, candidate)):
                    preview = candidate
                    break
        items.append(
            {
                "kind": "WE",
                "id": entry,
                "title": title,
                "type": kind or "?",
                "preview": os.path.join(folder, preview) if preview else None,
            }
        )
    static = [i for i in items if i["kind"] == "STATIC"]
    rest = sorted((i for i in items if i["kind"] != "STATIC"), key=lambda i: i["title"].lower())
    return static + rest


def scaled_pixbuf(path):
    """Load a preview, cover-cropped to the thumbnail box."""
    try:
        src = GdkPixbuf.Pixbuf.new_from_file(path)
    except GLib.Error:
        return None
    if not src:
        return None
    scale = max(THUMB_W / src.get_width(), THUMB_H / src.get_height())
    # rounding: never shrink below the tile, otherwise the crop goes out of bounds
    w = max(THUMB_W, int(round(src.get_width() * scale)))
    h = max(THUMB_H, int(round(src.get_height() * scale)))
    scaled = src.scale_simple(w, h, GdkPixbuf.InterpType.BILINEAR)
    if scaled is None or scaled.get_width() < THUMB_W or scaled.get_height() < THUMB_H:
        return None
    x = min(max(0, (scaled.get_width() - THUMB_W) // 2), scaled.get_width() - THUMB_W)
    y = min(max(0, (scaled.get_height() - THUMB_H) // 2), scaled.get_height() - THUMB_H)
    return scaled.new_subpixbuf(x, y, THUMB_W, THUMB_H)


def apply(item):
    with open(CFG, "w") as f:
        if item["kind"] == "STATIC":
            f.write("STATIC|%s\n" % item["preview"])
        else:
            f.write("WE|%s\n" % item["id"])
    subprocess.Popen(
        [START],
        start_new_session=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    Gtk.main_quit()


class Gallery(Gtk.Window):
    def __init__(self):
        super().__init__(title="Wallpaper Engine — niri")
        self.set_default_size(1180, 800)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.items = collect()
        self.current = read_current()

        provider = Gtk.CssProvider()
        provider.load_from_data(
            b"""
            flowboxchild { padding: 0; }
            .tile { border-radius: 10px; border: 2px solid rgba(143,54,201,0.25); }
            .tile:hover { border-color: rgba(143,54,201,0.9); }
            .tile.current { border-color: #f38ba8; }
            .title { font-size: 11px; font-weight: 600; }
            .meta { font-size: 10px; opacity: 0.55; }
            """
        )
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        header = Gtk.HeaderBar(show_close_button=True)
        header.set_title("Wallpaper Engine")
        header.set_subtitle("%d обоев · клик = применить" % len(self.items))
        self.search = Gtk.SearchEntry(placeholder_text="поиск по названию…")
        self.search.set_width_chars(28)
        self.search.connect("changed", self.on_search)
        header.pack_start(self.search)
        self.set_titlebar(header)

        self.flow = Gtk.FlowBox()
        self.flow.set_selection_mode(Gtk.SelectionMode.NONE)
        self.flow.set_valign(Gtk.Align.START)
        self.flow.set_max_children_per_line(6)
        self.flow.set_min_children_per_line(2)
        self.flow.set_row_spacing(14)
        self.flow.set_column_spacing(14)
        self.flow.set_margin_top(14)
        self.flow.set_margin_bottom(14)
        self.flow.set_margin_start(14)
        self.flow.set_margin_end(14)
        self.flow.set_homogeneous(True)
        self.flow.set_filter_func(self.filter_row)

        count = 0
        for item in self.items:
            child = self.build_tile(item)
            if child is not None:
                self.flow.add(child)
                count += 1

        scroller = Gtk.ScrolledWindow()
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroller.add(self.flow)
        self.add(scroller)

        self.connect("key-press-event", self.on_key)

    def build_tile(self, item):
        box = Gtk.EventBox()
        box.get_style_context().add_class("tile")
        if (item["kind"] == "WE" and self.current == "WE|" + item["id"]) or (
            item["kind"] == "STATIC" and self.current.startswith("STATIC|")
        ):
            box.get_style_context().add_class("current")

        inner = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        inner.set_valign(Gtk.Align.START)

        image = None
        if item["preview"] and os.path.exists(item["preview"]):
            pix = scaled_pixbuf(item["preview"])
            if pix is not None:
                image = Gtk.Image.new_from_pixbuf(pix)
                image.set_size_request(THUMB_W, THUMB_H)
        if image is None:
            image = Gtk.Image.new_from_icon_name("image-missing", Gtk.IconSize.DIALOG)
            image.set_size_request(THUMB_W, THUMB_H)
        inner.pack_start(image, False, False, 0)

        title = Gtk.Label(label=item["title"])
        title.set_ellipsize(3)  # Pango.EllipsizeMode.END
        title.set_max_width_chars(30)
        title.set_tooltip_text("%s\n%s" % (item["title"], item["id"]))
        title.get_style_context().add_class("title")
        inner.pack_start(title, False, False, 0)

        meta = Gtk.Label(label=item["type"])
        meta.get_style_context().add_class("meta")
        inner.pack_start(meta, False, False, 0)

        box.add(inner)
        def on_click(_widget, event, it=item):
            if event.button == 3 and it["kind"] == "WE":  # ПКМ → настройки обоев
                subprocess.Popen(
                    ["python3", os.path.expanduser("~/.local/bin/we-props"), it["id"]],
                    start_new_session=True,
                )
                return True
            apply(it)
            return True

        box.connect("button-press-event", on_click)
        return box

    def filter_row(self, child):
        text = self.search.get_text().strip().lower()
        if not text:
            return True
        tile = child.get_child()
        if tile is None:
            return True
        for lbl in tile.get_children():
            if isinstance(lbl, Gtk.Box):
                for inner in lbl.get_children():
                    if isinstance(inner, Gtk.Label) and text in inner.get_text().lower():
                        return True
        return False

    def on_search(self, _entry):
        self.flow.invalidate_filter()

    def on_key(self, _w, event):
        if event.keyval == Gdk.KEY_Escape:
            Gtk.main_quit()
            return True
        return False


def main():
    if "--print" in sys.argv:
        for item in collect():
            print("%-52s %-8s %s" % (item["title"][:52], item["type"], item["id"]))
        return
    win = Gallery()
    win.connect("destroy", Gtk.main_quit)
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
