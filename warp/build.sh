#!/usr/bin/env bash
# Install the Fukushima theme into Warp. The running shell rewrites the file each
# time its palette changes. Select "Fukushima" once in Warp's theme picker.
set -euo pipefail
cd "$(dirname "$0")"
dir="${XDG_DATA_HOME:-$HOME/.local/share}/warp-terminal/themes"
file="$dir/fukushima.yaml"
mkdir -p "$dir"
if [ -e "$file" ] && ! grep -q "Written by Fukushima" "$file"; then
  echo "$file exists and is not ours. Move it, then run this script again." >&2
  exit 1
fi
python3 ../scripts/app-theme.py
# A real file, not a link: Warp watches this folder for changes.
cp "${XDG_CACHE_HOME:-$HOME/.cache}/fukushima/themes/warp.yaml" "$file"
echo "Warp theme installed. Select Fukushima in Warp: Settings > Appearance > Themes."
