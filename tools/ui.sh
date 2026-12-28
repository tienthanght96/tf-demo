#!/bin/bash
# Make everything the interface is drawn with: the class icons come from Axie's own site, Blender renders the star, pack.py draws the flat signs and packs all.
# usage: ui.sh [none]   "none": the star is not rendered again. SPP: quality
cd "$(dirname "$0")/ui" || exit 1; O=~/.cache/axie-build/ui; I=~/.cache/axie-build/class-icon; mkdir -p "$O" "$I"; G=$(realpath ../../game)
for c in plant aquatic bird beast bug reptile; do [ -s "$I/$c.png" ] || curl -sfo "$I/$c.png" "https://cdn.axieinfinity.com/marketplace-website/asset-icon/class/$c.png" || { echo "no icon for $c"; exit 1; } & done
draw() { blender -b --factory-startup -P things.py -- "$O" 224 "${SPP:-160}" 9 "$1" 2>&1 | grep -E 'line [0-9]+, in|^[A-Za-z]*Error:'; }
[ "$1" = none ] || { draw star:0-8-16 & draw star:8-16-16 & }
wait; python3 -B pack.py "$O" "$I" "$G"
