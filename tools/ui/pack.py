"""Finishes the star of things.py, enlarges the official class icons, adds the flat signs of glyphs.py and packs all: game/art/ui.webp (+ ui.json: name -> x, y, w, h) and
game/art/star.webp (the star turning). usage: pack.py <render dir> <icon dir> <battle dir>"""
import sys, json, os, numpy as np
from PIL import Image
sys.dont_write_bytecode = True
import glyphs
src, icons, game = sys.argv[1:4]; GAP = 8; TURN = 16; CLASSES = ('plant', 'aquatic', 'bird', 'beast', 'bug', 'reptile')

def develop(a, light=1.25):
    """Linear light to a picture: bright parts bend towards white instead of being cut."""
    rgb, al = a[..., :3], np.clip(a[..., 3:], 0, 1); c = np.clip(np.where(al > 1e-4, rgb / np.maximum(al, 1e-4), 0), 0, None) * light; c = np.where(c < .68, c, .68 + .32 * (1 - np.exp(-(c - .68) / .32)))
    s = np.where(c <= .0031308, 12.92 * c, 1.055 * np.clip(c, 1e-9, None) ** (1 / 2.4) - .055); return np.concatenate([np.clip(s, 0, 1), al], -1)
def shade(a, r=5, dark=.42, drop=4):      # a soft shadow around, so a thing stands off whatever lies under it
    al = a[..., 3]; s = np.roll(np.clip(glyphs.blurred(al, r) * 1.2, 0, 1), drop, 0) * dark * (1 - al); o = al + s
    return np.concatenate([(a[..., :3] * al[..., None] + np.array([.03, .035, .05]) * s[..., None]) / np.maximum(o, 1e-4)[..., None], o[..., None]], -1)
def enlarge(path, k=6, pad=2):
    """An official icon is 32 pixels wide and is shown twice as large. The same picture, bigger: its outline pulled firm again, its colours running on under the edge."""
    a = np.pad(np.asarray(Image.open(path).convert('RGBA')) / 255., ((pad, pad), (pad, pad), (0, 0))); solid = a[..., 3] > .75; s = solid.astype(float); col = np.where(solid[..., None], a[..., :3], 0); have = solid
    for r in (.6, 1.2, 2.5, 5):
        d = glyphs.blurred(s, r)[..., None]; f = np.stack([glyphs.blurred(a[..., i] * s, r) for i in range(3)], -1) / np.maximum(d, 1e-3); col = np.where(have[..., None], col, f); have = have | (d[..., 0] > .05)
    up = lambda x: np.asarray(Image.fromarray(x.astype('f4')).resize((x.shape[1] * k, x.shape[0] * k), Image.BICUBIC)).astype(float); e = np.clip((glyphs.blurred(up(a[..., 3]), k * .3) - .5) * 2.4 + .5, 0, 1)
    col = np.stack([(lambda x: x + (x - glyphs.blurred(x, k * .55)) * .7)(up(col[..., i])) for i in range(3)], -1); return np.clip(np.concatenate([col, (e * e * (3 - 2 * e))[..., None]], -1), 0, 1)
pic = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1'), 'RGBA')

flat = glyphs.items(); items = {n: pic(a) for n, a in flat.items()} | {n: pic(shade(enlarge(f'{icons}/{n}.png'))) for n in CLASSES}
W = 2048; x = y = GAP; row = 0; at = {}
for n in sorted(items, key=lambda n: (-items[n].height, -items[n].width)):
    im = items[n]
    if x + im.width + GAP > W: x, y, row = GAP, y + row + GAP, 0
    at[n] = [x, y, im.width, im.height]; x += im.width + GAP; row = max(row, im.height)
H = -(-(y + row + GAP) // 4) * 4; sheet = Image.new('RGBA', (W, H))
for n, (a, b, _, _) in at.items(): sheet.paste(items[n], (a, b))
sheet.save(game + '/art/ui.webp', quality=92, alpha_quality=96, method=6, exact=True); json.dump(at, open(game + '/art/ui.json', 'w'), separators=(',', ':'))
S = [pic(shade(develop(np.load(f'{src}/star-{k:02d}.npy')), 4, .36, 3)) for k in range(TURN)]; z = S[0].width; o = Image.new('RGBA', (z * 4, z * 4))
for i, im in enumerate(S): o.paste(im, (i % 4 * z, i // 4 * z))
o.save(game + '/art/star.webp', quality=92, alpha_quality=96, method=6, exact=True)
print(W, H, len(at), 'things', len(S), 'star frames', {f: os.path.getsize(f'{game}/art/{f}') // 1024 for f in ('ui.webp', 'star.webp')}, 'KB')
