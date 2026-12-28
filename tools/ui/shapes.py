"""Fields of distances to an edge (inside is positive): what the signs of glyphs.py are drawn with."""
import numpy as np

class Grid:
    def __init__(s, w=1.1, h=1.1, n=440):
        s.w, s.h = w, h
        s.nx = n if w >= h else int(n * w / h); s.ny = int(s.nx * h / w)
        s.X, s.Y = np.meshgrid(np.linspace(-w, w, s.nx), np.linspace(-h, h, s.ny))
        s.cell = 2 * w / (s.nx - 1)

def bez(a, b, c, n=24):
    t = np.linspace(0, 1, n)[:, None]; return (1 - t) ** 2 * np.array(a, float) + 2 * t * (1 - t) * np.array(b, float) + t * t * np.array(c, float)
def turn(P, a, at=(0, 0)):
    c, s = np.cos(a), np.sin(a); return np.array(P, float) @ np.array([[c, s], [-s, c]]) + at

def poly(g, P):
    P = np.array(P, float); Q = np.roll(P, -1, 0); best = np.full(g.X.shape, 1e9); odd = np.zeros(g.X.shape, bool)
    for (ax, ay), (bx, by) in zip(P, Q):
        ex, ey = bx - ax, by - ay; L = ex * ex + ey * ey
        if L < 1e-12: continue
        px, py = g.X - ax, g.Y - ay; t = np.clip((px * ex + py * ey) / L, 0, 1)
        best = np.minimum(best, (px - t * ex) ** 2 + (py - t * ey) ** 2)
        if ay != by: odd ^= ((ay > g.Y) != (by > g.Y)) & (g.X < ex * (g.Y - ay) / (by - ay) + ax)
    return np.where(odd, 1, -1) * np.sqrt(best)
def stroke(g, P, r):
    """A line with a round tip; r is one width or one for every point."""
    P = np.array(P, float); r = np.broadcast_to(np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, np.size(r)), np.atleast_1d(r)), len(P)); best = np.full(g.X.shape, -1e9)
    for (ax, ay), (bx, by), ra, rb in zip(P[:-1], P[1:], r[:-1], r[1:]):
        ex, ey = bx - ax, by - ay; L = ex * ex + ey * ey + 1e-12; px, py = g.X - ax, g.Y - ay; t = np.clip((px * ex + py * ey) / L, 0, 1)
        best = np.maximum(best, ra + (rb - ra) * t - np.hypot(px - t * ex, py - t * ey))
    return best
def disc(g, r, at=(0, 0), flat=1.): return (r - np.hypot((g.X - at[0]), (g.Y - at[1]) / flat)) * min(1, flat)
def oval(g, a, b, at=(0, 0), tilt=0.): return poly(g, turn([(a * np.cos(t), b * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 48, endpoint=False)], tilt, at))
