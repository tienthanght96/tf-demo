"""Small tools for making sound: every signal is a float array at 44100 Hz, mono (n) or stereo (n, 2)."""
import os, re, subprocess
import numpy as np
from scipy import signal
R = 44100
rng = np.random.default_rng(7)

def seed(n): global rng; rng = np.random.default_rng(n)
def db(x): return 10 ** (x / 20)
def n_(sec): return int(round(sec * R))
def time(sec): return np.arange(n_(sec)) / R
def stereo(x, pan=0.0):
    """Equal power; pan -1 left .. 1 right. What is stereo already is only leaned."""
    a = (np.clip(pan, -1, 1) + 1) * np.pi / 4; l, r = np.cos(a), np.sin(a)
    return np.stack([x * l, x * r], 1) if x.ndim == 1 else x * np.array([l, r]) * np.sqrt(2)
def put(bus, x, at):
    """Adds x to bus at a time in seconds; what does not fit is cut."""
    i = n_(at)
    if i < 0: x = x[-i:]; i = 0
    m = min(len(x), len(bus) - i)
    if m > 0: bus[i:i + m] += x[:m] if x.ndim == bus.ndim else stereo(x)[:m]
def mix(sec, *parts):
    """parts: (at, signal, gain dB[, pan])"""
    out = np.zeros((n_(sec), 2))
    for p in parts: put(out, stereo(p[1], p[3] if len(p) > 3 else 0.0) * db(p[2]), p[0])
    return fades(out, 0, min(.3, sec * .2))

# ---- shapes
def curve(sec, *points, power=1.0):
    """Through (time, value) points, straight or bent."""
    t = time(sec); x, y = zip(*points); k = np.interp(t, x, y)
    return np.sign(k) * np.abs(k) ** power
def ease(sec, *points):
    """The same through logarithms: for frequencies."""
    x, y = zip(*points); return np.exp(np.interp(time(sec), x, np.log(y)))
def pluck(sec, attack=.002, half=.1):
    t = time(sec); return np.minimum(1, t / max(attack, 1e-5)) * .5 ** (np.maximum(0, t - attack) / half)
def fades(x, i=.002, o=.01):
    x = x.copy(); a, b = min(n_(i), len(x) // 2), min(n_(o), len(x) // 2); s = (slice(None),) + (None,) * (x.ndim - 1)
    if a: x[:a] *= (np.arange(a) / a)[s]
    if b: x[-b:] *= (np.arange(b)[::-1] / b)[s]
    return x

# ---- filters
def lo(x, f, order=2): return signal.sosfilt(signal.butter(order, min(f, R * .49), 'low', fs=R, output='sos'), x, axis=0)
def hi(x, f, order=2): return signal.sosfilt(signal.butter(order, f, 'high', fs=R, output='sos'), x, axis=0)
def band(x, a, b, order=2): return signal.sosfilt(signal.butter(order, [a, min(b, R * .49)], 'band', fs=R, output='sos'), x, axis=0)
def shelf(x, f, gain, high=False):
    """gain dB below f, or above it."""
    A, w = 10 ** (gain / 40), 2 * np.pi * f / R; c, al = np.cos(w), np.sin(w) / 2 * np.sqrt(2); q = 2 * np.sqrt(A) * al; s = -1 if high else 1
    b = [A * (A + 1 - s * (A - 1) * c + q), 2 * s * A * (A - 1 - s * (A + 1) * c), A * (A + 1 - s * (A - 1) * c - q)]
    a = [A + 1 + s * (A - 1) * c + q, -2 * s * (A - 1 + s * (A + 1) * c), A + 1 + s * (A - 1) * c - q]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)
def bell(x, f, gain, q=1.0):
    A, w = 10 ** (gain / 40), 2 * np.pi * f / R; al = np.sin(w) / 2 / q; a0 = 1 + al / A
    return signal.lfilter(np.array([1 + al * A, -2 * np.cos(w), 1 - al * A]) / a0, np.array([1, -2 * np.cos(w) / a0, (1 - al / A) / a0]), x, axis=0)

# ---- sources
def white(sec): return rng.standard_normal(n_(sec)) * .3
def wind(sec, f, width, amp=None, tilt=0.0):
    """Noise in a band that moves: f in Hz (number or curve), width in octaves. The heart of every whoosh."""
    n = n_(sec); N, H = 1024, 256; f = np.broadcast_to(f, n) if np.ndim(f) else np.full(n, float(f)); w = np.broadcast_to(width, n) if np.ndim(width) else np.full(n, float(width))
    x = rng.standard_normal(n + 2 * N); fr, tt, Z = signal.stft(x, R, nperseg=N, noverlap=N - H)
    at = np.clip((tt * R - N).astype(int), 0, n - 1); lf = np.log2(np.maximum(fr, 20))[:, None]
    Z *= np.exp(-.5 * ((lf - np.log2(f[at])) / (w[at] / 2)) ** 2) * (np.maximum(fr, 40)[:, None] / 1000) ** (tilt / 6)
    y = signal.istft(Z, R, nperseg=N, noverlap=N - H)[1][N:N + n]; y /= np.sqrt(np.mean(y ** 2)) + 1e-9
    return y * .2 * (1 if amp is None else amp)
def tone(f, sec=None, shape='sin'):
    f = f if np.ndim(f) else np.full(n_(sec), float(f)); p = np.cumsum(f) / R
    if shape == 'sin': return np.sin(2 * np.pi * p)
    out = np.zeros(len(f)); top = int(min(60, R * .45 / max(20, f.max())))      # sums of sines: no aliasing
    for k in range(1, top + 1):
        if shape == 'square' and k % 2 == 0: continue
        out += np.sin(2 * np.pi * k * p) / k
    return out * .6
def modes(sec, parts, attack=.0008):
    """A struck body: (Hz, loudness, half-life) for every way it rings."""
    t = time(sec); out = np.zeros(len(t))
    for f, a, h in parts: out += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * .5 ** (t / h)
    return out * np.minimum(1, t / attack)
def thump(sec, f0, f1, half=.08, bend=.03, click=.3):
    t = time(sec); f = f1 + (f0 - f1) * np.exp(-t / bend); x = np.sin(2 * np.pi * np.cumsum(f) / R) * .5 ** (t / half) * np.minimum(1, t / .001)
    return fades(x, 0, sec * .5) + click * lo(white(sec), 3500) * .5 ** (t / .006)
def bubbles(sec, count, low=300, high=1800, spread=None, size=1.0):
    """Every drop is a sine that slides up as it closes."""
    out = np.zeros(n_(sec)); when = rng.random(count) if spread is None else np.clip(spread(count), 0, 1)
    for k in when:
        f = np.exp(rng.uniform(np.log(low), np.log(high))); d = min(.25, size * 26 / f + .015); t = time(d * 3); up = rng.uniform(1.5, 7)
        put(out, np.sin(2 * np.pi * f * (t + up * t * t)) * np.exp(-t / d * 1.4) * np.minimum(1, t / .002) * rng.uniform(.2, 1) * (500 / f) ** .3, k * (sec - .02))
    return out * .5
def crackle(sec, rate, low=1500, high=9000, amp=None):
    """Single grains: leaves, ice, sparks. rate: grains a second, a number or a curve."""
    n = n_(sec); r = np.broadcast_to(rate, n) if np.ndim(rate) else np.full(n, float(rate)); x = np.where(rng.random(n) < r / R, rng.standard_normal(n) * rng.uniform(.3, 1, n), 0)
    x = band(x, low, high) * 4
    return x if amp is None else x * amp
def grit(x, drive): return np.tanh(x * drive) / np.tanh(drive)

# ---- space
_rooms = {}
def room(sec=2.0, bright=5000, pre=.018, early=.5):
    """The answer of a place to one clap, made of noise: high sounds die sooner than low ones."""
    k = (sec, bright, pre, early)
    if k not in _rooms:
        g = np.random.default_rng(11); n = n_(sec * 1.25); t = np.arange(n) / R; out = np.zeros((n_(pre) + n, 2))
        for c in range(2):
            x = np.zeros(n)
            for a, b, r in [(60, 250, 1.0), (250, 1000, 1.05), (1000, 3000, .8), (3000, 7000, .5), (7000, 14000, .28)]:
                x += band(g.standard_normal(n), a, b) * 10 ** (-3 * t / (sec * r)) * (1 if a < bright else .35)
            x *= np.minimum(1, t / .03) ** .5
            for _ in range(9):
                i = n_(g.uniform(.004, .06)); x[i] += early * g.choice([-1, 1]) * g.uniform(2, 6) * (1 - i / n_(.075))
            out[n_(pre):, c] = x
        _rooms[k] = lo(hi(out, 110), 11000) / np.sqrt(np.sum(out ** 2) / 2)
    return _rooms[k]
def reverb(x, wet=-12, sec=2.0, tail=None, **k):
    """x with its echo; the result is longer by `tail` seconds."""
    x = stereo(x) if x.ndim == 1 else x; h = room(sec, **k); y = signal.fftconvolve(x, h, axes=0) * db(wet); n = len(x) + n_(sec if tail is None else tail)
    out = np.zeros((n, 2)); m = min(n, len(y)); out[:m] = y[:m]; out[:len(x)] += x
    return fades(out, 0, min(.25, n / R / 3))

# ---- finishing
def limit(x, top=-1.5, hold=.004, release=.12):
    """Turns down just before a peak instead of cutting it off."""
    c = db(top); need = np.minimum(1, c / (np.max(np.abs(x), 1) + 1e-9)); w = n_(hold)
    g = -signal.windows.boxcar(1); g = need
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    g = minimum_filter1d(need, 2 * w + 1); a = np.exp(-1 / (release * R)); L = -np.log(np.maximum(g, 1e-6))
    # the gain comes back slowly: a falling envelope over blocks is exact enough
    B = 64; m = -(-len(L) // B); P = np.pad(L, (0, m * B - len(L))).reshape(m, B).max(1); e = 0.0; E = np.empty(m); q = a ** B
    for i, v in enumerate(P): e = max(v, e * q); E[i] = e
    s = uniform_filter1d(np.repeat(E, B)[:len(L)], w)
    return x * np.exp(-np.maximum(s, 0))[:, None]
def loudness(x):
    """Integrated loudness, ITU-R BS.1770, in LUFS."""
    y = signal.lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, .73248077421585], stereo(x) if x.ndim == 1 else x, axis=0)
    y = signal.lfilter([1, -2, 1], [1, -1.99004745483398, .99007225036621], y, axis=0); B, H = n_(.4), n_(.1)
    if len(y) < B: y = np.pad(y, ((0, B - len(y)), (0, 0)))
    c = np.cumsum(np.vstack([np.zeros((1, 2)), y ** 2]), 0); i = np.arange(0, len(y) - B + 1, H); p = ((c[i + B] - c[i]) / B).sum(1); l = -.691 + 10 * np.log10(p + 1e-12)
    g = p[l > -70]
    if not len(g): return -99.
    g = p[(l > -70) & (l > -.691 + 10 * np.log10(g.mean()) - 10)]
    return -.691 + 10 * np.log10(g.mean())
def peak(x): return 20 * np.log10(np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0))) + 1e-9)
def ogg(path, x, quality=4, mono=False):
    x = np.asarray(x.mean(1) if mono and x.ndim > 1 else x, np.float32); c = 1 if x.ndim == 1 else 2; os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(R), '-ac', str(c), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(quality), '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', path], input=x.tobytes(), check=True)
