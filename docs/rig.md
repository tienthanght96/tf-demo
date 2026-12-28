# Spine 2D Axies in Godot

Axies are assembled from genes with `@axieinfinity/mixer` 1.4.9 and keep their original part pictures. They are not frame animations.

## Why not run Spine directly

The mixer exports the Spine 3.8 format, and the official Spine runtime for Godot needs data of its own version (4.2 and up). So
`tools/rig.mjs` uses the 3.8 runtime in Node to work out the place of every corner of every part ahead of time, and Godot only plays it.

## The `.rig` file

One file per character: a JSON head, a motion table and a picture.

- **Table** (lossless WebP): one row per moment, one cell per corner (2 bytes per axis) or per part colour. The pixels are numbers, so
  every byte must survive; `tools/table.py` writes it.
- **Picture** (WebP): the original parts, transparent borders cut away, packed into one sheet.
- **Head:** animations, the moment of each row, draw orders and where effects attach (`horn`, `mouth`, `back`, `tail`, `eyes`, `body`).

The graphics card reads the table and interpolates in `game/view/rig.gdshader`, one draw call per character. Four characters cost
0.13 ms of CPU per frame.

## Turning like a solid

The mixer only has a three-quarter view. While the camera turns, `RigData._round()` decides for each part how deep it sits on the body
and where it goes when the character looks straight out. `rig.gdshader` moves the parts by a true rotation using `turn` (0 the original,
1 facing front): face and horns to the middle, tail and back behind, ears to the sides, body colour sliding while the outline stays.
The second half of the turn is the mirror of the first, so the halves meet. Standing still, `turn` only sways around 0.05. See it with
`game/tests/show_turn.gd`. Four-legged foes with a separate head move the head as one block.

## Traps met

- **Keys sit on a 60 per second grid**, not 24 or 30. Sampling at 30 goes wrong on fast blows.
- **Keys are rounded to 4 digits.** Sampling at exactly 0.916666 s still shows the pose before the key at 0.9167, so sample 0.2 ms late.
- **Not everything can be interpolated.** Axies turn around by flipping at once, and some spin half a turn in one frame. Sharp bends get
  extra samples; jumps hold the old frame.
- **The mixer returns empty animations silently.** Curly, Spiky and some Mystic bodies have no `defense/hit-by-*`; only
  `defense/hit-with-shield` exists for every body. The baker fails on an empty animation.
- **Picture paths come from the attachment**, not from `combo`, which lacks `mouth-bite` and the stretched legs.
- **The CDN drops connections under load**, so at most 16 files are fetched at a time.
- The axes of `@pixi-spine/runtime-3.8` match Godot: y down, origin at the feet, the picture looks left.

## How it is checked

`tools/check_rig.mjs` compares with the original Spine 3.8 runtime in two ways: every corner by number at more than 24,500 moments,
including every gap between two keys, and the pictures Godot draws in 740 poses. It also draws 120 poses wrong on purpose and must catch
them all. The farthest corner is 19.5 source pixels, for about 2 ms of the fastest spin, under 4 pixels on screen.

On a busy machine Godot sometimes finishes drawing and then hangs on exit. A script run through `tools/gl.sh` that prints `GL DONE` last
gets closed for it.

## Adding a character

Add the Axie number to `TEAM` (genes come from `.local/axie-json`, not in the repository) or a name to `CHIMERAS` in `tools/rig.mjs`,
run it, then `bash tools/test.sh`.
