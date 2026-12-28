#!/bin/bash
# Run a Godot script or scene of game/ with the real GPU but no window on the desk: bash tools/gl.sh <seconds> <godot arguments...>
# PROJECT: another Godot project to run instead.
# Stops at the first script error instead of hanging until the time limit. A script that prints "GL DONE" as its last act has a second to
# leave by itself: on a busy machine Godot sometimes never comes back from its own clean-up, with all the work done.
cd "${PROJECT:-$(dirname "$0")/../game}" || exit 1; T=$1; shift; L=$(mktemp); D=0
stop() { pkill -9 -P "$(pgrep -P $P | head -1)" 2>/dev/null; sleep .1; kill $P 2>/dev/null; }
timeout -k 2 "$T" mutter --headless --wayland --no-x11 --wayland-display="axie-$$" --virtual-monitor "${SIZE:-1600x900}" -- godot --display-driver wayland --path . "$@" >"$L" 2>&1 & P=$!
while kill -0 $P 2>/dev/null; do grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$L" && { sleep .3; stop; break; }
  [ $D = 0 ] && grep -q '^GL DONE' "$L" && D=$SECONDS; [ $D != 0 ] && [ $((SECONDS - D)) -ge 2 ] && { stop; break; }; sleep .1; done
wait $P; R=$?; [ $D != 0 ] && R=0
grep -vE '^$|^GL DONE|libmutter|^Godot Engine|^OpenGL API|XDG decoration|xdg-toplevel-icon|wayland_thread|high priority EGL' "$L" | awk '!seen[$0]++' | head -40
grep -qE 'SCRIPT ERROR|Parse Error|^ERROR' "$L" && R=1; rm -f "$L"; exit $R
