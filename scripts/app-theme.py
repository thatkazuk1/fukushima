#!/usr/bin/env python3
"""Render the GTK, Qt, kitty, wofi and Warp themes from the shell palette.

Usage:
    app-theme.py '<palette json>'   apply these accents and reload the apps
    app-theme.py                    render the last palette (or the dark one)

services/AppTheme.qml calls the first form each time a Theme accent changes, so
every palette mode (light, dark, dynamic, manual) reaches the other apps. The
apps keep neutral dark or light surfaces; only their accents follow the shell. The
build.sh scripts call the second form, then link ~/.config to the output.

Output goes to $XDG_CACHE_HOME/fukushima/themes. A file is written only when its
content changes, and only then is the matching app told to reload.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "fukushima"
OUT = CACHE / "themes"
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
WARP_THEME = DATA / "warp-terminal/themes/fukushima.yaml"

# Surfaces and text stay neutral in every app: the static dark and light tokens
# of config/Theme.qml. Only the accents follow the shell palette.
DARK = {
    "base": "#0c0c0c", "raised": "#171717", "tile": "#141414", "border": "#2b2b2b",
    "fg": "#ececec", "bright": "#ffffff", "subtle": "#a8a8a8", "dim": "#8c8c8c",
    "faint": "#6a6a6a",
}
LIGHT = {
    "base": "#ece6df", "raised": "#f6f2ec", "tile": "#e9e3dc", "border": "#d9d1c8",
    "fg": "#2a241f", "bright": "#1d1814", "subtle": "#5f574f", "dim": "#6b635c",
    "faint": "#8a8078",
}
# The washi accents, used before the shell has run.
ACCENTS = {
    "accent": "#c0442b", "accent_lit": "#e0563b", "accent_deep": "#a3371f",
    "warning": "#ff9a64",
}

OUTPUTS = {
    "gtk-3.0.css": ["gtk/palette.css.in", "gtk/shape.css.in"],
    "gtk-4.0.css": ["gtk/palette.css.in", "gtk/shape.css.in"],
    "qt-colors.conf": ["qt/colors.conf.in"],
    "kitty.conf": ["kitty/fukushima.conf.in"],
    "wofi.css": ["wofi/style.css.in"],
    "warp.yaml": ["warp/fukushima.yaml.in"],
}

# ANSI hues keep their meaning in every palette: (normal, bright).
ANSI_ON_DARK = {
    "red": ("#c0442b", "#e0563b"), "green": ("#8fbf7f", "#a8d097"),
    "yellow": ("#d9a441", "#e8bd68"), "magenta": ("#b47fb0", "#c99cc5"),
    "cyan": ("#6fb3b0", "#8fcac7"),
}
ANSI_ON_LIGHT = {
    "red": ("#a3321c", "#c0442b"), "green": ("#3f6f2f", "#4f853c"),
    "yellow": ("#8a6210", "#a37618"), "magenta": ("#7f4a7b", "#975a92"),
    "cyan": ("#2c6f6c", "#378682"),
}

HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


def rgb(colour: str) -> tuple[int, int, int]:
    return int(colour[1:3], 16), int(colour[3:5], 16), int(colour[5:7], 16)


def mix(a: str, b: str, amount: float) -> str:
    """Move `a` toward `b` by `amount` (0 to 1)."""
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(rgb(a), rgb(b)))


def luminance(colour: str) -> float:
    def channel(v: int) -> float:
        c = v / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(v) for v in rgb(colour))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((luminance(a), luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def readable(colour: str, background: str, toward: str, ratio: float = 3.5) -> str:
    """Move `colour` toward `toward` until it reads on `background`."""
    result = colour
    for step in range(1, 11):
        if contrast(result, background) >= ratio:
            break
        result = mix(colour, toward, step / 10)
    return result


def tokens(palette: dict) -> dict:
    light = palette.get("light") is True
    t = dict(LIGHT if light else DARK)
    t.update(ACCENTS)
    t.update({k: v for k, v in palette.items() if k in ACCENTS and HEX.match(str(v))})
    # The bright accent is also text (links, the cursor), so it must read.
    t["accent_lit"] = readable(t["accent_lit"], t["base"], t["fg"])
    t["window"] = mix(t["base"], t["tile"], 0.5)
    t["hover"] = mix(t["tile"], t["fg"], 0.06)
    t["accent_dim"] = mix(t["accent"], t["base"], 0.35)
    t["details"] = "lighter" if light else "darker"
    # Text on the accent: white or near-black, whichever reads better.
    t["accent_fg"] = max(("#ffffff", "#0c0c0c"), key=lambda c: contrast(c, t["accent"]))
    for name, (normal, bright) in (ANSI_ON_LIGHT if light else ANSI_ON_DARK).items():
        t[name] = readable(normal, t["base"], t["fg"])
        t[name + "_lit"] = readable(bright, t["base"], t["fg"], 4.5)
    return t


def render(templates: list[str], values: dict) -> str:
    text = "".join((REPO / name).read_text() for name in templates)
    # An unknown token raises KeyError, so a bad template never writes a file.
    return re.sub(r"\{\{(\w+)\}\}", lambda m: values[m.group(1)], text)


def write_if_changed(path: Path, text: str) -> bool:
    if path.exists() and path.read_text() == text:
        return False
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text)
    os.replace(tmp, path)
    return True


def linked(config_file: Path, output: str) -> bool:
    """True when a build script linked this config file to our output."""
    return config_file.is_symlink() and config_file.resolve() == (OUT / output).resolve()


def run(*command: str) -> str:
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def update_warp(text: str) -> None:
    """Replace the installed Warp theme. warp/build.sh installs it first.

    Warp watches its themes folder, so this writes a real file there. A file
    without our first-line mark belongs to the user and stays as it is.
    """
    if WARP_THEME.is_file() and not WARP_THEME.is_symlink() \
            and "Written by Fukushima" in WARP_THEME.read_text():
        write_if_changed(WARP_THEME, text)


def reload_apps(changed: set[str]) -> None:
    if "kitty.conf" in changed and linked(CONFIG / "kitty/fukushima.conf", "kitty.conf"):
        run("pkill", "-USR1", "-x", "kitty")

    # qt5ct and qt6ct reload running apps when their config file is written.
    if "qt-colors.conf" in changed:
        for tool in ("qt5ct", "qt6ct"):
            conf = CONFIG / tool / f"{tool}.conf"
            if linked(CONFIG / tool / "colors/fukushima.conf", "qt-colors.conf") and conf.exists():
                conf.write_text(conf.read_text())

    # GTK reads gtk.css at start. Restart the file dialog service so the next
    # dialog has the new colours, but never while a dialog is open.
    if "gtk-3.0.css" in changed and linked(CONFIG / "gtk-3.0/gtk.css", "gtk-3.0.css"):
        if "xdg-desktop-portal-gtk" not in run("hyprctl", "clients", "-j"):
            run("systemctl", "--user", "try-restart", "xdg-desktop-portal-gtk.service")

    # wofi reads its stylesheet at each start, so it needs nothing.


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    saved = OUT / "palette.json"
    palette: dict = {}
    try:
        if len(sys.argv) > 1:
            palette = json.loads(sys.argv[1])
        elif saved.exists():
            palette = json.loads(saved.read_text())
    except (OSError, ValueError) as error:
        print(f"app-theme: bad palette: {error}", file=sys.stderr)
        return 1

    values = tokens(palette)
    # Render everything before the first write, so a bad template changes nothing.
    rendered = {name: render(parts, values) for name, parts in OUTPUTS.items()}
    changed = {name for name, text in rendered.items() if write_if_changed(OUT / name, text)}
    write_if_changed(saved, json.dumps(palette, indent=2) + "\n")
    update_warp(rendered["warp.yaml"])
    reload_apps(changed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
