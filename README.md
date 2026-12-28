# Axie Battle

An auto-battle in the browser, made with Godot 4.7. Pick five of twelve Axies, place one on each lane and watch them fight
four waves of Chimera and a final boss on a turnable island at night.

- Real Axie Spine 2D art, assembled from genes and played back without the Spine runtime.
- Six classes with a three-way counter system, 24 part skills and six ultimates.
- Effects as real light: every skill lights the ground, trees and Axies around it.
- A skippable finishing scene for the class that lands the last blow.

## Play

```bash
godot --path game
```

| Input | Does |
| --- | --- |
| Click or drag | Pick Axies and place them on lanes |
| Enter | Start the battle |
| R | Turn the view |
| S | Switch speed |
| Esc | Skip the finishing scene |

Desktop browser, landscape. English, with Vietnamese switchable on the team screen.

## Web build

Needs Godot 4.7 and its web export templates.

```bash
bash tools/build_web.sh
python3 tools/serve/serve.py        # http://localhost:8060
```

See [development](docs/development.md) for hosting, tests and asset baking.

## Repository

| Path | Content |
| --- | --- |
| `game/` | The Godot project, with all baked assets |
| `tools/` | Tests, balance runs, web build and the asset bakers |
| `docs/` | How the game plays and how it is built |

Start with [ARCHITECTURE.md](ARCHITECTURE.md).

## Credits and rights

- Axie, its art and its names belong to [Sky Mavis](https://skymavis.com/). This is a fan-made proof of concept and is not an
  official Sky Mavis product. The Axie assets here are not offered for reuse.
- Effects are baked from [Eteru-ThreeJS-VFX](https://github.com/SunneV/Eteru-ThreeJS-VFX) by SunneV, Apache-2.0
  ([license](game/vfx/ETERU-LICENSE.txt), [notice](game/vfx/ETERU-NOTICE.txt)).
- Sounds are built in code, some on CC0 samples from [VCSL](https://github.com/sgossner/VCSL) and
  [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE).
- Font: M PLUS Rounded 1c, [SIL Open Font License](game/art/MPlusRounded-OFL.txt).
