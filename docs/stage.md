# Arena, effects and the finishing scene

## A turning island

`game/view/arena.gd` keeps every place by tile (lane, depth); `at()` is the only way from a tile to the screen. The ground is not a
grid of diagonal pictures but flat quads with terrarium tiles on them, so the camera turns smoothly between two angles and the paths
change direction by themselves. Trees, rocks and Axies are upright pictures that only move and re-sort.

- Angle 1 (`turn` = 0): the team is top left and fights down to the right. Angle 2 (`turn` = 1): mirrored.
- Effects that belong to the ground must be attached with `Stage.pin()`, or they drift while turning.
- Mid-turn, characters face the viewer before going to the other side ([how](rig.md)). An instant flip looks like thin card.
- The layout is in `game/data/arena.json`. After changing tiles or trees run `node tools/arena.mjs`.

## Night: one source of light for scene and effects

- `CanvasModulate` takes the island down to night (`Arena.NIGHT`), with one moon light in the middle.
- Every effect carries a `PointLight2D` that follows the brightness of each frame (`shine` in `game/vfx/index.json`) in the effect's
  average colour (`hue`), so ground, trees and Axies around it light up.
- Many lights in one spot burn the ground white; a skill that hits many foes shares the power through `Fx.dim_lamp()`.
- Health bars, damage numbers and name tags ignore the night light (`Stage.plain`).
- Clouds, rock faces, mist and moonbeams are shaders (`sky`, `field`, `air`, `prop` in `game/view/`) with noise from
  `game/art/grain.webp`, made by `tools/grain.py`.

## Three kinds of effect

| Kind | Used for | Source |
| --- | --- | --- |
| `Fx` | Attacks and ultimates | Eteru, baked by `tools/vfx.mjs` from `vfx.json` |
| `Reel` | The blow that fells the boss, one per class | Eteru, baked by `tools/reel.mjs` from `reels.json` |
| `Glow` | Charging, projectiles, sparks, shock rings, shields, heals, ice and poison pools | Shader `glow.gdshader`, sharp at any size |

- `vfx.mjs` keeps Eteru's own rendering and only recolours to the class. `own: true` keeps the original colours, for ultimates.
- 30 frames per second (ultimates 18); `fx.gdshader` blends neighbouring frames so they run smoothly at 60.
- An effect is named after its skill: `aquatic-horn`, `aquatic-ult`, `aquatic-fin`. A new skill is a new recipe, no code.
- A sheet has two parts: light on black in the upper two thirds, coverage at half size in the lower third. WebP packs this into 13 MB,
  against 78 MB with a transparent background.
- A blow lands when its effect is brightest: `Fx.peak()` says how early to start.

The baking camera is tilted like the island (39.5°), so rings and waves lie on the ground.

Traps met:

- **White burn-out.** A large bright effect added onto a flashing boss is a white blob. `Fx.airy()` makes it cover what is behind.
- **A glowing ball hides the skill.** The hit spark (`burst`) must be small or all 24 skills look alike.
- **Ghosts beside streaks.** Eteru's `air` layer copies each streak to both sides, so every recipe bakes with `air: 0`.
- **Sheets over 4096 px do not open on web graphics cards.** `vfx.mjs` shrinks the cells and records `zoom`.
- **A shader that runs on screen may fail headless.** Do not pass `TEXTURE` to a function; use `#define`.
- **Godot unpacks WebP on import** into something larger, so effect and card pictures use `importer="keep"` and are read by `Fx.webp()`.

## One skill

The core decides, the stage only tells it: `game/core/fight.gd` records events, `game/main.gd` reads them and calls `Stage`.

| File in `game/data/` | Says |
| --- | --- |
| `rules.json` | What a skill does: cooldown, reach, damage, status, when it lands |
| `looks.json` | When each animation touches its target, foe sizes |
| `skills.json` | What a skill looks like: animation, effect, arena flash (`pulse`), hit stop |

`Stage.cast()` plays in order: energy gathers at the part, a projectile or a stream runs, the effect blooms on the target, then sparks
and a shock ring at the moment of impact. Animations are sped up or slowed to touch when the core takes the health away. Only ultimates
darken the arena. `Fight._fit()` bends a skill to a melee or ranged Axie, `Roster.reach()` puts that rule into words for the team screen.

Mixer animations travel (up to 113 px), so `Stage._stand()` holds Axies near their spot, keeps foes in the middle of their lane, and
horn skills use `horn-gore` instead of `cast-fly`.

There is no screen shake. Strong blows brighten the arena for a beat (`Stage.pulse()`), foes light up in the class colour, and a light
runs around the casting Axie and its card. Rigs and effect pictures are unpacked ahead on worker threads (`game/view/ahead.gd`).

## Ice and poison

Drawn in `rig.gdshader`, rising from the feet. Ice turns the skin into faceted crystal with an ice pool and snow, and slows the
animation by as much as the core slows the foe. Poison turns the skin pale with glowing green veins, bubbles and a pool, and the health
bar turns purple. Both fade when the status ends.

## The finishing scene

`game/cine/finisher.gd`, about 8 seconds, skippable. All light is shader work in the three colours of the class.

| Second | Scene | Drawn with |
| --- | --- | --- |
| 0 | The battle freezes, the Axie's face crosses a band of light, the move is named | `aura` band, `rim` |
| 1.15 | A spark flashes and gathers | `aura` flash |
| 1.75 | Close-up with an energy storm and embers | `aura` storm and embers, `rim` |
| 2.75 | Everything is drawn into a point, then the blow crosses the screen like a comet | `aura` rush |
| 3.85 | The boss stands inside the class's great effect, takes four hits and shatters | `Reel` |
| 6.95 | The light returns, the camera finds the Axie doing its victory flip | |

- A `Reel` is 72 frames of 1200 px, one WebP each. `game/view/reel.gd` unpacks 12 frames ahead on a thread and keeps only two on the
  graphics card. Each frame is split into behind and in front of the boss, so the boss stands **inside** the effect.
- In the web build the reels are fetched after the game has started (`game/view/reel_store.gd`). If one has not arrived when the boss
  falls, the scene is skipped.
- `rim.gdshader` draws the face through a `SubViewport`, so the back light follows the whole silhouette rather than each part.

## Interface

Few and soft: translucent shadow fading toward the arena instead of boxed panels, thin grey rules with a dot at each end, dark round
sockets that turn into ivory discs when chosen or full of rage, flat one-colour signs, the official Axie class icons, and stars as the
only 3D objects. The font is M PLUS Rounded 1c, cut down to Latin and Vietnamese. Every picture goes through `Look`; buttons are
`InkButton`. `bash tools/ui.sh` redraws everything into `game/art/ui.webp`, `ui.json` and `star.webp`.

Traps met: `pow()` of a tiny negative number gives NaN and black bodies (wrap in `max(x, 0.0)`); labels on the arena get darkened by the
night (use `Stage.plain`).
