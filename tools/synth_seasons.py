"""build-9e: the seasonal soundtrack, written and played in code (ours to ship): spring, summer,
autumn, winter and night. Picked guitar, upright bass, brushes, and a lead that changes with the
season. Usage: python tools/synth_seasons.py OUT_DIR [name...]  (writes WAV; encode with
ffmpeg -i x.wav -c:a libvorbis -q:a 4 x.ogg)"""
import sys, os, zlib
import numpy as np
from scipy.signal import butter, sosfilt, lfilter, fftconvolve
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(5)
hz = lambda n: 440.0 * 2 ** ((n - 69) / 12)


def filt(x, f, kind="low", o=2):
    return sosfilt(butter(o, f, kind, fs=SR, output="sos"), x)


def adsr(n, a, r, hold=1.0):
    t = np.arange(n) / SR
    return np.minimum(1, t / a) * np.minimum(1, np.maximum(0, n / SR - t) / r) * hold


# ------------------------------------------------------------ instruments
_cache = {}


def guitar(n, d, vel=1.0, bright=2600, ring=0.9965):
    """A plucked string (Karplus-Strong), tuned to the fraction of a sample, through a small body."""
    key = (n, round(d, 2), bright, ring)
    if key not in _cache:
        P = SR / hz(n) - 1.0
        N = int(P); s = P - N
        m = int(SR * d)
        r = np.random.default_rng(zlib.crc32(str(key).encode()))
        ex = np.zeros(m); k = N + 2
        burst = filt(r.uniform(-1, 1, k + 200), bright)[200:]
        ex[:k] = burst - np.mean(burst)
        pick = max(1, int(k * 0.18)); ex[pick:k + pick] -= 0.7 * ex[:k].copy()[:min(k, m - pick)]
        lp = np.convolve([0.17, 0.66, 0.17], [1 - s, s])
        a = np.zeros(N + 4); a[0] = 1.0; a[N:N + 4] -= ring * lp
        y = lfilter([1.0], a, ex)
        body = y + 0.5 * filt(y, [90, 130], "band") * 2 + 0.35 * filt(y, [190, 260], "band") * 2
        y = filt(body, 60, "high") * adsr(m, 0.0015, 0.08)
        _cache[key] = y / (np.max(np.abs(y)) + 1e-9)
    return _cache[key] * vel


def banjo(n, d, vel=1.0):
    return guitar(n, d, vel, bright=5200, ring=0.985)


def upright(n, d, vel=1.0):
    t = np.arange(int(SR * d)) / SR
    f = hz(n)
    y = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) + 0.18 * np.sin(6 * np.pi * f * t) * np.exp(-t * 9)
    y += filt(rng.uniform(-1, 1, len(t)), 500) * np.exp(-t * 60) * 0.5
    return y * np.exp(-t * 2.1) * adsr(len(t), 0.006, 0.06) * vel


def brush(d=0.16, vel=1.0, tone=(2500, 8500)):
    t = np.arange(int(SR * d)) / SR
    return filt(rng.uniform(-1, 1, len(t)), tone, "band") * np.minimum(1, t / 0.012) * np.exp(-t * 26) * vel


def kick(vel=1.0):
    t = np.arange(int(SR * 0.22)) / SR
    return np.sin(2 * np.pi * (52 * t + 14 * (1 - np.exp(-t * 26)) / 2.6)) * np.exp(-t * 17) * vel


def _vib(f, t, rate, depth, delay):
    return 2 * np.pi * np.cumsum(f * (1 + depth * np.sin(2 * np.pi * rate * t) * np.clip((t - delay) / 0.25, 0, 1))) / SR


def whistle(n, d, vel=1.0):
    t = np.arange(int(SR * d)) / SR
    f = hz(n) * (1 - 0.035 * np.exp(-t * 32))
    ph = _vib(f, t, 5.3, 0.007, 0.18)
    y = np.sin(ph) + 0.09 * np.sin(2 * ph) + 0.03 * np.sin(3 * ph)
    air = filt(rng.uniform(-1, 1, len(t)), [hz(n) * 0.8, min(hz(n) * 2.6, 9000)], "band") * 0.07
    return (y + air) * adsr(len(t), 0.05, 0.1) * vel


def harmonica(n, d, vel=1.0):
    t = np.arange(int(SR * d)) / SR
    y = np.zeros(len(t))
    for det in (1.0, 1.0032):
        ph = _vib(hz(n) * det * (1 - 0.012 * np.exp(-t * 14)), t, 5.0, 0.004, 0.2)
        y += sum(np.sin(k * ph) * w for k, w in ((1, 1), (2, .62), (3, .5), (4, .22), (5, .2), (6, .08), (7, .07)))
    trem = 1 + 0.12 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - .2) / .3, 0, 1)
    return filt(y, 3200) * trem * adsr(len(t), 0.045, 0.09) * vel * 0.42


def fiddle(n, d, vel=1.0):
    t = np.arange(int(SR * d)) / SR
    ph = _vib(hz(n) * (1 - 0.018 * np.exp(-t * 18)), t, 5.6, 0.0065, 0.14)
    y = sum(np.sin(k * ph) / k ** 1.15 * (1.0 if k % 2 else 0.8) for k in range(1, 13))
    y = filt(y, 3400) + 0.5 * filt(y, [450, 620], "band") + 0.4 * filt(y, [1100, 1500], "band")
    y += filt(rng.uniform(-1, 1, len(t)), [2500, 6000], "band") * 0.025
    swell = 0.72 + 0.28 * np.sin(np.pi * np.clip(t / d, 0, 1))
    return y * swell * adsr(len(t), 0.07, 0.11) * vel * 0.55


def box(n, d, vel=1.0):
    t = np.arange(int(SR * max(d, 2.4))) / SR
    f = hz(n)
    y = np.sin(2 * np.pi * f * t) + 0.32 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t * 9) + 0.14 * np.sin(2 * np.pi * f * 9.1 * t) * np.exp(-t * 22)
    return y * np.minimum(1, t / 0.002) * np.exp(-t * 2.0) * adsr(len(t), 0.001, 0.2) * vel


def epiano(n, d, vel=1.0):
    t = np.arange(int(SR * max(d, 1.6))) / SR
    f = hz(n)
    y = np.sin(2 * np.pi * f * t + 0.9 * np.exp(-t * 3.2) * np.sin(2 * np.pi * f * t)) + 0.1 * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t * 16)
    return y * np.exp(-t * 1.15) * adsr(len(t), 0.005, 0.3) * vel


def pad(ns, d, vel=1.0):
    t = np.arange(int(SR * d)) / SR
    y = np.zeros(len(t))
    for n in ns:
        for det in (-.0028, .0031):
            ph = 2 * np.pi * hz(n) * (1 + det) * t + rng.uniform(0, 6.28)
            y += sum(np.sin(k * ph) / k ** 1.6 for k in range(1, 6))
    return filt(y, 1100) * adsr(len(t), 0.7, 0.8) * vel / len(ns)


# ------------------------------------------------------------ arranging
class Song:
    def __init__(self, bpm, beats, bars):
        self.b, self.beats, self.bars = 60 / bpm, beats, bars
        self.n = int(SR * self.b * beats * bars)
        self.buf = np.zeros((2, self.n + SR * 5)); self.rev = np.zeros_like(self.buf)

    def put(self, y, beat, g, pan=0.0, wet=0.25, human=0.006):
        i = max(0, int((beat * self.b + rng.normal(0, human)) * SR)) if beat > 0 else 0
        y = y[:self.buf.shape[1] - i]
        a = (pan + 1) * np.pi / 4
        for ch, w in ((0, np.cos(a)), (1, np.sin(a))):
            self.buf[ch, i:i + len(y)] += y * g * w
            self.rev[ch, i:i + len(y)] += y * g * w * wet

    def tune(self, notes, bar, inst, g, pan=0.0, wet=0.35, octave=0, legato=0.96):
        t = bar * self.beats
        for n, d in notes:
            if n:
                self.put(inst(n + octave, d * self.b * legato, 1 - 0.12 * (t % self.beats != 0)), t, g, pan, wet, 0.004)
            t += d

    def save(self, name, secs=1.9, warmth=9500):
        out = self.buf.copy()
        for ch in range(2):
            n = int(SR * secs); t = np.arange(n) / SR
            ir = filt(np.random.default_rng(40 + ch).normal(0, 1, n), 4800) * np.exp(-t * 6.9 / secs)
            ir[:int(.012 * SR)] *= 0.2
            out[ch] += fftconvolve(self.rev[ch], ir / np.sqrt(np.sum(ir ** 2)))[:out.shape[1]] * 0.75
        loop = out[:, :self.n].copy()             # wrap the ringing tail onto the start: no seam
        tail = out[:, self.n:]
        loop[:, :tail.shape[1]] += tail
        loop = np.stack([filt(filt(np.tile(c, 2), 32, "high"), warmth)[len(c):] for c in loop])
        rms = np.sqrt(np.mean(loop ** 2))
        loop = np.tanh(loop / rms * 0.115 * 1.1) / 1.1
        os.makedirs(OUT, exist_ok=True)
        wavfile.write("%s/%s.wav" % (OUT, name), SR, (np.clip(loop, -0.98, 0.98).T * 32767).astype(np.int16))
        print("%s %.1f s peak %.2f rms %.3f" % (name, self.n / SR, np.abs(loop).max(), np.sqrt(np.mean(loop ** 2))))


# chord -> (bass note, fifth in the bass, guitar notes low to high)
CH = {"G": (43, 38, (55, 59, 62, 67)), "C": (48, 43, (55, 60, 64, 67)), "D": (50, 45, (57, 62, 66, 69)), "Em": (40, 47, (55, 59, 64, 67)),
      "Am": (45, 40, (57, 60, 64, 69)), "F": (41, 48, (57, 60, 65, 69)), "A": (45, 40, (57, 61, 64, 69)), "Bm": (47, 42, (59, 62, 66, 71)),
      "Dm": (50, 45, (57, 62, 65, 69)), "Bb": (46, 41, (58, 62, 65, 70)), "Gm": (43, 38, (58, 62, 67, 70)), "E": (40, 47, (56, 59, 64, 68)),
      "Cmaj7": (48, 43, (55, 59, 64, 67)), "Fmaj7": (41, 48, (57, 60, 64, 69)), "Am7": (45, 40, (55, 60, 64, 67)), "G6": (43, 38, (55, 59, 64, 67)), "Dm7": (50, 45, (57, 60, 65, 69))}
_ = None


def pick(s, bar, ch, g=0.2, inst=guitar, pattern="travis", pan=-0.28):
    b0 = bar * s.beats
    lo, fi, nt = CH[ch]
    if pattern == "travis":
        for k, n in ((0, nt[0]), (1, nt[1]), (2, nt[0]), (3, nt[1])):
            s.put(inst(n - 0, 1.6 * s.b, 0.8), b0 + k, g * (1.0 if k % 2 == 0 else 0.7), pan)
        for k, n in ((0.5, nt[2]), (1.5, nt[3]), (2.5, nt[2]), (3.5, nt[3])):
            s.put(inst(n, 1.4 * s.b, 0.75), b0 + k + 0.03, g * 0.85, pan)
    elif pattern == "waltz":
        for k, n in ((0, nt[0]), (0.5, nt[2]), (1, nt[3]), (1.5, nt[2]), (2, nt[1]), (2.5, nt[2])):
            s.put(inst(n, 1.7 * s.b, 0.8), b0 + k, g * (1.0 if k == 0 else 0.72), pan)
    elif pattern == "roll":
        for k, i in enumerate((0, 2, 3, 1, 2, 3, 1, 3)):
            s.put(inst(nt[i], 0.8 * s.b, 0.8), b0 + k * 0.5 + (0.05 if k % 2 else 0), g * (1.0 if k in (0, 3, 6) else 0.7), pan)
    else:  # slow, let it ring
        for k, i in ((0, 0), (1, 2), (2, 3), (3, 1)):
            s.put(inst(nt[i], 3.2 * s.b, 0.8), b0 + k, g * (1.0 if k == 0 else 0.75), pan)


def low(s, bar, ch, g=0.3, waltz=False):
    lo, fi, nt = CH[ch]
    b0 = bar * s.beats
    s.put(upright(lo, 1.7 * s.b), b0, g, 0.0, 0.08)
    if not waltz:
        s.put(upright(fi, 1.5 * s.b), b0 + 2, g * 0.8, 0.0, 0.08)


def drums(s, bar, g=0.06, waltz=False, swing=0.04):
    b0 = bar * s.beats
    s.put(kick(), b0, g * 2.4, 0, 0.05)
    for k in range(s.beats * 2):
        back = (k == 2 or k == 4) if waltz else k in (2, 6)
        s.put(brush(0.2 if back else 0.12), b0 + k / 2 + (swing if k % 2 else 0), g * (1.0 if back else 0.4), 0.3, 0.2)


def spring():
    A = "G C G D G C D G".split(); B = "Em C G D Em C Am D".split()
    a = [(74, 1), (71, 1), (74, 1), (76, 1), (76, 1.5), (74, .5), (72, 1), (76, 1), (74, 1), (71, 1), (67, 1), (71, 1), (69, 3), (_, 1),
         (71, 1), (74, 1), (79, 1.5), (78, .5), (76, 1), (79, 1), (76, 1), (72, 1), (74, 1), (66, 1), (69, 1), (72, 1), (67, 3), (_, 1)]
    b = [(79, 1.5), (78, .5), (76, 1), (71, 1), (76, 2), (72, 1), (74, 1), (74, 1.5), (76, .5), (74, 1), (71, 1), (69, 3), (_, 1),
         (71, 1), (76, 1), (79, 1), (76, 1), (72, 1), (76, 1), (79, 2), (81, 1), (79, 1), (76, 1), (72, 1), (74, 3), (_, 1)]
    form = [("i", ["G", "C", "G", "D"], _), ("A", A, a), ("A", A, a), ("B", B, b), ("A", A, a), ("x", A, _), ("B", B, b), ("A", A, a)]
    s = Song(100, 4, sum(len(f[1]) for f in form)); bar = 0
    for i, (nm, cs, mel) in enumerate(form):
        for k, c in enumerate(cs):
            pick(s, bar + k, c); 
            if nm != "i" or k >= 2: low(s, bar + k, c, 0.24)
            if i >= 2: drums(s, bar + k, 0.045)
            if nm in "xB":
                for j, n in enumerate((3, 2, 1, 2)):
                    s.put(box(CH[c][2][n] + 12, 1.5), (bar + k) * 4 + j + 0.5, 0.035, 0.45, 0.5)
        if mel: s.tune(mel, bar, whistle, 0.13 if i != 4 else 0.12, 0.12, 0.45)
        if nm == "x":  # the guitar takes the tune once, an octave down
            s.tune(a, bar, lambda n, d, v: guitar(n, d + .5, v, 3400), 0.24, 0.2, 0.3, octave=-12)
        bar += len(cs)
    s.save("music_spring")


def summer():
    A = "C F C G C F G C".split(); B = "F C G Am F C D G".split()
    a = [(76, 1), (79, 1), (76, .5), (74, .5), (72, 1), (69, 1), (72, 1), (77, 1.5), (76, .5), (76, 1), (74, .5), (72, .5), (67, 1), (72, 1), (74, 3), (_, 1),
         (76, 1), (79, 1), (81, .5), (79, .5), (76, 1), (77, 1), (76, .5), (77, .5), (81, 1), (77, 1), (74, 1), (71, 1), (67, 1), (74, 1), (72, 3), (_, 1)]
    b = [(81, 1.5), (79, .5), (77, 1), (81, 1), (79, 2), (76, 1), (72, 1), (74, 1), (79, 1), (83, 1), (81, .5), (79, .5), (76, 3), (_, 1),
         (77, 1), (81, 1), (84, 1), (81, 1), (79, 1.5), (76, .5), (79, 2), (78, 1), (81, 1), (78, 1), (74, 1), (79, 3), (_, 1)]
    form = [("i", ["C", "F", "C", "G"], _), ("A", A, a), ("A", A, a), ("B", B, b), ("A", A, a), ("x", A, _), ("B", B, b), ("A", A, a)]
    s = Song(112, 4, sum(len(f[1]) for f in form)); bar = 0
    for i, (nm, cs, mel) in enumerate(form):
        for k, c in enumerate(cs):
            pick(s, bar + k, c, 0.17); low(s, bar + k, c, 0.25); drums(s, bar + k, 0.055, swing=0.07)
            if i >= 2: pick(s, bar + k, c, 0.075, banjo, "roll", 0.42)
        if mel: s.tune(mel, bar, harmonica, 0.105, 0.05, 0.4, octave=0)
        if nm == "x": s.tune(a, bar, lambda n, d, v: banjo(n, d + .4, v), 0.15, 0.25, 0.3)
        bar += len(cs)
    s.save("music_summer")


def autumn():
    A = "D G D A Bm G A D".split(); B = "G D Em A G D A D".split()
    a = [(78, 2), (76, 1), (74, 1), (71, 1), (74, 1), (69, 2), (74, 1), (76, 3), (78, 1.5), (79, .5), (78, 1), (74, 1), (79, 1), (83, 1), (81, 1), (79, 1), (76, 1), (74, 3)]
    b = [(83, 2), (81, 1), (78, 2), (74, 1), (76, 1), (79, 1), (83, 1), (81, 3), (79, 1), (83, 1), (79, 1), (78, 1), (81, 1), (78, 1), (76, 1.5), (78, .5), (73, 1), (74, 3)]
    form = [("i", ["D", "G", "D", "A"], _), ("A", A, a), ("A", A, a), ("B", B, b), ("A", A, a), ("x", A, _), ("B", B, b), ("B", B, b), ("A", A, a)]
    s = Song(98, 3, sum(len(f[1]) for f in form)); bar = 0
    for i, (nm, cs, mel) in enumerate(form):
        for k, c in enumerate(cs):
            pick(s, bar + k, c, 0.2, guitar, "waltz"); low(s, bar + k, c, 0.26, True)
            if i >= 2: drums(s, bar + k, 0.035, True, 0.0)
            if nm in "xB": s.put(pad([n for n in CH[c][2][:3]], 3.4 * s.b), (bar + k) * 3, 0.05, -0.1, 0.4)
        if mel: s.tune(mel, bar, fiddle, 0.088, 0.1, 0.45, octave=-12 if i == 1 else 0)
        if nm == "x": s.tune(a, bar, lambda n, d, v: guitar(n, d + .6, v, 3400), 0.24, 0.2, 0.3, octave=-12)
        bar += len(cs)
    s.save("music_autumn")


def winter():
    A = "F Dm Bb C F Am Bb F".split(); B = "Bb F Gm Dm Bb F C C".split()
    a = [(72, 1), (77, 1), (81, 1), (79, 1), (77, 2), (69, 1), (74, 1), (74, 1), (77, 1), (82, 1), (81, 1), (79, 3), (_, 1),
         (81, 1.5), (79, .5), (77, 1), (72, 1), (76, 2), (72, 2), (74, 1), (77, 1), (74, 1), (70, 1), (77, 3), (_, 1)]
    b = [(74, 1), (82, 1), (81, 1), (77, 1), (81, 2), (77, 2), (79, 1), (82, 1), (86, 1), (82, 1), (81, 3), (_, 1),
         (74, 1), (77, 1), (82, 1.5), (81, .5), (81, 1), (84, 1), (81, 1), (77, 1), (79, 1), (76, 1), (72, 1), (76, 1), (79, 3), (_, 1)]
    form = [("i", ["F", "Dm", "Bb", "C"], _), ("A", A, a), ("A", A, a), ("B", B, b), ("A", A, a), ("x", ["F", "Dm", "Bb", "C"], _), ("B", B, b), ("A", A, a)]
    s = Song(76, 4, sum(len(f[1]) for f in form)); bar = 0
    for i, (nm, cs, mel) in enumerate(form):
        for k, c in enumerate(cs):
            pick(s, bar + k, c, 0.17, guitar, "slow"); s.put(pad(CH[c][2], 4.5 * s.b), (bar + k) * 4, 0.075, 0, 0.5)
            s.put(upright(CH[c][0], 3.0 * s.b), (bar + k) * 4, 0.2, 0, 0.1)
            if i in (3, 4, 6): s.put(brush(0.3, 1, (5000, 11000)), (bar + k) * 4 + 2, 0.02, 0.4, 0.5)
        if mel:
            s.tune(mel, bar, box if i % 2 else epiano, 0.085 if i % 2 else 0.13, 0.12, 0.55)
            if i in (4, 7): s.tune(mel, bar, epiano, 0.07, -0.15, 0.45, octave=-12)
        bar += len(cs)
    s.save("music_winter", 2.6, 8500)


def night():
    A = "Cmaj7 Am7 Fmaj7 G6".split(); B = "Fmaj7 Em Dm7 G6".split()
    a = [(76, 2), (79, 1), (74, 1), (72, 3), (_, 1), (69, 1), (72, 1), (76, 2), (74, 3), (_, 1)]
    a2 = [(79, 2), (76, 1), (74, 1), (72, 2), (69, 2), (72, 1), (69, 1), (65, 2), (67, 3), (_, 1)]
    b = [(81, 2), (79, 1), (76, 1), (79, 3), (_, 1), (77, 1), (76, 1), (74, 1), (72, 1), (74, 3), (_, 1)]
    form = [(A, _), (A, a), (A, a2), (A, _), (B, b), (A, a2), (B, b), (A, a), (A, a2), (A, _)]
    s = Song(64, 4, sum(len(f[0]) for f in form)); bar = 0
    for i, (cs, mel) in enumerate(form):
        for k, c in enumerate(cs):
            pick(s, bar + k, c, 0.17, lambda n, d, v: guitar(n, d, v, 1700), "slow")
            s.put(pad(CH[c][2], 4.6 * s.b), (bar + k) * 4, 0.1, 0, 0.5); s.put(upright(CH[c][0], 3.4 * s.b), (bar + k) * 4, 0.19, 0, 0.1)
        if mel: s.tune(mel, bar, epiano, 0.12, 0.1, 0.6, octave=0 if i < 6 else -12)
        bar += len(cs)
    s.save("music_night2", 2.8, 7000)


SONGS = {"spring": spring, "summer": summer, "autumn": autumn, "winter": winter, "night": night}
for nm in sys.argv[2:] or SONGS:
    SONGS[nm]()
