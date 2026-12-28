#!/bin/bash
# All checks of game/, side by side. A name runs only that one: bash tools/test.sh rig
cd "$(dirname "$0")/.."; T=$(mktemp -d); F=0; W="${*:-rig fight stage pick battle scenes pixels vfx data docs}"
[ -d game/.godot ] || timeout 120 godot --headless --path game --import >/dev/null 2>&1
G() { timeout 100 godot --headless --path game -s "res://tests/test_$1.gd" -- "${@:2}"; }
for t in $W; do (case $t in
  pixels) node tools/check_rig.mjs;; vfx) node tools/check_vfx.mjs;; data) node tools/check_data.mjs;; docs) python3 scripts/check-docs.py;; pick|battle|scenes) G game $t;; *) G $t;;
esac >"$T/$t" 2>&1; echo $? >"$T/$t.rc"; echo "($t: ${SECONDS}s)" >>"$T/time") & done; wait
for t in $W; do grep -v '^Godot\|^$' "$T/$t"; [ "$(cat "$T/$t.rc")" = 0 ] && ! grep -q 'SCRIPT ERROR\|Parse Error' "$T/$t" || { echo "FAILED: $t"; F=1; }; done
tr '\n' ' ' <"$T/time"; echo; rm -rf "$T"; exit $F
