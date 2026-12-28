#!/bin/bash
# Make all sound of Axie Battle: sfx.py builds every effect and writes it to game/sound/. There is no music.
# usage: sound.sh [name...]   without names everything. First run: fetches a few recorded drums and bells (public domain).
cd "$(dirname "$0")/sound" || exit 1; C=~/.cache/axie-build; P=$C/sound-venv/bin/python; O=$(realpath ../../game)/sound; mkdir -p "$O"; export OMP_NUM_THREADS=2
[ -x "$P" ] || { python3 -m venv "$C/sound-venv" && "$P" -m pip -q install numpy scipy; } || exit 1
[ -d "$C/samples/vsco" ] || python3 fetch.py || exit 1
"$P" -B sfx.py "$O" "$O/index.json" "$@"; R=$?; du -sh --apparent-size "$O" | cut -f1; exit $R
