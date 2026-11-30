#!/usr/bin/env python3
"""Theme-first, high-resolution app icon resolver for the Arch menu.

Walks the active GTK/Omarchy icon theme and its Inherits= chain before falling
back to hicolor and /usr/share/pixmaps, prioritizing high-res scalable/256/512
icons and avoiding tiny 16x16 icons or unrelated installed themes.
"""
import json
import os
import re
import sys

HOME = os.path.expanduser("~")
THEME_FILE = os.path.join(HOME, ".local/state/omarchy/current/theme/icons.theme")

ICON_ROOTS = [
    os.path.join(HOME, ".icons"),
    os.path.join(HOME, ".local/share/icons"),
    "/var/lib/flatpak/exports/share/icons",
    "/usr/local/share/icons",
    "/usr/share/icons",
]

# High-resolution sizes first; tiny 16-32px icons are excluded unless nothing larger exists.
HIGH_SIZES = [
    "scalable", "512x512", "256x256", "256x256@2x",
    "128x128", "128x128@2x", "96x96", "64x64", "64x64@2x", "48x48", "48x48@2x",
]
FALLBACK_SIZES = ["32x32", "24x24", "22x22", "16x16"]
CONTEXTS = ("apps", "devices", "categories")


def active_theme():
    try:
        name = open(THEME_FILE, encoding="utf-8").read().strip()
        if name:
            return name
    except OSError:
        pass
    return "Yaru-blue-dark"


def theme_inherits(theme):
    for root in ICON_ROOTS:
        idx = os.path.join(root, theme, "index.theme")
        if os.path.isfile(idx):
            try:
                for line in open(idx, encoding="utf-8", errors="ignore"):
                    m = re.match(r"^\s*Inherits\s*=\s*(.+)$", line)
                    if m:
                        return [t.strip() for t in m.group(1).split(",") if t.strip()]
            except OSError:
                pass
    return []


def theme_chain(start):
    ordered = []
    seen = set()
    queue = [start]
    while queue:
        t = queue.pop(0)
        if not t or t in seen or t in ("HighContrast", "AdwaitaLegacy"):
            continue
        seen.add(t)
        ordered.append(t)
        for parent in theme_inherits(t):
            if parent not in seen and parent != "hicolor":
                queue.append(parent)
    if "hicolor" not in seen:
        ordered.append("hicolor")
    return ordered


def scan_dir(dirpath, index):
    if not os.path.isdir(dirpath):
        return
    try:
        entries = sorted(os.listdir(dirpath))
    except OSError:
        return
    # Prefer SVG over PNG within the exact same size directory.
    svgs = []
    pngs = []
    for fname in entries:
        if fname.endswith(".svg"):
            svgs.append(fname)
        elif fname.endswith(".png"):
            pngs.append(fname)
    for fname in svgs + pngs:
        stem = fname[:-4]
        if stem and stem not in index and not stem.endswith("-symbolic"):
            full = os.path.join(dirpath, fname)
            if os.path.isfile(full):
                index[stem] = full


def main():
    start = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else active_theme()
    themes = theme_chain(start)
    index = {}

    # Pass 1: high-resolution icons across the theme inheritance chain
    for theme in themes:
        for size in HIGH_SIZES:
            for root in ICON_ROOTS:
                for ctx in CONTEXTS:
                    scan_dir(os.path.join(root, theme, size, ctx), index)

    # Pass 2: /usr/share/pixmaps (e.g., vscode.png)
    scan_dir("/usr/share/pixmaps", index)

    # Pass 3: lower-res fallback only if no high-res icon exists at all
    for theme in themes:
        for size in FALLBACK_SIZES:
            for root in ICON_ROOTS:
                for ctx in CONTEXTS:
                    scan_dir(os.path.join(root, theme, size, ctx), index)

    sys.stdout.write(json.dumps(index))


if __name__ == "__main__":
    main()
