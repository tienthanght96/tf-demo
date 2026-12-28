# Architecture

```
game/data/*.json ──> game/core/ ──events──> game/view/ + game/cine/ + game/ui/ <── baked assets
                                                                                    ▲
                                                             tools/ (bakers) ───────┘
```

| Layer | Folder | Responsibility | May use |
| --- | --- | --- | --- |
| Data | `game/data/` | Axies, balance numbers, skills, player-facing text | (nothing) |
| Core | `game/core/` | Fixed-step battle that only records events | Data |
| View | `game/view/`, `game/cine/` | Rigs, arena, effects, sound, finishing scene | Core, assets |
| UI | `game/ui/` | Cards, team pick, results | Core, view |
| Baked assets | `game/rigs/`, `game/vfx/`, `game/art/`, `game/sound/` | Made by `tools/`, never edited by hand | (nothing) |

## Invariants

- `game/main.gd` joins the layers: it reads the events of the core and calls the stage and the UI. The core knows nothing of the screen.
- The core runs on a seed and a fixed step, so the same input gives the same battle. `tools/balance.mjs` runs that same core headless.
- No Spine at run time: `tools/rig.mjs` computes where every part goes, `game/view/rig.gd` interpolates and draws it.
- Player-facing words are in `game/data/text.<code>.json`, read through `game/ui/words.gd`.
- GDScript only, Compatibility renderer, single-threaded web export.
- In the web build the finishing effects are not in the pack: `game/view/reel_store.gd` fetches them while the game runs.
