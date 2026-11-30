#!/usr/bin/env bash
# Render the GTK stylesheets and link them into ~/.config. The running shell
# renders them again each time its palette changes.
set -euo pipefail
cd "$(dirname "$0")"
python3 ../scripts/app-theme.py
out="${XDG_CACHE_HOME:-$HOME/.cache}/fukushima/themes"
for v in 3.0 4.0; do
  mkdir -p "$HOME/.config/gtk-$v"
  ln -sfn "$out/gtk-$v.css" "$HOME/.config/gtk-$v/gtk.css"
done
echo "linked gtk-3.0 and gtk-4.0"
