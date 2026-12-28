#!/bin/bash
# Exports the game to build/web and reports the download size, then makes build/deploy: the same build for static hosts
# that limit a file to 25 MiB (Cloudflare Pages).
set -e; cd "$(dirname "$0")/.."; rm -rf build/web build/deploy; mkdir -p build/web/reels
timeout 200 godot --headless --path game --import >/dev/null 2>&1 || true
timeout 300 godot --headless --path game --export-release Web 2>&1 | grep -iE '^(error|warning)' || true
[ -f build/web/index.pck ] || { echo "error: export failed (are the web export templates installed?)"; exit 1; }
cp game/vfx/*-fin.reel build/web/reels/      # fetched while the game runs (game/view/reel_store.gd)
cp game/vfx/ETERU-LICENSE.txt game/vfx/ETERU-NOTICE.txt game/art/MPlusRounded-OFL.txt build/web/
T=0; for f in build/web/index.{html,js,wasm,pck} build/web/index.audio*.js; do T=$((T+$(gzip -c "$f" | wc -c))); done
echo "first load: $((T/1024)) KB gzipped; then $(du -ck build/web/reels/* | tail -1 | cut -f1) KB in the background"
cp -r build/web build/deploy; gzip -9nc build/web/index.wasm > build/deploy/index.wasm.bin; rm build/deploy/index.wasm
sed -i 's/const WASM_PACKED=false;/const WASM_PACKED=true;/' build/deploy/index.html
grep -q 'WASM_PACKED=true;' build/deploy/index.html || { echo "error: shell.html lost WASM_PACKED"; exit 1; }
BIG=$(find build/deploy -type f -size +25600k); [ -z "$BIG" ] || { echo "error: files over 25 MiB: $BIG"; exit 1; }
echo "build/web: any static host, or python3 tools/serve/serve.py; build/deploy: hosts with a 25 MiB file limit"
