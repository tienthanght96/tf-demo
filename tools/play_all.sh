#!/bin/bash
# Run several play_web.mjs sessions in parallel; each stdin line is: url|w|h|steps
cd "$(dirname "$0")"; p=9500; while IFS='|' read -r u w h s; do p=$((p+1)); timeout -k 3 "${T:-58}" node play_web.mjs "$u" "$w" "$h" $p "$s" & done; wait
