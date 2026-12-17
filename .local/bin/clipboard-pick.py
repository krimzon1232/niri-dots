#!/usr/bin/env python3
"""История буфера обмена: fuzzel-меню с превью картинок и именами файлов.

История хранится cliphist (wl-paste --watch cliphist store).  В меню:
- текст — первая строка;
- картинки — миниатюра (ffmpeg → кэш) и размер;
- скопированные файлы (text/uri-list) — имена файлов + превью, если это картинка.

Выбор восстанавливает запись с правильным MIME (image/*, text/uri-list, текст).
"""
import hashlib
import json
import os
import subprocess
import sys

HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".cache/niri-dots/clip-thumbs")


def _run(args, data=None, timeout=10):
    try:
        return subprocess.run(args, input=data, capture_output=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None


def entries():
    res = _run(["cliphist", "list"])
    if not res:
        return []
    items = []
    for raw in res.stdout.decode("utf-8", "replace").splitlines():
        if "\t" not in raw:
            continue
        ident, _, content = raw.partition("\t")
        if not ident.strip().isdigit():
            continue
        items.append((ident.strip(), content))
    return items


def mime_of(content):
    if content.startswith("[[ binary data"):
        low = content.lower()
        for fmt, mime in (("png", "image/png"), ("jpeg", "image/jpeg"),
                          ("jpg", "image/jpeg"), ("webp", "image/webp"),
                          ("gif", "image/gif"), ("bmp", "image/bmp")):
            if " %s" % fmt in low:
                return mime
        return "application/octet-stream"
    if content.lstrip().startswith("file://"):
        return "text/uri-list"
    return None


def image_thumb(ident, mime):
    ext = {"image/png": "png", "image/jpeg": "jpg", "image/webp": "webp",
           "image/gif": "gif", "image/bmp": "bmp"}.get(mime, "bin")
    key = hashlib.md5(("%s:%s:%s" % (ident, mime, content_size(ident))).encode()).hexdigest()
    out = os.path.join(CACHE, key + ".png")
    if os.path.exists(out):
        return out
    os.makedirs(CACHE, exist_ok=True)
    res = _run(["cliphist", "decode", ident])
    if not res or not res.stdout:
        return None
    tmp = os.path.join(CACHE, key + ".src." + ext)
    try:
        with open(tmp, "wb") as handle:
            handle.write(res.stdout)
        _run(["ffmpeg", "-y", "-v", "error", "-i", tmp, "-frames:v", "1",
              "-vf", "scale=96:96:force_original_aspect_ratio=decrease,"
                     "pad=96:96:(ow-iw)/2:(oh-ih)/2:color=0x1e1e2e", out])
        os.unlink(tmp)
    except OSError:
        return None
    return out if os.path.exists(out) else None


def content_size(ident):
    res = _run(["cliphist", "decode", ident])
    return len(res.stdout) if res and res.stdout else 0


def file_names(content):
    names = []
    for line in content.splitlines():
        line = line.strip()
        if line.startswith("file://"):
            from urllib.parse import unquote
            names.append(os.path.basename(unquote(line[7:])))
    return names


def build():
    rows = []
    for ident, content in entries()[:40]:
        mime = mime_of(content)
        if mime and mime.startswith("image/"):
            thumb = image_thumb(ident, mime)
            info = content.replace("[[ binary data", "").replace("]]", "").strip()
            label = "Картинка: %s" % info
            rows.append((label, thumb, ident, mime))
        elif mime == "text/uri-list":
            names = file_names(content) or [content.strip()[:60]]
            label = "Файлы: %s" % ", ".join(names[:3])
            if len(names) > 3:
                label += " +%d" % (len(names) - 3)
            thumb = None
            first = names[0] if names else ""
            for line in content.splitlines():
                if line.strip().startswith("file://"):
                    from urllib.parse import unquote
                    path = unquote(line.strip()[7:])
                    thumb = extension_thumb(path)
                    break
            rows.append((label, thumb, ident, mime))
        else:
            text = content.strip().replace("\n", " ")[:80] or "(пусто)"
            rows.append((text, None, ident, None))
    return rows


def extension_thumb(path):
    if not os.path.isfile(path):
        return None
    if not path.lower().endswith((".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp")):
        return None
    os.makedirs(CACHE, exist_ok=True)
    try:
        stamp = os.path.getmtime(path)
    except OSError:
        return None
    key = hashlib.md5(("%s:%s" % (path, stamp)).encode()).hexdigest()
    out = os.path.join(CACHE, key + ".png")
    if os.path.exists(out):
        return out
    _run(["ffmpeg", "-y", "-v", "error", "-i", path, "-frames:v", "1",
          "-vf", "scale=96:96:force_original_aspect_ratio=decrease,"
                 "pad=96:96:(ow-iw)/2:(oh-ih)/2:color=0x1e1e2e", out])
    return out if os.path.exists(out) else None


def choose(rows):
    labels = {}
    lines = []
    for label, thumb, ident, mime in rows:
        key = label
        while key in labels:
            key += " "
        labels[key] = (ident, mime)
        lines.append("%s\x00icon\x1f%s" % (key, thumb) if thumb else key)
    res = _run(["fuzzel", "--dmenu", "--lines", "12", "--width", "60",
                "--prompt", "буфер > "],
               data=("\n".join(lines) + "\n").encode())
    if not res:
        return
    picked = res.stdout.decode("utf-8", "replace").split("\x00")[0].strip()
    if picked not in labels:
        return
    ident, mime = labels[picked]
    data = _run(["cliphist", "decode", ident])
    if not data:
        return
    args = ["wl-copy"]
    if mime:
        args += ["--type", mime]
    _run(args, data=data.stdout)


def main():
    if "--list" in sys.argv:
        for label, thumb, ident, mime in build():
            print(ident, mime or "text", "|", label, "|", thumb or "")
        return
    rows = build()
    if not rows:
        _run(["fuzzel", "--dmenu", "--prompt", "буфер > "], data="История пуста\n".encode())
        return
    choose(rows)


if __name__ == "__main__":
    main()
