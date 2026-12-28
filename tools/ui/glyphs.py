"""The flat half of the interface: signs drawn with a soft round pen, the bowl a thing lies in, the ivory it lies on when chosen, one pull of a
wet brush. White on nothing where the game gives the colour. Every sign goes through soften(): all its corners, outer and inner, get the same round."""
import numpy as np
from shapes import Grid, bez, turn, poly, stroke, disc, oval

N = 512
def noise(h, w, sy, sx, seed):      # smooth and endless in both directions
    f = np.fft.fft2(np.random.default_rng(seed).standard_normal((h, w))); y, x = np.fft.fftfreq(h)[:, None], np.fft.fftfreq(w)[None]; n = np.fft.ifft2(f * np.exp(-2 * np.pi ** 2 * ((y * sy) ** 2 + (x * sx) ** 2))).real; return n / n.std()
def blurred(a, r):
    y, x = np.fft.fftfreq(a.shape[0])[:, None], np.fft.fftfreq(a.shape[1])[None]; return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * np.pi ** 2 * r * r * (x * x + y * y))).real
step = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def soften(g, d, r=.05):
    """Coverage of a shape whose corners are all rounded off by about r."""
    px = r / g.cell; a = blurred(np.clip(d / g.cell + .5, 0, 1), px); return np.clip((a - .5) * px * 2.2 + .5, 0, 1)
def small(a, n):      # by area, so edges stay smooth
    k = a.shape[0] // n; return a[:n * k, :n * k].reshape(n, k, n, k).mean((1, 3))

U = lambda *d: np.maximum.reduce(d)
def less(a, *cuts):
    for c in cuts: a = np.minimum(a, -c)
    return a
arc = lambda r, a, b, at=(0, 0), n=40: [(at[0] + r * np.cos(np.radians(t)), at[1] + r * np.sin(np.radians(t))) for t in np.linspace(a, b, n)]
def head(g, at, a, size=.3, wide=1.):      # the tip of an arrow, pointing along a degrees
    P = np.array([(size, 0), (-size * .62, size * .86 * wide), (-size * .62, -size * .86 * wide)]); return poly(g, turn(P, np.radians(a), at))

def near(g):
    q = lambda *P: turn(P, np.radians(-45)); return U(stroke(g, q((0, -.20), (0, .62), (0, 1.02)), [.125, .115, .01]), stroke(g, q((-.30, -.30), (.30, -.30)), .07), stroke(g, q((0, -.30), (0, -.80)), .07), disc(g, .10, q((0, -.90))[0]))
def far(g):
    q = lambda *P: turn(P, np.radians(-45)); return U(stroke(g, q((0, -.86), (0, .55)), .066), head(g, q((0, .62))[0], 45, .36, .9), *[stroke(g, q((s * .03, -.44 - k), (s * .22, -.62 - k)), .058) for s in (-1, 1) for k in (0, .24)])
def stun(g):
    t = np.linspace(0, 1, 70); a = np.radians(80 - 720 * t); r = .06 + .66 * t; return stroke(g, np.stack([r * np.cos(a), r * np.sin(a)], 1), [.07, .11, .10, .035])
def slow(g):
    out = []
    for k in range(6):
        q = lambda *P: turn(P, np.radians(60 * k)); out += [stroke(g, q((0, 0), (0, .84)), .072)] + [stroke(g, q((0, .44), (s * .25, .68)), .058) for s in (-1, 1)]
    return U(*out)
def poison(g): return U(less(disc(g, .50, (-.16, -.28)), stroke(g, arc(.29, 100, 178, (-.16, -.28)), .055)), disc(g, .24, (.50, .30)), disc(g, .145, (-.10, .62)))
def boost(g): return U(*[stroke(g, [(-.50, y - .34), (0, y + .10), (.50, y - .34)], .125) for y in (.52, .02)], stroke(g, [(-.30, -.70), (0, -.44), (.30, -.70)], .10))
def shield(g):
    R = np.concatenate([bez((0, .86), (.30, .66), (.68, .60), 12), bez((.68, .60), (.76, -.38), (0, -.88), 20)[1:]]); return less(poly(g, np.concatenate([R, (R * [-1, 1])[::-1][1:-1]])), stroke(g, [(.0, .52), (.0, -.50)], .05))
def view(g): return U(stroke(g, arc(.62, 152, 38), .095), head(g, arc(.62, 22, 22, n=1)[0], -72, .30), stroke(g, arc(.62, 332, 218), .095), head(g, arc(.62, 202, 202, n=1)[0], 108, .30))
def again(g): return U(stroke(g, arc(.60, 60, 342), .105), head(g, arc(.62, 42, 42, n=1)[0], -42, .34))
def change(g): return U(stroke(g, [(-.66, .32), (.34, .32)], .10), head(g, (.52, .32), 0, .32), stroke(g, [(.66, -.32), (-.34, -.32)], .10), head(g, (-.52, -.32), 180, .32))
def rays(g, near_, far_, w, n=8): return [stroke(g, [(near_ * np.cos(a), near_ * np.sin(a)), (far_ * np.cos(a), far_ * np.sin(a))], w) for a in np.arange(n) * 2 * np.pi / n]
def flash(g): return U(disc(g, .30), *rays(g, .54, .80, .078))
def calm(g): return U(disc(g, .30), *rays(g, .60, .605, .07))
play = lambda g, x, s=1.: poly(g, [(x - .34 * s, .54 * s), (x + .50 * s, 0), (x - .34 * s, -.54 * s)])
def speed1(g): return play(g, 0, 1.1)
def speed(g): return U(play(g, -.36, .92), play(g, .36, .92))
def leave(g): return U(stroke(g, [(.10, .66), (-.62, .66), (-.62, -.66), (.10, -.66)], .10), stroke(g, [(-.14, 0), (.42, 0)], .10), head(g, (.58, 0), 0, .32))
horn = lambda g, x=0.: U(poly(g, [(x - .74, .24), (x - .46, .24), (x - .06, .62), (x - .06, -.62), (x - .46, -.24), (x - .74, -.24)]))
def sound(g): return U(horn(g), stroke(g, arc(.34, -48, 48, (.02, 0)), .078), stroke(g, arc(.68, -50, 50, (.02, 0)), .078))
def sound_none(g): return U(horn(g), stroke(g, [(.24, .26), (.74, -.26)], .082), stroke(g, [(.24, -.26), (.74, .26)], .082))
def tongue(g):
    ring = less(disc(g, .80), disc(g, .63)); e = lambda a, b: less(oval(g, a + .065, b + .065), oval(g, a - .065, b - .065)); return U(ring, e(.33, .71), stroke(g, [(-.7, 0), (.7, 0)], .07))
def boss(g):
    R = [(0, .34), (.20, .42), (.46, .88), (.66, .30), (.70, -.10), (.44, -.38), (.24, -.78), (0, -.86)]; P = R + [(-x, y) for x, y in R[::-1][1:-1]]
    return less(poly(g, P), *[stroke(g, [(s * .20, -.06), (s * .46, .10)], [.055, .09]) for s in (-1, 1)], oval(g, .11, .075, (0, -.56)))
def star(g, k=1.): return poly(g, [(np.sin(i * np.pi / 5) * (.92 if i % 2 == 0 else .50) * k, np.cos(i * np.pi / 5) * (.92 if i % 2 == 0 else .50) * k - .05) for i in range(10)])
def pointer(g): return poly(g, [(-.42, .62), (.62, 0), (-.42, -.62)])
def flag(g): return poly(g, [(-.62, .98), (.62, .98), (.62, -.42), (0, -.90), (-.62, -.42)])
SIGNS = [near, far, stun, slow, poison, boost, shield, view, again, change, flash, calm, speed1, speed, sound, sound_none, leave, tongue, boss, pointer]

white = lambda a, v=1.: np.stack([np.broadcast_to(v, a.shape)] * 3 + [a], -1)
def disc_field(n): y, x = np.mgrid[0:n, 0:n] + .5; return np.hypot(x - n / 2, y - n / 2), np.arctan2(y - n / 2, x - n / 2)

def bowl(n=256):
    """Dark and clear, deeper towards the rim; one thin grey line round it and a fainter one inside."""
    r, _ = disc_field(n); R = n / 2 - 5; ink = np.clip(R - r + .5, 0, 1) * (.50 + .20 * step(r, R * .55, R)); line = np.clip(1.6 - np.abs(r - R), 0, 1) * .62 + np.clip(1.2 - np.abs(r - R + 9), 0, 1) * .20
    a = ink + line * (1 - ink); c = (np.array([.075, .095, .115]) * (ink * (1 - line))[..., None] + np.array([.86, .86, .80]) * line[..., None]) / np.maximum(a, 1e-4)[..., None]; return np.concatenate([c, a[..., None]], -1)
def ivory(h, w, seed=5):
    """Unbleached paper: warm, uneven the way pulp is, no lines on it."""
    n = .55 * noise(h, w, 26, 34, seed) + .35 * noise(h, w, 9, 12, seed + 1) + .25 * noise(h, w, 1.3, 1.6, seed + 2); return np.array([.945, .912, .832]) + n[..., None] * np.array([.012, .013, .017])
def plaque(n=256):
    r, a = disc_field(n); R = n / 2 - 5 - .35 * np.sin(a * 3 + .6) - .25 * np.sin(a * 7 + 2.); c = ivory(n, n) * (1 - .07 * step(r, R * .80, R))[..., None]; return np.concatenate([c, np.clip(R - r + .5, 0, 1)[..., None]], -1)
def pill(w=563, h=144):
    """A strip of the same paper with round ends; cut by hand, so its edge is not quite straight."""
    y, x = np.mgrid[0:h, 0:w] + .5; R = h / 2 - 5; edge = 1.1 * noise(1, w, 0, 60, 31); d = R - np.hypot(np.maximum(np.abs(x - w / 2) - (w / 2 - 5 - R), 0), y - h / 2) + edge; c = ivory(h, w, 9) * (1 - .06 * (1 - step(d, 0, 12)))[..., None]
    return np.concatenate([c, np.clip(d + .5, 0, 1)[..., None]], -1)
def wash(w=1200, h=176):
    """One pull of a wet brush: full and even, a soft wavering edge, thinning out to the right."""
    y, x = np.mgrid[0:h, 0:w] + .5; Y = (y - h / 2) / (h / 2); top = .80 + .045 * noise(1, w, 0, 130, 13) + .012 * noise(1, w, 0, 26, 17); low = .80 + .045 * noise(1, w, 0, 150, 14) + .012 * noise(1, w, 0, 30, 18)
    hair = noise(h, w, 3.4, 220, 11); a = step(np.where(Y < 0, top + Y, low - Y) * h / 2, -2., 5.); lead = 60 + 40 * Y ** 2 + 7 * noise(h, w, 7, 60, 12)
    return white(a * step(x - lead, -7, 9) * step(w - x + hair * 26, 10, 520) ** .8 * (.95 + .05 * step(hair, -1, 1)))

def items(n=128):
    out = {}
    for f in SIGNS: g = Grid(1., 1., N); out[f.__name__] = white(small(soften(g, f(g)), n)[::-1])
    g = Grid(1., 1., N); s = soften(g, star(g), .10); inner = soften(g, star(g, .955), .10); out['star_line'] = white(small(np.clip(s - inner, 0, 1), 256)[::-1]); out['star_fill'] = white(small(s, 256)[::-1]); out['flag'] = white(small(soften(g, flag(g), .045), 256)[::-1])
    return out | {'bowl': bowl(), 'plaque': plaque(), 'pill': pill(), 'wash': wash()}

if __name__ == '__main__':      # a look at all of them: glyphs.py out.png
    import sys; from PIL import Image
    I = items(); im = Image.new('RGBA', (8 * 150, 150 * 4 + 560), '#39434a'); p = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1'), 'RGBA')
    for i, k in enumerate([f.__name__ for f in SIGNS]): im.alpha_composite(p(I[k] * [.95, .92, .83, 1]), (i % 8 * 150 + 11, i // 8 * 150 + 11)); im.alpha_composite(p(I[k] * [.95, .92, .83, 1]).resize((26, 26), 1), (i % 8 * 150 + 120, i // 8 * 150 + 120))
    x = 10
    for k in ('bowl', 'plaque', 'star_line', 'flag'): im.alpha_composite(p(I[k]), (x, 460)); x += 270
    im.alpha_composite(p(I['pill']), (10, 730)); im.alpha_composite(p(I['wash'] * [.05, .06, .08, .8]), (0, 890)); im.save(sys.argv[1])
