#!/usr/bin/env bash
# Link the rendered stylesheet into wofi and make wofi launch kitty. The running
# shell renders the stylesheet again each time its palette changes.
set -euo pipefail
cd "$(dirname "$0")"
python3 ../scripts/app-theme.py
out="${XDG_CACHE_HOME:-$HOME/.cache}/fukushima/themes"
ln -sfn "$out/wofi.css" "$HOME/.config/wofi/style.css"
sed -i 's/^term=.*/term=kitty/' "$HOME/.config/wofi/config"
echo "wofi linked"
