"""The players: recordings of real instruments (samples.txt), each tuned by ear of the machine and pitched to the note that is asked for."""
import glob, os, re
import numpy as np
from scipy.io import wavfile
from scipy import signal
import warnings; warnings.filterwarnings('ignore')
from dsp import *
AT = os.path.expanduser('~/.cache/axie-build/samples/'); KEEP = os.path.expanduser('~/.cache/axie-build/tuned.json')
STEP = {'c': 0, 'd': 2, 'e': 4, 'f': 5, 'g': 7, 'a': 9, 'b': 11}
def midi(name):
    m = re.fullmatch(r'([A-Ga-g])([#b]?)(-?\d)', name); return STEP[m[1].lower()] + {'#': 1, 'b': -1, '': 0}[m[2]] + 12 * (int(m[3]) + 1)
def read(path):
    r, x = wavfile.read(path); k = {'int16': 32768, 'int32': 2147483648, 'uint8': 128}.get(str(x.dtype), 1); x = x.astype(np.float64) / k
    if x.ndim == 1: x = np.stack([x, x], 1)
    if r != R: g = np.gcd(r, R); x = signal.resample_poly(x, R // g, r // g, axis=0)
    e = np.max(np.abs(x), 1); i = np.argmax(e > e.max() * .02)
    return x[max(0, i - n_(.003)):, :2]
def heard(x, near):
    """The pitch in Hz that is really there, looked for within an octave and a half of `near`."""
    a = x[n_(.12):n_(.12) + 16384].mean(1); a = a if len(a) > 4000 else x[:16384].mean(1); a = a - a.mean(); N = 65536
    c = np.fft.irfft(np.abs(np.fft.rfft(a * np.hanning(len(a)), N)) ** 2); w = np.fft.irfft(np.abs(np.fft.rfft(np.hanning(len(a)), N)) ** 2); c = c / np.maximum(w, w[0] * .01); c /= c[0]
    lo_, hi_ = int(R / near / 2.9), int(min(len(a) * .6, R / near * 2.9)); s = c[lo_:hi_]; top = s.max(); i = next((i for i in range(1, len(s) - 1) if s[i] > .86 * top and s[i] >= s[i - 1] and s[i] >= s[i + 1]), int(np.clip(np.argmax(s), 1, len(s) - 2))) + lo_
    p = (c[i - 1] - c[i + 1]) / (2 * (c[i - 1] - 2 * c[i] + c[i + 1]) + 1e-12); return R / (i + p), top

class Player:
    """gain dB; soft: which recordings sound quiet; early: seconds a bow needs before the note is there; let: seconds it rings on after its end;
    ear: the names of the files are not to be trusted, only what is heard."""
    def __init__(self, folder, name, layers=None, early=0.0, let=.25, ring=False, tuned=True, even=True, only=None, ear=False):
        files = sorted(f for f in glob.glob(AT + glob.escape(folder) + '/*.wav') if re.search(name, os.path.basename(f)) and (not only or re.search(only, os.path.basename(f)))); assert files, folder
        self.early, self.let, self.ring, self.even, self.last = early, let, ring, even, {}; self.set = {}
        raw = [(f, re.search(name, os.path.basename(f))) for f in files]; import json
        known = json.load(open(KEEP)) if os.path.exists(KEEP) else {}
        for f, m in raw:
            key = os.path.relpath(f, AT); near = midi(m['note'])
            if tuned and key not in known: hz, sure = heard(read(f), 440 * 2 ** ((near - 69) / 12)); known[key] = [float(69 + 12 * np.log2(hz / 440)) if hz > 0 else 0., float(sure)]
        json.dump(known, open(KEEP + str(os.getpid()), 'w')); os.replace(KEEP + str(os.getpid()), KEEP)
        if ear: raw = [(f, m) for f, m in raw if known[os.path.relpath(f, AT)][1] > .84]
        off = [round((known[os.path.relpath(f, AT)][0] - midi(m['note'])) / 12) for f, m in raw] if tuned else [0]; self.octave = int(np.median(off))
        for f, m in raw:
            want = midi(m['note']) + 12 * self.octave; real = known[os.path.relpath(f, AT)][0] if tuned else want
            if ear: want = int(round(real))
            v = m.groupdict().get('v') or '1'; v = layers.index(v) if layers else int(re.sub(r'\D', '', v) or 1)
            self.set.setdefault(v, {}).setdefault(want, []).append((f, real if abs(real - want) < .7 else want))
        self.vs = sorted(self.set)
    cache = {}
    def take(self, path):
        if path not in Player.cache:
            x = read(path)
            if self.even: h = x[:n_(1.2)]; x = x / (np.sqrt(np.mean(h ** 2)) + 1e-9) * .1
            Player.cache[path] = x
        return Player.cache[path]
    def play(self, note, sec, vel=.7, bend=None):
        """One note, stereo. bend: curve of cents, as (time, cents) points."""
        v = self.vs[min(len(self.vs) - 1, int(vel * len(self.vs)))]; near = min(self.set[v], key=lambda k: (abs(k - note), k)); takes = self.set[v][near]
        i = self.last.get((v, near), -1) + 1; self.last[(v, near)] = i; path, real = takes[i % len(takes)]; x = self.take(path)
        n = n_(sec + self.early + self.let); step = np.full(n, 2 ** ((note - real) / 12))
        if bend: t = np.arange(n) / R - self.early; b, c = zip(*bend); step = step * 2 ** (np.interp(t, b, c) / 1200)
        at = np.cumsum(step) - step[0]
        if at[-1] > len(x) - 4 and not self.ring:      # a note held longer than the recording: its middle goes round
            a, b = int(len(x) * .35), int(len(x) * .8); f = (b - a) // 3; loop = x[a:b].copy(); k = np.linspace(0, 1, f)[:, None]; loop[-f:] = loop[-f:] * np.sqrt(1 - k) + x[a - f:a] * np.sqrt(k); reps = int(np.ceil((at[-1] - a) / len(loop))) + 1
            x = np.vstack([x[:a]] + [loop] * reps)
        keep = at < len(x) - 3; at = at[keep]; j = np.maximum(1, at.astype(int)); u = (at - j)[:, None]
        p0, p1, p2, p3 = x[j - 1], x[j], x[j + 1], x[j + 2]; y = p1 + .5 * u * (p2 - p0 + u * (2 * p0 - 5 * p1 + 4 * p2 - p3 + u * (3 * (p1 - p2) + p3 - p0)))
        if not self.ring:
            e = n_(sec + self.early)
            if len(y) > e: m = len(y) - e; y[e:] *= (np.cos(np.linspace(0, np.pi, m)) * .5 + .5)[:, None]
        else: y = fades(y, 0, min(.4, self.let * .5))
        return y * (.25 + .75 * vel) ** 1.4

NOTE = r'(?P<note>[A-G]#?-?\d)'
def orchestra(*names):
    S = 'vsco/Strings/'; V = 'vcsl/'
    make = {
        'kalimba': lambda: Player(V + 'Idiophones/Plucked Idiophones/Kalimba, Tanzania', 'Main_' + NOTE, ring=True, let=1.6, ear=True),
        'harp': lambda: Player(V + 'Chordophones/Composite Chordophones/Concert Harp', 'KSHarp_' + NOTE + r'_(?P<v>p|mf|f)\d', ['p', 'mf', 'f'], ring=True, let=2.6, only=r'_(mf|f)\d'),
        'flute': lambda: Player('vsco/Woodwinds/Flute/expvib', 'expvib_' + NOTE, early=.05, let=.2),
        'chime': lambda: Player(V + 'Idiophones/Struck Idiophones/Hand Chimes', 'sus_' + NOTE, ring=True, let=3),
        'glock': lambda: Player('vsco/Percussion/Glock', 'medium_' + NOTE, ring=True, let=2),
        'glass': lambda: Player(V + 'Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow', r'glass\d_' + NOTE, early=.3, let=1.0),
        'cello_trem': lambda: Player(S + 'Cello Section/trem', '_' + NOTE + r'_v(?P<v>\d)', early=.05, let=.3),
        'violin_trem': lambda: Player(S + 'Violin Section/Trem', '_' + NOTE + r'_v(?P<v>\d)', early=.05, let=.3),
        'horn': lambda: Player('vsco/Brass/F Horn/sus', 'sus_' + NOTE + r'_v(?P<v>\d)', early=.05, let=.25),
        'trombone': lambda: Player('vsco/Brass/Tenor Trombone/sus', 'sus_' + NOTE + r'_v(?P<v>\d)', early=.04, let=.22),
    }
    return {n: make[n]() for n in names or make}
def shots(folder, name):
    """Drums and cymbals: takes of one stroke, played in turn."""
    f = sorted(p for p in glob.glob(AT + glob.escape(folder) + '/**/*.wav', recursive=True) if re.search(name, os.path.basename(p))); assert f, (folder, name)
    out = []
    for p in f: x = read(p); out.append(x / (np.max(np.abs(x)) + 1e-9) * .5)
    return out
if __name__ == '__main__':
    import sys
    from concurrent.futures import ProcessPoolExecutor
    for n, p in orchestra(*sys.argv[1:]).items():
        c = [100 * (r - w) for v in p.set.values() for w, t in v.items() for _, r in t]; ks = sorted(k for v in p.set.values() for k in v)
        print(f'{n:12} octave {p.octave:+d}  notes {ks[0]}..{ks[-1]}  layers {p.vs}  tuning {min(c):+.0f}..{max(c):+.0f} cents')
