"""Every sound of a battle. Each class is made of one stuff: water, wood and leaves, wind and storm, fur and claws, wings and silk, stone and
venom. What has a pitch takes it from D minor pentatonic, so sounds never clash. The length of a skill comes from rules.json, so blows sound where they land.
usage: sfx.py <out dir> <index.json> [name...]"""
import sys, json, os, zlib
import numpy as np
import dsp
from dsp import *
from band import orchestra, shots, midi
HERE = os.path.dirname(os.path.abspath(__file__)); RULES = json.load(open(HERE + '/../../game/data/rules.json'))
hz = lambda n: 440 * 2 ** ((midi(n) - 69) / 12)
rnd = lambda a, b: dsp.rng.uniform(a, b)

# ---- building blocks; all mono unless they say otherwise
def swell(sec, top, up=2., down=2.):
    """0 at both ends, 1 at `top` (a part of the length)."""
    t = np.linspace(0, 1, n_(sec)); return np.where(t < top, (t / top) ** up, np.clip((1 - t) / (1 - top), 0, 1) ** down)
def whoosh(sec, f0, f1, f2=None, top=.5, width=1.4, up=2., down=2.):
    f = ease(sec, (0, f0), (sec * top, f1), (sec, f2 or f0)); return wind(sec, f, width, swell(sec, top, up, down)) * 2.2
def slash(sec=.22, f0=1400, f1=5200): return whoosh(sec, f0, f1, f0 * .7, .35, 1.0, 1.5, 2.5) + whoosh(sec, f1 * 1.2, f1 * 2, f1, .3, .8, 2, 3) * .35
def thud(size=1., half=.09, click=.35): return grit(thump(max(.5, half * size * 6), 170 / size, 52 / size ** .5, half * size, .03, click), 1.6)
def snap(sec=.05, lo_=900, hi_=6000): return band(white(sec), lo_, hi_) * pluck(sec, .0006, .007) * 3
def wood(f=220, sec=.4, hollow=1.): return modes(sec, [(f, 1, .05 * hollow), (f * 2.42, .55, .028), (f * 4.1, .3, .016), (f * 6.3, .16, .010)]) * .6 + lo(snap(sec), 4000) * .35
def splash(sec=.8, size=1.):
    t = time(sec); f = ease(sec, (0, 3800), (.12, 1900), (sec, 700)); body = wind(sec, f, 2.4) * (.5 ** (t / (.10 * size))) * np.minimum(1, t / .004) * 2.6; foam = crackle(sec, 900 * .5 ** (t / .22), 2500, 11000) * .5
    return body + foam + bubbles(sec, int(26 * size), 350, 1900, lambda n: dsp.rng.beta(1.2, 3, n)) * .9 + thump(sec, 210 / size, 70, .06 * size, .03, 0) * .7
def chomp(size=1.): x = np.zeros(n_(.45)); put(x, wood(330 / size, .2, .6) * .9 + snap(.2, 1200, 7000), 0); put(x, wood(260 / size, .25, .7) + thump(.25, 190 / size, 80 / size, .05 * size, .02, .2), .045 * size); return x
def growl(sec, f, open_=(500, 1100), rough=.7, amp=None):
    """A throat: a rough low tone through two hollows that open and close."""
    f = f if np.ndim(f) else np.full(n_(sec), float(f)); n = len(f); j = lo(dsp.rng.standard_normal(n), 28) * 6; f = f * (1 + .10 * j * rough); x = tone(f, shape='saw') * (1 - rough * .6 * (.5 + .5 * tone(f * .5))) + lo(dsp.rng.standard_normal(n), 3000) * .12 * rough
    y = band(x, open_[0] * .55, open_[0] * 1.5) * 1.3 + band(x, open_[1] * .75, open_[1] * 1.4) * .8 + lo(x, 240) * .8 + band(x, 2200, 4200) * .15; y = grit(y, 2.2); return y * (1 if amp is None else amp) * .6
def buzz(sec, f, beat=0., amp=None): f = f if np.ndim(f) else np.full(n_(sec), float(f)); x = tone(f * (1 + .012 * lo(dsp.rng.standard_normal(len(f)), 20) * 12), shape='saw'); x = band(x, 260, 3600) * (1 + .5 * tone(np.full(len(f), beat or 23.))) ; return x * .5 * (1 if amp is None else amp)
def rocks(sec, count, low=160, high=1400, spread=None):
    out = np.zeros(n_(sec)); when = np.clip(dsp.rng.beta(1, 3, count) if spread is None else spread(count), 0, 1)
    for k in when: f = np.exp(rnd(np.log(low), np.log(high))); put(out, (modes(.16, [(f, 1, .018), (f * 1.73, .6, .012), (f * 2.9, .4, .007)]) + lo(snap(.16), f * 5) * .6) * rnd(.2, 1) * (400 / f) ** .35, k * (sec - .16))
    return out * .8
def leaves(sec, rate=500, amp=None): return crackle(sec, rate, 1800, 9000, amp) * .55 + wind(sec, 4200, 1.6, None if amp is None else amp) * .25
def bells(sec, notes, step=.07, half=.35, bright=1.):
    """Small glass bells one after another; stereo."""
    out = np.zeros((n_(sec), 2))
    for i, n in enumerate(notes): f = hz(n); put(out, stereo(modes(min(sec, 1.6), [(f, 1, half), (f * 2.76, .30 * bright, half * .45), (f * 5.4, .12 * bright, half * .2)], .002), .5 * np.sin(i * 2.4)) * .28, i * step)
    return out
_o = {}
def play(name, notes, step, beats=.9, vel=.6, sec=2.2, gain=-2.):
    """A few notes on a recorded instrument; stereo."""
    if name not in _o: _o.update(orchestra(name))
    out = np.zeros((n_(sec), 2))
    for i, n in enumerate(notes): put(out, _o[name].play(midi(n), beats, vel) * db(gain), i * step)
    return fades(out, 0, .3)
def take(folder, name, i=0): return shots('vsco/' + folder, name)[i]
def rule(cls, kind): return RULES['ults'][cls] if kind == 'ult' else RULES['skills'][f'{cls}-{kind}']
def times(r): return [r['land'] + i * r.get('gap', 0) for i in range(r.get('times', 1))]

# ---- the skills. S(cls, kind): how long it takes until the first blow is `land`; the power is let go at .52 of that
SK = {}
def skill(f): SK[f.__name__.replace('_', '-')] = f; return f
@skill
def aquatic_back(r, L, go):
    T = times(r); return mix(2.6, (0, bubbles(.6, 14, 300, 1100) * swell(.6, .8), -6), (go * .5, whoosh(1.5, 260, 760, 300, .55, 2.6), 0, -.1), (go, wind(1.1, 5200, 1.6, swell(1.1, .5)), -9), *[(t, splash(.9, .9 + .15 * i), -3 + i, .2 * i - .2) for i, t in enumerate(T)])
@skill
def aquatic_horn(r, L, go): return mix(2.4, (0, whoosh(go + .05, 500, 1700, top=.9), -10), (go, wind(L - go + .1, ease(L - go + .1, (0, 1500), (.3, 2900)), 1.0, swell(L - go + .1, .7, .6, 3)) * 2 + bubbles(L - go + .1, 10, 700, 2400) * .6, -3), (L, splash(.7, .8), -3), (L + .02, bells(1.3, ['D6', 'A6', 'F6'], .03, .22, 1.6), -9))
@skill
def aquatic_mouth(r, L, go): return mix(2.4, (0, bubbles(go, 7, 300, 800), -8), (go, whoosh(L - go + .08, 300, 1500, top=.8), -6), (L, chomp(.9), 0), (L + .02, splash(.5, .6), -6), (L + .15, bubbles(.8, 26, 500, 1500, lambda n: dsp.rng.random(n)) * curve(.8, (0, 0), (.3, 1), (.8, 0)), -3), (L + .35, bells(1, ['A5', 'D6'], .09), -12))
@skill
def aquatic_tail(r, L, go): return mix(2.4, (go * .6, whoosh(L - go * .6 + .1, 240, 1100, top=.85, width=2), -3), (L, snap(.08, 700, 5000), -2), (L, splash(1.1, 1.35), 1), (L + .03, bells(1.2, ['F6', 'D6'], .05, .2, 1.6), -12))
@skill
def aquatic_ult(r, L, go):
    T = times(r); return mix(4.6, (0, whoosh(L + .3, 90, 420, 200, .85, 2.4), 2), (0, bubbles(L, 34, 200, 1100, lambda n: dsp.rng.beta(2.5, 1, n)), -3), (0, tone(ease(L + .1, (0, hz('D2')), (L, hz('D3')))) * swell(L + .1, .92), -9), (go, play('harp', ['D4', 'F4', 'A4', 'C5', 'D5', 'F5', 'A5', 'D6'], .075, 1.6, .7, 3), -2),
        *[(t, splash(1.6, 1.5 + .3 * i), i - 1, .35 * (i - 1)) for i, t in enumerate(T)], *[(t, thud(1.5), -3) for t in T], (T[-1], whoosh(1.9, 500, 900, 250, .08, 2.6), 0), (T[-1] + .1, bubbles(1.8, 30, 400, 1700, lambda n: dsp.rng.beta(1, 2, n)), -6))
@skill
def plant_back(r, L, go): return mix(2.6, (0, leaves(L + .5, 700, swell(L + .5, .75)), -4), (L * .3, play('kalimba', ['D4', 'A4', 'D5', 'F5'], .09, 1, .6), 0), (L, wood(196, .5, 1.6), -5), (L, play('harp', ['D3', 'A3', 'D4'], .015, 1.4, .6), -3), (L, whoosh(.8, 500, 900, 300, .15, 2), -10))
@skill
def plant_horn(r, L, go):
    T = times(r); return mix(2.3, (go * .4, rocks(.5, 10, 200, 700, lambda n: dsp.rng.random(n)), -9), (go, whoosh(L - go + .1, 200, 700, top=.9, width=2), -6), *[(t, thud(.8, .06), -5) for t in T], *[(t, wood(240 + 55 * i, .35), -1, .3 * (i - 1)) for i, t in enumerate(T)], *[(t, slash(.16, 1200, 3600), -9, .3 * (1 - i)) for i, t in enumerate(T)], (L, leaves(1.1, 900, curve(1.1, (0, 1), (.4, .7), (1.1, 0))), -5))
@skill
def plant_mouth(r, L, go): return mix(3.0, (0, leaves(1.0, 260, swell(1., .6)), -9), (L * .35, play('harp', ['D4', 'F4', 'A4', 'C5', 'D5', 'A5'], .07, 1.6, .55, 2.6), 0), (L, bells(1.6, ['D6', 'A6', 'D7'], .10, .4, .6), -9), (L, whoosh(1.2, 900, 1700, 900, .3, 1.6), -16))
@skill
def plant_tail(r, L, go): return mix(2.0, (go * .5, whoosh(L - go * .5 + .06, 180, 900, top=.9, width=1.8), 0), (L, wood(150, .6, 2.0), 2), (L, thud(1.25), 0), (L, leaves(.9, 1500, curve(.9, (0, 1), (.9, 0), power=2)), -3), (L + .05, rocks(.5, 8, 300, 1200), -9))
@skill
def plant_ult(r, L, go): return mix(4.8, (0, leaves(L + 1.4, 1100, swell(L + 1.4, .55)), -3), (0, whoosh(L + .5, 160, 700, 300, .8, 2.4), 0), (go * .4, play('harp', ['D3', 'A3', 'D4', 'F4', 'A4', 'C5', 'D5', 'F5', 'A5', 'D6'], .085, 2.2, .7, 4), 1), (L, wood(110, .9, 3.0), 0), (L, thud(1.7, .12), 0), (L, play('chime', ['D5', 'A5'], .12, 2.4, .6, 3), 0), (L + .25, bells(2, ['D6', 'F6', 'A6', 'C7', 'D7'], .11, .5, .6), -9), (L + .05, whoosh(1.8, 700, 1300, 500, .12, 2.2), -6))
@skill
def bird_back(r, L, go): return mix(2.8, (0, whoosh(L + .5, 600, 1500, 900, .7, 1.8), -7), (0, wind(L, 2600, 1.4, swell(L, .8) * (.5 + .5 * tone(ease(L, (0, 11), (L, 26))))) * 1.6, -4), (L * .45, play('flute', ['D5', 'A5', 'D6'], .13, .28, .6, 1.8), 7), (L, bells(1.5, ['A6', 'D7'], .07, .3, .5), -13))
@skill
def bird_horn(r, L, go): return mix(1.9, (0, whoosh(go, 900, 2400, top=.85), -10), *[(go + .05 * i, slash(.3, 1500 + 300 * i, 5000), -3, .5 * (i - 1)) for i in range(3)], *[(L + .035 * i, snap(.05, 1800, 9000), 0, .5 * (i - 1)) for i in range(3)], *[(L + .035 * i, wood(520 + 90 * i, .15, .5), -5, .5 * (i - 1)) for i in range(3)], (L, wind(.6, 3200, 1.3, swell(.6, .05, 1, 2) * (.5 + .5 * tone(24., .6))), -4))
@skill
def bird_mouth(r, L, go): return mix(1.9, (go * .4, whoosh(L - go * .4 + .03, 700, 3400, top=.93, width=1.1), -1), (go, tone(ease(.16, (0, 2100), (.05, 2900), (.16, 1500))) * swell(.16, .3) * .4, -7), (L, snap(.06, 1500, 9000), 2), (L, wood(430, .3, .8), 0), (L, thud(.8, .06), -1), (L + .02, slash(.4, 1600, 4200), -6))
@skill
def bird_tail(r, L, go):
    T = times(r); return mix(2.3, (go * .3, whoosh(1.7, 400, 1200, 500, .6, 2.), -5), *[(t - .10, slash(.34, 900 + 200 * i, 4200 + 700 * i), 2, .6 * (-1) ** i) for i, t in enumerate(T)], *[(t, snap(.05, 2000, 10000), -4, .6 * (-1) ** i) for i, t in enumerate(T)], *[(t, tone(ease(.3, (0, hz('A6')), (.3, hz('G6')))) * pluck(.3, .004, .05) * .3, -10) for t in T])
def bolt(sec=1.2, size=1.): t = time(sec); c = np.zeros(n_(sec)); [put(c, snap(.05, 700, 9000) * rnd(.4, 1.2), rnd(0, .09) if i else 0) for i in range(7)]; return c + wind(sec, ease(sec, (0, 2600), (.1, 700), (sec, 160)), 2.6) * .5 ** (t / (.14 * size)) * 2.6 + lo(white(sec), 130) * swell(sec, .12, 1, 2) * 3
@skill
def bird_ult(r, L, go):
    T = times(r); return mix(4.8, (0, whoosh(L + 1.8, 260, 900, 300, .6, 2.6), 0), (0, whoosh(L + .2, 1400, 3400, 1500, .9, 1.2), -6), (0, play('violin_trem', ['D5', 'A5'], .02, L, .5, L + .6) * swell(L + .6, .85)[:, None], -6), *[(t, bolt(1.5, 1 + .25 * i), i * .6 - 1, .5 * (-1) ** i) for i, t in enumerate(T)], *[(t, thud(1.3), -4) for t in T], (T[-1], lo(white(2.4), 170) * swell(2.4, .1, 1, 1.6) * (1 + .5 * lo(white(2.4), 6) * 20) * 3, -1), (T[-1] + .1, bells(1.6, ['D7', 'A6', 'F6'], .09, .3), -14))
@skill
def beast_back(r, L, go): return mix(2.0, (0, growl(L + .1, ease(L + .1, (0, 78), (L, 118)), amp=swell(L + .1, .8)), -2), *[(L - .05 + .055 * i, slash(.24, 900, 3400), 0, .4 * (i - 1)) for i in range(3)], (L, thud(1.), -1), *[(L + .055 * i, snap(.05, 900, 6000), -4, .4 * (i - 1)) for i in range(3)], (L + .1, play('horn', ['D3', 'A3'], .01, .5, .5, 1.2), -8))
@skill
def beast_horn(r, L, go): return mix(2.4, *[(go * .35 + .11 * i, thud(.7, .05, .2), -11 + 2 * i) for i in range(5)], (go, whoosh(L - go + .05, 200, 900, top=.92, width=1.8), -2), (L, thud(1.5, .11), 3), (L, wood(170, .5, 1.4), 0), (L, snap(.08, 500, 5000), 0), (L + .08, modes(1.2, [(hz('A5'), .5, .25), (hz('A5') * 1.013, .5, .25), (hz('D6') * 1.4, .2, .15)]) * (.6 + .4 * tone(7., 1.2)), -13))
@skill
def beast_mouth(r, L, go):
    T = times(r); return mix(1.9, (0, growl(L, ease(L, (0, 92), (L, 128)), amp=swell(L, .75)), -3), *[(t - .07, slash(.12, 700, 2200), -8) for t in T], *[(t, chomp(1.1), 1, .25 * (-1) ** i) for i, t in enumerate(T)], *[(t, thud(.9, .06), -4) for t in T], (T[-1] + .08, growl(.4, ease(.4, (0, 120), (.4, 80)), amp=swell(.4, .2)), -9))
@skill
def beast_tail(r, L, go): return mix(2.0, (go * .3, whoosh(L - go * .3 + .15, 160, 800, 400, .82, 2.0), 2), (L, thud(1.4, .10), 1), (L, snap(.08, 500, 4200), -2), (L + .02, whoosh(.5, 900, 600, 250, .06, 2.2), -4), (L + .05, rocks(.5, 9, 250, 900), -8))
def fire(sec, amp=None): return (wind(sec, 420, 2.4) * (1 + .6 * lo(dsp.rng.standard_normal(n_(sec)), 11) * 9) + crackle(sec, 70, 900, 5000) * .9) * (1 if amp is None else amp)
@skill
def beast_ult(r, L, go): return mix(4.8, (0, growl(L * .8, ease(L * .8, (0, 60), (L * .8, 112)), amp=swell(L * .8, .7)), -1), (0, fire(L + .1, swell(L + .1, .95)), -1), (go * .6, tone(ease(L - go * .6, (0, 1500), (L - go * .6, 260))) * swell(L - go * .6, .8) * .35, -6), (go * .6, whoosh(L - go * .6 + .05, 1800, 700, 300, .93, 1.8), 1), (L, thud(2.2, .16), 5), (L, bolt(2.2, 2.6), 0), (L, fire(2.6, curve(2.6, (0, 1), (.8, .5), (2.6, 0))), 1), (L + .08, rocks(1.4, 26, 120, 900), -5), (L, take('VSCO 1 Percussion/varMetal/Gong', r'hit_f\.')[:n_(3)], -7))
@skill
def bug_back(r, L, go): return mix(2.8, (0, buzz(L + .5, ease(L + .5, (0, 150), (L, 294), (L + .5, 294)), 27, swell(L + .5, .7)), -9), (0, wind(L + .6, 5200, 1.2, swell(L + .6, .65) * (.5 + .5 * tone(31., L + .6))), -5), (L * .5, play('glass', ['D5', 'A5'], .03, 1.1, .5, 2.2), 2), (L, bells(1.5, ['F6', 'A6', 'D7'], .08, .3, .8), -10))
@skill
def bug_horn(r, L, go): return mix(1.9, (0, buzz(go + .05, ease(go + .05, (0, 120), (go, 260)), 31, swell(go + .05, .85)), -6), (go, buzz(L - go + .05, ease(L - go + .05, (0, 520), (L - go, 340)), 60, swell(L - go + .05, .4)), -1), (go, whoosh(L - go + .05, 1500, 3800, top=.85, width=.9), -5), (L, snap(.04, 2200, 10000), 1), (L, wood(620, .15, .5), -4), (L + .02, crackle(.9, 260 * .5 ** (time(.9) / .3), 1500, 6000), -5), (L + .02, bubbles(.7, 12, 250, 700, lambda n: dsp.rng.beta(1, 2, n)), -6))
def chitter(sec, rate=34): x = np.zeros(n_(sec)); [put(x, wood(rnd(900, 1500), .05, .25) * rnd(.4, 1), i / rate) for i in range(int(sec * rate))]; return x
@skill
def bug_mouth(r, L, go): return mix(2.1, (0, chitter(go + .1) * swell(go + .1, .7), -8), (go, buzz(L - go, 210, 40, swell(L - go, .8)), -8), (L, chomp(.8), 1), (L + .02, bubbles(.35, 14, 200, 700, lambda n: dsp.rng.beta(1, 2, n)), -4), (L + .15, buzz(.7, ease(.7, (0, 150), (.7, 330)), 18, swell(.7, .5)), -8), (L + .2, whoosh(.7, 500, 1700, top=.7, width=1), -10))
@skill
def bug_tail(r, L, go): return mix(2.2, (0, chitter(go, 26) * swell(go, .7), -11), (go - .05, tone(ease(L - go + .05, (0, 420), (L - go + .05, 2400))) * swell(L - go + .05, .85) * .25 + whoosh(L - go + .05, 1200, 5200, top=.9, width=.8), -1), (L, snap(.05, 1500, 8000), 0), (L, whoosh(.35, 2800, 1400, 500, .06, 1.4), 0), (L + .03, tone(ease(.6, (0, 260), (.1, 170), (.6, 150))) * (1 + .5 * tone(19., .6)) * pluck(.6, .01, .10) * .8, -4), (L + .05, crackle(.9, 160, 2500, 9000, curve(.9, (0, 1), (.9, 0))), -7))
@skill
def bug_ult(r, L, go): return mix(4.8, (0, buzz(L + .9, ease(L + .9, (0, 90), (L, 235), (L + .9, 150)), 21, swell(L + .9, .62)), -1), (.1, stereo(buzz(L + .7, ease(L + .7, (0, 133), (L, 352), (L + .7, 210)), 29, swell(L + .7, .66)), -.7), -4), (.1, stereo(buzz(L + .7, ease(L + .7, (0, 119), (L, 311), (L + .7, 190)), 34, swell(L + .7, .66)), .7), -4), (0, chitter(L, 42) * swell(L, .8), -7), (L, thud(1.6, .12), 1), *[(L + .045 * i, snap(.05, 1600, 9000), -3, .6 * np.sin(i * 2.3)) for i in range(8)], (L, whoosh(1.6, 1600, 900, 300, .05, 2.2), 0), (L + .1, crackle(2.2, 420 * .5 ** (time(2.2) / .6), 1500, 7000), -4), (L, play('cello_trem', ['D3', 'Eb3'], .0, 1.6, .7, 2.4), -4))
@skill
def reptile_back(r, L, go): return mix(2.4, (0, lo(white(L + .4), 180) * swell(L + .4, .75) * 3, 0), *[(go + (L - go) * k, rocks(.4, 7, 180, 900), -6 + 5 * k, -.4 + .8 * k) for k in (0, .3, .6)], (L, thud(1.5, .11), 2), (L, take('Miscellania Raw/Misc 1', 'brick_scrape2')[:n_(.7)], -5), (L, rocks(.8, 26, 150, 1100), 1), (L + .16, wood(130, .4, 1.4), -4))
@skill
def reptile_horn(r, L, go): return mix(2.4, (0, take('Miscellania Raw/Misc 1', r'brick_scrape\.')[:n_(L)] * swell(min(L, len(take('Miscellania Raw/Misc 1', r'brick_scrape\.')) / R), .8)[:n_(L), None], -9), (go, lo(white(L - go + .1), 220) * swell(L - go + .1, .9) * 3, -2), (L, snap(.09, 400, 5200), 3), (L, thud(1.4, .10), 1), (L, rocks(1.2, 34, 160, 1700), 2), (L + .02, whoosh(.7, 700, 400, 180, .06, 2.4), -4))
def hiss(sec, amp=None, f=5200): return wind(sec, f, 1.3) * (1 + .5 * lo(dsp.rng.standard_normal(n_(sec)), 18) * 8) * 1.4 * (1 if amp is None else amp)
@skill
def reptile_mouth(r, L, go): return mix(1.9, (0, hiss(L * .9, swell(L * .9, .7)), -5), (go, growl(L - go, ease(L - go, (0, 64), (L - go, 90)), (380, 820), amp=swell(L - go, .85)), -3), (L, chomp(1.45), 2), (L, thud(1.4, .10), 0), (L + .06, rocks(.4, 7, 200, 700), -9))
@skill
def reptile_tail(r, L, go): return mix(2.3, (0, hiss(go + .05, swell(go + .05, .9)), -5), (go, whoosh(L - go + .04, 700, 2400, top=.75, width=1.3) + bubbles(L - go + .04, 8, 300, 900) * .7, -2), (L, splash(.5, .7), -1), (L, thud(.8, .06), -5), (L + .05, hiss(1.2, curve(1.2, (0, 1), (1.2, 0), power=2), 4200), -5), (L + .05, bubbles(1.2, 22, 180, 650, lambda n: dsp.rng.beta(1, 1.6, n)), -2))
@skill
def reptile_ult(r, L, go): return mix(4.8, (0, lo(white(L + 1.), 130) * swell(L + 1., .55) * 3.4, 1), (0, hiss(L, swell(L, .8), 4300), -7), (go * .7, growl(1.7, ease(1.7, (0, 52), (.5, 84), (1.7, 44)), (420, 900), 1., swell(1.7, .35, 1.2, 1.5)), 4), (L, thud(2.2, .16), 4), (L, rocks(1.8, 54, 110, 1300), 1), (L, snap(.1, 300, 4200), 1), (L, take('VSCO 1 Percussion/varMetal/Gong', r'hit_ff\.')[:n_(3)], -6), (L + .1, whoosh(1.6, 600, 380, 140, .06, 2.6), 0))

# ---- everything else: name -> (seconds of echo wanted, function[, how many different ones])
def many(n): return lambda f: OTHER.__setitem__(f.__name__.replace('_', '-'), (f, n)) or f
OTHER = {}
@many(4)
def hit(i): return mix(.45, (0, thud(.62 + .06 * i, .05, .3), 0), (0, snap(.05, 900 + 150 * i, 5500), -4), (.004, whoosh(.2, 1500, 800, 350, .06, 1.8), -9))
@many(3)
def crit(i): return mix(.8, (0, thud(1.15 + .1 * i, .09), 2), (0, snap(.07, 700, 7000), 0), (.0, wood(210 + 25 * i, .3, 1), -3), (.01, whoosh(.45, 2400, 1200, 400, .05, 1.8), -4), (.02, bells(.6, [['D7'], ['A6'], ['F7']][i], .0, .10), -14))
@many(3)
def hurt(i): return mix(.4, (0, thump(.35, 260 - 20 * i, 95, .05, .035, .12), 0), (0, lo(snap(.05, 400, 2600), 2600), -5))
@many(1)
def block(i): return mix(.8, (0, wood(300, .3, .8), -3), (0, bells(.7, ['A5', 'E6'], .012, .14, 1.4), -6), (0, thud(.7, .05, .1), -5))
@many(1)
def shield(i): return mix(1.6, (0, whoosh(.5, 500, 1500, 800, .7, 1.6), -5), (.1, play('glass', ['A5'], 0, .7, .5, 1.2), -1), (.12, bells(1.2, ['D5', 'A5', 'D6'], .045, .3, .5), -4))
@many(1)
def heal(i): return mix(1.8, (0, bells(1.6, ['A5', 'D6', 'F6', 'A6'], .075, .32, .4), 0), (0, whoosh(.9, 1200, 2400, 1500, .5, 1.4), -14))
@many(1)
def boost(i): return mix(1.4, (0, tone(ease(.5, (0, hz('D4')), (.45, hz('D5')), (.5, hz('D5')))) * swell(.5, .85) * .3, -6), (0, whoosh(.55, 400, 2200, top=.85), -4), (.38, bells(1, ['D6', 'A6'], .06, .2, .7), -5))
@many(2)
def freeze(i): return mix(1.6, (0, crackle(.7, 700 * .5 ** (time(.7) / .16), 2600, 12000), 1), (0, whoosh(.6, 3800, 2600, 1500, .08, 1.3), -6), (.02, bells(1.3, [['D7', 'F7', 'A7'], ['A6', 'C7', 'F7']][i], .035, .16, 2.), -5), (.16, crackle(1.1, 60, 3000, 11000, curve(1.1, (0, 1), (1.1, 0))), -5))
@many(1)
def poison(i): return mix(1.5, (0, bubbles(1.2, 26, 160, 620, lambda n: dsp.rng.beta(1, 1.7, n)), 0), (0, hiss(1.1, swell(1.1, .15, 1, 2), 3600), -9), (.02, tone(ease(.5, (0, hz('F3')), (.5, hz('D3')))) * swell(.5, .2) * .4, -7))
@many(3)
def die(i): return mix(1.2, (0, thump(.4, 330 - 40 * i, 90, .06, .05, .1), -2), (.05, whoosh(.55, 900, 1500, 500, .15, 2.), -2), (.08, bubbles(.4, 6, 500, 1200, lambda n: dsp.rng.random(n)), -7), (.10, bells(.9, [['A5', 'F5', 'D5'], ['C6', 'A5', 'F5'], ['G5', 'F5', 'C5']][i], .055, .14, .8), -10))
@many(1)
def down(i): return mix(2.0, (0, thud(1.3, .09, .1), -1), (.02, whoosh(.5, 500, 300, 160, .1, 2), -5), (.05, play('kalimba', ['F4', 'D4', 'A3'], .13, 1, .55, 1.9), -2))
@many(1)
def rise(i): return mix(2.0, (0, whoosh(.7, 500, 1900, top=.7), -7), (.05, play('kalimba', ['D4', 'A4', 'D5'], .09, 1, .55, 1.9), -1), (.25, bells(1.2, ['A6', 'D7'], .07, .25, .5), -12))
@many(1)
def wave(i): return mix(2.6, (0, play('horn', ['D3', 'A3'], .16, .9, .75, 2.2), 0), (0, take('VSCO 1 Percussion/drums/other/ethnic/giant/mallet', '_ff_'), -4), (.16, take('VSCO 1 Percussion/drums/other/ethnic/giant/mallet', '_f_'), -7), (0, whoosh(.9, 300, 1100, 500, .5, 1.8), -9))
@many(1)
def clear(i): return mix(2.6, (0, play('harp', ['D4', 'F4', 'A4', 'D5', 'A5'], .06, 1.6, .6, 2.4), 0), (.28, play('glock', ['D6', 'A6'], .09, 1, .5, 2), -5), (0, whoosh(1.1, 500, 2200, 900, .5, 1.7), -8))
@many(1)
def warning(i): return mix(3.6, (0, take('VSCO 1 Percussion/varMetal/Gong', r'hit_ff\.')[:n_(3.4)], 0), (0, play('trombone', ['D2', 'D3', 'Eb3'], .0, 2.2, .85, 3), 0), (0, play('cello_trem', ['D3', 'Ab3'], .0, 2.4, .7, 3.2), -3), (0, thud(2.2, .15), 0), (1.1, thud(1.8, .13), -3))
@many(1)
def boss_land(i): return mix(2.8, (0, whoosh(.56, 2200, 900, 260, .95, 2.), -1), (.55, thud(2.4, .18), 5), (.55, rocks(1.4, 40, 120, 1200), 0), (.55, snap(.1, 300, 4000), 0), (.56, whoosh(1.4, 500, 360, 140, .07, 2.6), 0))
def beast_cry(sec, f, amp): x = growl(sec, f, (620, 1250), .55, amp); return x + band(tone(f * 2, shape='saw'), 700, 2600) * amp * .16
@many(1)
def howl(i): return reverb(mix(2.6, (0, beast_cry(2.2, ease(2.2, (0, 150), (.5, 292), (1.5, 280), (2.2, 170)), swell(2.2, .4, 1.2, 1.4)), 0), (1.05, lo(white(1.4), 150) * swell(1.4, .1) * 3, -2), (1.1, whoosh(1.3, 300, 900, 300, .15, 2.4), -4)), -9, 2.4, .8)
@many(1)
def rage(i): return mix(2.2, (0, growl(1.6, ease(1.6, (0, 70), (.35, 125), (1.6, 66)), (560, 1150), 1., swell(1.6, .25, 1., 1.6)), 2), (0, thud(1.6, .12), -1), (0, whoosh(1.1, 260, 800, 220, .25, 2.4), -5))
@many(1)
def call(i): return mix(2.0, (0, growl(.9, ease(.9, (0, 90), (.3, 140), (.9, 80)), amp=swell(.9, .35)), 0), (1.0, thud(1.4, .1), 0), (1., rocks(.7, 14, 150, 800), -4))
@many(1)
def boss_bite(i): return mix(1.9, (0, growl(1., ease(1., (0, 66), (1., 100)), amp=swell(1., .85)), -1), (1., chomp(1.7), 3), (1., thud(1.7, .12), 1))
@many(2)
def boss_swing(i): return mix(1.7, (.1, growl(.8, ease(.8, (0, 72), (.8, 96)), amp=swell(.8, .7)), -5), (.55, whoosh(.5, 220, 1000, 300, .75, 1.8), 1), (.9, thud(1.5, .1), 0), *[(.88 + .04 * k, slash(.2, 800, 2800), -3) for k in range(3)])
@many(3)
def swing(i): return mix(.7, (0, whoosh(.42, 260 + 60 * i, 1100 + 160 * i, 400, .7, 1.6), 0))
@many(2)
def spit(i): return mix(.9, (0, bubbles(.2, 4, 300, 700), -3), (.04, whoosh(.45, 600, 1500 + 300 * i, 500, .35, 1.4), 0), (.02, tone(ease(.14, (0, 380), (.14, 620 + 90 * i))) * swell(.14, .5) * .4, -4))
for k, n in enumerate(['D5', 'A5', 'D6']):
    OTHER[f'star-{k + 1}'] = ((lambda n, k: lambda i: mix(2.4, (0, thud(1.1 + .15 * k, .08, .2), -4), (0, play('chime', [n], 0, 1.4, .8, 2.2), 1), (0, play('glock', [n[0] + str(int(n[1]) + 1)], 0, 1, .7, 2), -3), (0, whoosh(.7, 2600, 1800, 900, .06, 1.6), -9), (.05, bells(1.2, [['A6'], ['D7', 'F#7'], ['D7', 'F#7', 'A7']][k], .06, .25, .7), -10)))(n, k), 1)
@many(1)
def stars(i): return mix(3.4, (0, play('harp', ['D4', 'F#4', 'A4', 'D5', 'F#5', 'A5', 'D6', 'F#6'], .05, 2, .7, 3.2), 0), (.35, bells(2.4, ['D7', 'A6', 'F#7', 'D7', 'A7'], .11, .5, .6), -8), (0, whoosh(1.6, 700, 2400, 900, .3, 2), -8))
@many(1)
def click(i): return mix(.35, (0, wood(620, .2, .8), 0), (0, play('kalimba', ['A4'], 0, .2, .5, .34), -3))
@many(1)
def main(i): return mix(1.6, (0, wood(420, .2, 1.), -2), (0, play('kalimba', ['D4', 'A4', 'D5'], .045, 1, .7, 1.5), 1), (.03, whoosh(.5, 600, 2000, top=.6), -12))
@many(1)
def hover(i): return mix(.2, (0, wood(980, .12, .5), 0))
@many(1)
def choose(i): return mix(.9, (0, wood(520, .2, .8), -3), (0, play('kalimba', ['D5'], 0, .5, .6, .85), 0))
@many(1)
def place(i): return mix(1.1, (0, thud(.8, .06, .15), -3), (0, play('kalimba', ['D4', 'A4'], .06, .7, .65, 1.05), 0), (0, leaves(.35, 500, swell(.35, .1)), -9))
@many(1)
def away(i): return mix(.8, (0, play('kalimba', ['A4', 'D4'], .06, .5, .5, .75), 0), (0, whoosh(.3, 1200, 700, 400, .3), -9))
@many(1)
def turn(i): return mix(1.4, (0, whoosh(1.0, 300, 1000, 350, .45, 1.8), 0), (.1, lo(white(.8), 160) * swell(.8, .5) * 2, -6), (.88, wood(260, .3, 1), -9))
@many(1)
def closed(i): return mix(2.4, (0, whoosh(.95, 260, 1300, 500, .8, 2.2), 0), (0, wind(.95, 5200, 1.3, swell(.95, .8)), -8), (.35, bells(1.8, ['D6', 'A5', 'F5', 'D5'], .10, .4, .5), -7), (.62, thump(.7, 120, 55, .12, .05, 0), -3))
@many(1)
def opened(i): return mix(2.6, (0, whoosh(1.3, 500, 1500, 400, .3, 2.2), 0), (0, wind(1.3, 5600, 1.2, swell(1.3, .3)), -8), (.05, bells(2.2, ['D5', 'A5', 'D6', 'F6', 'A6'], .08, .4, .5), -7))
@many(1)
def blow(i):
    """The boss breaks."""
    return mix(5, (0, thud(3., .24), 6), (0, bolt(3, 3.2), 2), (0, take('VSCO 1 Percussion/varMetal/Gong', 'hit_fff')[:n_(4.5)], -1), (0, take('VSCO 1 Percussion/varMetal/Cymbals/susp', 'softmall_ff')[:n_(4)], -6), (.05, rocks(2, 50, 110, 1100), -4), (.1, whoosh(2.6, 700, 420, 120, .05, 2.8), 2), (.3, bells(3, ['D7', 'A6', 'F6', 'D6', 'A5'], .16, .6, .7), -9))
@many(1)
def hail(i): return mix(4, (0, whoosh(1.6, 500, 1900, 800, .3, 2.2), -4), (0, play('chime', ['D5', 'A5', 'D6'], .09, 2.6, .6, 3.6), 0), (.1, bells(3, ['F#6', 'A6', 'D7', 'F#7', 'A7'], .13, .6, .6), -8))

# the last scene, beat by beat; the seconds are those of game/cine/finisher.gd
@many(1)
def cut_in(i): return mix(2.0, (0, whoosh(.55, 420, 3000, 800, .3, 1.5), 1), (0, slash(.3, 1200, 5200), -3), (.10, thud(2.2, .15, .4), 3), (.12, whoosh(1.4, 380, 260, 110, .06, 2.6), -4))
@many(1)
def glint(i): return mix(1.5, (0, crackle(.5, 500 * .5 ** (time(.5) / .1), 4000, 13000), -2), (0, bells(1.2, ['D7', 'A7'], .03, .22, .8), -5), (0, whoosh(.62, 320, 3400, 3000, .96, 1.5, 2.4, 1.), -1))
@many(1)
def stare(i):
    """The close look: it lands, then the air is drawn in until the rush at 1.3 s."""
    return mix(2.2, (0, thud(2.8, .2, .35), 4), (0, bolt(1.1, 2), -4), (.05, lo(white(1.28), 140) * swell(1.28, .92, 1.4, 6) * 3.4, 0), (.35, whoosh(.97, 240, 2900, 2600, .97, 1.8, 2.6, 1.), 0))
@many(1)
def rush(i): return mix(1.9, (0, thud(2.2, .14, .5), 2), (0, whoosh(1.1, 800, 4000, 420, .28, 1.9, 1.2, 2.2), 2), (0, whoosh(1.2, 160, 520, 130, .3, 2.6), 0), (0, crackle(.9, 380, 2200, 9000, swell(.9, .3)), -7))
@many(1)
def lost(i): return mix(3.2, (0, take('VSCO 1 Percussion/varMetal/Gong', r'hit_f\.')[:n_(3.1)], -5), (0, thud(2.4, .2, .05), 1), (.05, whoosh(2.2, 620, 300, 100, .07, 2.8), -1))

ROOM = {'hover': 0, 'click': -20, 'hit': -17, 'hurt': -17, 'swing': -16, 'spit': -16}      # how much echo; the island is open, so little for what comes often
def finish(name, x, loud):
    wet = ROOM.get(name, -11 if name.endswith('-ult') or name in ('blow', 'hail', 'stars', 'cut-in', 'stare', 'rush', 'lost') else -14); x = hi(x, 32)
    if wet: x = reverb(x, wet, 1.5 if wet > -12 else 1.1, .5 if wet < -15 else .9)
    m = max(loudness(np.pad(x[i:i + n_(.4)], ((0, max(0, n_(.4) - len(x[i:i + n_(.4)]))), (0, 0)))) for i in range(0, max(1, len(x) - n_(.1)), n_(.1))); x = limit(x * db(loud - m), -2)
    e = np.max(np.abs(x), 1); end = len(e) - int(np.argmax(e[::-1] > db(-58))); return fades(x[:min(len(x), end + n_(.05))], .001, .06)
def make(job):
    name, i = job; dsp.seed(zlib.crc32(f'{name}{i}'.encode()))
    if name in SK: cls, kind = name.split('-'); r = rule(cls, kind); x = SK[name](r, r['land'], r['land'] * .52); mark = r['land']
    else: x = OTHER[name][0](i); mark = {'boss-land': .55, 'howl': 1.1, 'call': 1., 'boss-bite': 1., 'boss-swing': .9, 'swing': .3, 'spit': .06, 'closed': .62}.get(name, 0.)
    x = finish(name, x, -15); n = OTHER[name][1] if name in OTHER else 1; f = name + (f'_{i + 1}' if n > 1 else ''); ogg(f'{OUT}/{f}.ogg', x, 2 if len(x) > n_(1) else 3)
    e = np.array([np.sqrt(np.mean(x[max(0, j - 300):j + 300] ** 2)) for j in range(0, len(x), 300)]); return name, mark, n, f, len(x) / R, peak(x), float(np.argmax(e) * 300 / R), os.path.getsize(f'{OUT}/{f}.ogg')
if __name__ == '__main__':
    import multiprocessing as mp
    from concurrent.futures import ProcessPoolExecutor
    OUT, index, *names = sys.argv[1:]; names = names or [*SK, *OTHER]; jobs = [(n, i) for n in names for i in range(OTHER[n][1] if n in OTHER else 1)]; I = json.load(open(index)) if os.path.exists(index) else {}; total = 0
    room(1.5); room(1.1); play('kalimba', ['D4'], 0); play('harp', ['D4'], 0)
    with ProcessPoolExecutor(8, mp.get_context('fork')) as P:
        for name, mark, n, f, sec, pk, top, size in P.map(make, jobs): I[name] = [round(mark, 3), n]; total += size; print(f'{f:15} {sec:5.2f} s  peak {pk:5.1f} dB  loudest at {top:.2f} (blow {mark:.2f})  {size // 1024} KB')
    json.dump({k: I[k] for k in sorted(I) if k in SK or k in OTHER}, open(index, 'w'), separators=(',', ':')); print(len(I), 'sounds', total // 1024, 'KB')
