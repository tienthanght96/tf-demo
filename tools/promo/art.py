"""Pixel art of the promo film, on a screen of 480 x 270 dots: the title, the names of the stages, and the six Axies who talk.
usage: art.py <film.json> <clips dir> <fonts dir> <out dir>"""
import sys, json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
FILM, CLIPS, FONTS, OUT = sys.argv[1:]; os.makedirs(OUT, exist_ok=True); film = json.load(open(FILM))
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)])
GOLD = ['fffbe6', 'fff0b0', 'ffe07a', 'ffcb48', 'ffb02e', 'ffffff', 'f58a26', 'e0661f', 'b8451f', '8f2f24']
IVORY = ['ffffff', 'fffaf0', 'fff0dc', 'fbe0c8', 'f2c9b8', 'ffffff', 'dcaab8', 'b98ac0', '9270b8', '7058a8']

def letters(text, font, size, gap=1):
    """Where the ink is; every edge a whole dot."""
    f = ImageFont.truetype(f'{FONTS}/{font}.ttf', size); w = int(sum(f.getlength(c) + gap for c in text)) + 8; im = Image.new('1', (w, size * 2)); d = ImageDraw.Draw(im); d.fontmode = '1'; x = 2
    for c in text: d.text((x, size // 3), c, 1, font=f); x += int(round(f.getlength(c))) + gap
    a = np.array(im); ys, xs = np.nonzero(a); return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
def spread(a, n):
    for _ in range(n): b = a.copy(); b[1:] |= a[:-1]; b[:-1] |= a[1:]; b[:, 1:] |= a[:, :-1]; b[:, :-1] |= a[:, 1:]; a = b
    return a
def sign(a, bands, deep=5, side=('6b2f9a', '3a1a66'), line='140a26'):
    """Bands of colour from top to bottom, a lit upper edge, a thick side below, a dark line round it all."""
    p = 3; h, w = a.shape; m = np.zeros((h + deep + 2 * p, w + 2 * p), bool); m[p:p + h, p:p + w] = a; out = np.zeros((*m.shape, 4), np.uint8); body = m.copy()
    for k in range(1, deep + 1): body[k:] |= m[:-k]
    out[spread(body, 2)] = [*rgb(line), 255]
    for k in range(deep, 0, -1): s = np.zeros_like(m); s[k:] = m[:-k]; out[s] = [*rgb(side[0] if k <= deep // 2 else side[1]), 255]
    for y in range(h): out[p + y][m[p + y]] = [*rgb(bands[min(len(bands) - 1, y * len(bands) // h)]), 255]
    top = m & ~np.roll(m, 1, 0); out[top] = [255, 255, 255, 255]; return Image.fromarray(out)
def rows(text, size, bands, deep, gap=2):
    """One sign of several lines, each in the middle."""
    im = [sign(letters(l, 'Jersey25-Regular', size, gap), bands, deep) for l in text.split('/')]; w = max(i.width for i in im); out = Image.new('RGBA', (w, sum(i.height for i in im) - 2 * (len(im) - 1))); y = 0
    for i in im: out.paste(i, ((w - i.width) // 2, y), i); y += i.height - 2
    return out
def portrait(cls, n=40):
    """The fighting face of the Axie, from its own last scene, in 24 colours."""
    im = Image.open(f'{CLIPS}/fin-{cls}/{145:05d}.jpg').convert('RGB'); x, y, s = {'aquatic': (400, 20, 860), 'plant': (460, 40, 860), 'bird': (370, 30, 860), 'beast': (440, 40, 860), 'bug': (340, 40, 860), 'reptile': (500, 40, 860)}[cls]
    im = im.crop((x, y, x + s, y + s)).resize((n, n), Image.LANCZOS); return im.quantize(24, dither=Image.NONE).convert('RGBA')
sign(letters('AXIE', 'Jersey25-Regular', 88, 3), GOLD, 7).save(f'{OUT}/logo-1.png'); sign(letters('BATTLE', 'Jersey25-Regular', 88, 3), GOLD, 7).save(f'{OUT}/logo-2.png')
for i, s in enumerate(film['shots']):
    if 'stage' in s: rows(s['stage'][1], 63, IVORY, 6).save(f'{OUT}/stage-{i}.png')
for c in ('aquatic', 'plant', 'bird', 'beast', 'bug', 'reptile'): portrait(c).save(f'{OUT}/face-{c}.png')
for f in sorted(os.listdir(OUT)): print(f, Image.open(f'{OUT}/{f}').size, end='  ')
