"""The sound of the promo film: what was heard in each clip, laid where the clip stands. usage: mix.py <film.json> <clips dir> <out.wav>"""
import sys, json
import numpy as np
from scipy.io import wavfile
FILM, CLIPS, OUT = sys.argv[1:]; R = 48000; shots = json.load(open(FILM))['shots']
out = np.zeros((int(sum(s['long'] for s in shots) * R) + R, 2)); at = 0.; have = {}
for s in shots:
    if 'clip' in s and s.get('speed', 1) == 1:      # a passage shown faster is silent
        c = s['clip']
        if c not in have: r, x = wavfile.read(f'{CLIPS}/{c}.wav'); assert r == R, r; have[c] = x[:, :2] / 32768 if x.dtype == np.int16 else x[:, :2] / 2147483648
        hold = s.get('hold', 0); a = int(s['from'] * R); n = int((s['long'] - hold) * R); x = have[c][a:a + n].copy(); f = int(.03 * R)
        if len(x): x[:f] *= np.linspace(0, 1, f)[:, None]; g = int(.12 * R); x[-g:] *= np.linspace(1, 0, g)[:, None]; i = int((at + hold) * R); out[i:i + len(x)] += x * (.5 if s.get('kind') == 'title' else 1)
    at += s['long']
out = out[:int(at * R)]; top = np.max(np.abs(out)); out *= min(4., .7 / max(top, 1e-6)); wavfile.write(OUT, R, (out * 32767).astype(np.int16))
print(f'{at:.1f} s, peak was {20 * np.log10(max(top, 1e-6)):.1f} dB; heard {np.mean(np.abs(out).max(1) > .003) * 100:.0f}% of the time')
