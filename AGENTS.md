# AGENTS.md: Axie Battle

> A map of the repository, not a manual. Keep it under about 100 lines. Details live in `docs/`.

A browser auto-battle made with Godot 4.7: five Axies against waves of Chimera. See [README.md](README.md).

## Read

| To learn | Read |
| --- | --- |
| Layers and dependency rules | [ARCHITECTURE.md](ARCHITECTURE.md) |
| What the player does and sees | [docs/gameplay.md](docs/gameplay.md) |
| How Axies are baked and played | [docs/rig.md](docs/rig.md) |
| Arena, effects, finishing scene, UI | [docs/stage.md](docs/stage.md) |
| Sound and transitions | [docs/sound.md](docs/sound.md) |
| Commands, tests, web build, baking | [docs/development.md](docs/development.md) |

## Rules

1. Every balance number lives in `game/data/`, none in code. After changing one, run `node tools/balance.mjs`.
2. `game/core/` never touches nodes, sound, real time or `randf()`. The view only reads the events of the core.
3. Folders of baked assets (`game/rigs`, `game/vfx`, `game/art`, `game/sound`) come from `tools/`: do not edit them by hand.
4. No wallet addresses, owner-given Axie names or Origins kit effects in `game/`. `tools/check_data.mjs` enforces this.
5. Run `bash tools/test.sh` before committing.
