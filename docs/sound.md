# Sound and transitions

Only **the shots of ranged Axies** are heard (the attack skills of Aquatic, Bird and Bug). No music, no ambience: a deliberate choice,
because too many sounds at once tired the ear.

The `heard` list in `game/data/sounds.json` decides what plays. The other sounds still exist and are still asked for, so adding a name
to the list brings one back with no code change.

## The sounds

`tools/sound/sfx.py` builds each sound in code, one material per class: water (Aquatic), wood and leaves (Plant), wind and thunder
(Bird), claws and growls (Beast), wings and silk (Bug), stone and venom (Reptile). A few bells, gongs, drums and harp notes use CC0
samples from VCSL and VSCO 2 CE. Lengths and impact moments come from `game/data/rules.json`: after changing numbers there, run
`bash tools/sound.sh` or the sounds drift from the blows.

## Playing

- `game/view/sound.gd` is the only player: `Sound.play(name, place)`. An unknown name is silent, so `check_data.mjs` matches names and
  files both ways.
- `game/sound/index.json` records how many takes each sound has and when it hits; it is started early by that much.
- Volume, pitch spread and the minimum gap are in `game/data/sounds.json`.
- **The web build has no bus effects**, so reverb is baked into each file.

## Transitions

`game/ui/curtain.gd` draws a night mist across the screen: 0.7 s to close, the class icons of the five Axies light up, 1.05 s to open.
Behind it the old screen is swapped and pictures load, for at most 5 seconds. A new wave sends a ring of light across the island; before
the final boss the arena darkens and the camera leans toward it. Keys and buttons go through `go()` in `game/main.gd`; `start()` and
`choose()` switch at once and are for tests.
