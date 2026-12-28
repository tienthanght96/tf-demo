# Development

## Needs

- Godot 4.7 (`godot` on the PATH), with web export templates for the web build.
- Python 3 with Pillow.
- Node 20 or newer, and `npm --prefix tools install` for the checks and bakers that use the Axie mixer.

## Commands

| Task | Command |
| --- | --- |
| Play | `godot --path game` |
| All checks, side by side (a name runs one: `rig`, `fight`, `data`...) | `bash tools/test.sh [name...]` |
| Balance, many battles of the real core | `node tools/balance.mjs [battles]` |
| Web export to `build/web` and `build/deploy` | `bash tools/build_web.sh` |
| Serve the web build | `python3 tools/serve/serve.py [port] [--tls]` |
| Godot with the GPU and no window | `bash tools/gl.sh <seconds> <godot arguments>` |

## Web build

`build/web` works on any static host. `build/deploy` is the same with the engine gzipped, for hosts that refuse files over 25 MiB
(Cloudflare Pages: `npx wrangler pages deploy build/deploy`).

What keeps the download small:

- The six finishing effects (17 MB) are outside the pack and fetched while the game runs.
- Effect and card pictures ship as the WebP files they are (`importer="keep"`).
- Rig motion tables are lossless WebP.
- The server should gzip or brotli `.wasm`, `.js` and `.pck`.

## Checks

Some need things that are not in the repository:

| Check | Needs |
| --- | --- |
| `rig`, `fight`, `stage`, `pick`, `battle`, `scenes`, `vfx` | Godot, Node |
| `data` | Node; with the private `.local/axie-json` it also compares owner names and checks many more Axies |
| `pixels` | A GPU, a Wayland or X session, and pictures from the public Axie CDN |

## Baking assets

The baked assets are committed, so playing and building need none of this. The bakers read sources cached in `~/.cache/axie-build/`.

| Asset | Command | Source |
| --- | --- | --- |
| Axies and Chimera | `node tools/rig.mjs [name...]` | Axie mixer and CDN |
| Effects | `node tools/vfx.mjs [name...]` | A clone of Eteru-ThreeJS-VFX (see `tools/eteru.mjs`) |
| Finishing effects | `node tools/reel.mjs [name...]` | The same |
| Island | `node tools/arena.mjs` | Terrarium sheets |
| Cards | `node tools/cards.mjs` | Axie CDN |
| Icons and stars | `bash tools/ui.sh [none]` | Blender for the stars |
| Sounds | `bash tools/sound.sh [name...]` | A Python venv and CC0 samples (`tools/sound/fetch.py`) |
| Effect picker page | `node tools/choices.mjs [class]` | Eteru |
| Retro intro film | `bash tools/promo.sh` | |
