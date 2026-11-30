#!/usr/bin/env bash
# Link the rendered palette into kitty and include it after the matugen colours.
# The running shell renders the palette again each time it changes.
set -euo pipefail
cd "$(dirname "$0")"
python3 ../scripts/app-theme.py
out="${XDG_CACHE_HOME:-$HOME/.cache}/fukushima/themes"
ln -sfn "$out/kitty.conf" "$HOME/.config/kitty/fukushima.conf"
conf="$HOME/.config/kitty/kitty.conf"
line="include ~/.config/kitty/fukushima.conf"
grep -qxF "$line" "$conf" || printf '\n%s\n' "$line" >> "$conf"
echo "kitty linked"
