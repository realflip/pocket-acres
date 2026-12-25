"""Procedural cozy sound effects for Pocket Acres. Writes 16-bit mono WAVs."""
import numpy as np, os, sys
from scipy.signal import butter, sosfilt
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "sfx"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, d=None, curve=4.0):
    x = np.linspace(0, 1, n)
    att = np.clip(x * (n / SR) / max(a, 1e-4), 0, 1)
    return att * np.exp(-curve * x)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def sine_sweep(f0, f1, d, curve=1.0):
    tt = t(d); f = f0 + (f1 - f0) * (tt / d) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def tone(f, d, harm=(1,), decay=6.0, a=0.003):
    tt = t(d); y = sum(w * np.sin(2 * np.pi * f * (i + 1) * tt) for i, w in enumerate(harm))
    return y * env(len(tt), a, curve=decay)
def bell(f, d, decay=5.0):
    tt = t(d)
    y = (np.sin(2*np.pi*f*tt) + 0.5*np.sin(2*np.pi*f*2.01*tt)*np.exp(-3*tt) + 0.25*np.sin(2*np.pi*f*3.0*tt)*np.exp(-6*tt))
    return y * env(len(tt), 0.002, curve=decay)
def mix(*parts):
    n = max(len(p[1]) + int(p[0] * SR) for p in parts)
    y = np.zeros(n)
    for off, s in parts:
        i = int(off * SR); y[i:i+len(s)] += s
    return y
def save(name, y, vol=0.8):
    y = y - np.mean(y)
    fade = min(len(y), int(0.01 * SR)); y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9) * vol
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (y * 32767).astype(np.int16))

# --- UI ---
save("click", mix((0, tone(880, 0.08, (1, 0.3), 30)), (0.012, tone(1320, 0.07, (1,), 35))), 0.5)
save("hover", tone(1500, 0.04, (1,), 40), 0.25)
save("open", mix((0, bell(660, 0.3, 8)), (0.06, bell(990, 0.35, 8))), 0.5)
save("close", mix((0, bell(880, 0.25, 9)), (0.06, bell(587, 0.3, 9))), 0.45)
save("error", mix((0, tone(220, 0.14, (1, 0.5, 0.25), 12)), (0.1, tone(185, 0.18, (1, 0.5, 0.25), 12))), 0.5)
save("select", tone(1046, 0.09, (1, 0.2), 25), 0.35)

# --- farming ---
thud = mix((0, lp(noise(0.25), 500) * env(int(SR*0.25), 0.002, curve=14)), (0, 0.8*sine_sweep(140, 60, 0.18)*env(int(SR*0.18), 0.001, curve=12)))
grit = bp(noise(0.2), 1500, 5000) * env(int(SR*0.2), 0.002, curve=18) * 0.35
save("till", mix((0, thud), (0.01, grit)), 0.8)

def drops(n, d, lo=900, hi=2200):
    parts = []
    for i in range(n):
        f = rng.uniform(lo, hi)
        parts.append((rng.uniform(0, d), sine_sweep(f, f * 1.8, 0.05, 2) * env(int(SR*0.05), 0.002, curve=10) * rng.uniform(0.3, 0.8)))
    return mix(*parts)
pour = bp(noise(0.7), 800, 4000) * np.minimum(1, np.linspace(0, 6, int(SR*0.7))) * np.exp(-np.linspace(0, 3, int(SR*0.7)))
save("water", mix((0, pour * 0.5), (0.05, drops(14, 0.5))), 0.6)
save("plant", mix((0, lp(noise(0.12), 900) * env(int(SR*0.12), 0.002, curve=14) * 0.6), (0.03, sine_sweep(500, 900, 0.09) * env(int(SR*0.09), 0.003, curve=8) * 0.6)), 0.55)
pop = sine_sweep(300, 900, 0.08, 0.5) * env(int(SR*0.08), 0.001, curve=9)
sparkle = mix(*[(0.05 + i*0.045, bell(1568 * 2**(i*4/12), 0.25, 10) * 0.35) for i in range(3)])
save("harvest", mix((0, pop), (0, lp(noise(0.08), 1200)*env(int(SR*0.08), 0.001, curve=12)*0.5), (0, sparkle)), 0.6)
save("pickup", mix((0, pop * 0.8), (0.03, bell(1318, 0.2, 12) * 0.4)), 0.5)

# --- money / progress ---
save("coin", mix((0, bell(1976, 0.35, 7)), (0.07, bell(2637, 0.5, 6))), 0.45)
fan = [523.25, 659.25, 783.99, 1046.5]
save("chores_done", mix(*[(i*0.09, bell(f, 0.8, 4) * (0.9 if i == 3 else 0.6)) for i, f in enumerate(fan)]), 0.55)
save("sleep", mix(*[(i*0.22, bell(f, 1.4, 3) * 0.6) for i, f in enumerate([783.99, 659.25, 523.25, 392.0])]), 0.45)
save("morning", mix(*[(i*0.14, bell(f, 1.2, 3.5) * 0.6) for i, f in enumerate([392.0, 523.25, 659.25, 783.99, 1046.5])]), 0.45)
save("tutorial", mix((0, bell(784, 0.5, 6)), (0.1, bell(1175, 0.6, 6))), 0.4)

# --- footsteps on grass/dirt (4 variations) ---
for i in range(4):
    d = 0.11
    y = lp(noise(d), rng.uniform(700, 1100)) * env(int(SR*d), 0.004, curve=16)
    y += bp(noise(d), 2000, 6000) * env(int(SR*d), 0.002, curve=30) * 0.15
    save(f"step{i}", y, 0.35)

# --- animals ---
def moo(d=1.1, f0=125):
    tt = t(d)
    f = f0 * (1 + 0.25 * np.sin(np.pi * tt / d) - 0.15 * tt / d)
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = sum(np.sin(k * ph) / k for k in range(1, 30))
    y = bp(saw, 250, 900, 2) + 0.4 * bp(saw, 900, 1600, 2)
    a = np.minimum(1, tt / 0.15) * np.minimum(1, (d - tt) / 0.35)
    open_ = 0.6 + 0.4 * np.sin(np.pi * np.minimum(1, tt / (d * 0.6)))
    return lp(y * a * open_, 2200)
save("moo", moo(), 0.6)
def cluck(f):
    d = 0.09; tt = t(d)
    ph = 2*np.pi*np.cumsum(f * (1 + 0.6*np.exp(-tt*40))) / SR
    y = np.sign(np.sin(ph)) * 0.3 + np.sin(ph)
    return bp(y, 600, 3000) * env(len(tt), 0.002, curve=8)
save("cluck", mix((0, cluck(520)), (0.13, cluck(560)), (0.24, cluck(480) * 0.8)), 0.45)
save("pet", mix(*[(i*0.07, bell(1046.5 * 2**(i*3/12), 0.35, 9) * 0.5) for i in range(4)]), 0.45)
save("eggs", mix((0, pop * 0.7), (0.09, pop * 0.6), (0.05, bell(1760, 0.3, 10) * 0.4)), 0.5)
save("milk", mix(*[(i*0.12, bp(noise(0.1), 2500, 7000) * env(int(SR*0.1), 0.002, curve=14) * 0.6) for i in range(3)]), 0.45)
hay = bp(noise(0.45), 1500, 8000) * (np.abs(np.sin(np.linspace(0, 9, int(SR*0.45)))) ** 2) * np.exp(-np.linspace(0, 2.5, int(SR*0.45)))
save("hay", hay, 0.45)
trough = bp(noise(1.0), 300, 2500) * np.minimum(1, np.linspace(0, 8, int(SR*1.0))) * np.exp(-np.linspace(0, 2.2, int(SR*1.0)))
save("trough", mix((0, trough * 0.7), (0.15, drops(10, 0.7, 500, 1300))), 0.55)

# --- vehicles / tools ---
def engine(d, f0, f1):
    tt = t(d)
    f = np.interp(tt, [0, 0.3*d, d], [f0*0.6, f0, f1])
    ph = 2*np.pi*np.cumsum(f)/SR
    y = sum(np.sin(k*ph)/k for k in range(1, 12)) * (1 + 0.3*np.sin(2*np.pi*7*tt))
    return lp(y, 600) * np.minimum(1, tt/0.2) * np.minimum(1, (d-tt)/0.8)
save("truck", mix((0, engine(2.6, 38, 55)), (0, bell(523, 0.25, 9) * 0.25), (0.12, bell(523, 0.25, 9) * 0.25)), 0.55)
squeak = sine_sweep(1800, 2300, 0.18) * env(int(SR*0.18), 0.02, curve=6) * 0.3
rattle = lp(noise(0.3), 1500) * (np.abs(np.sin(np.linspace(0, 20, int(SR*0.3))))) * env(int(SR*0.3), 0.01, curve=4) * 0.5
save("barrow", mix((0, rattle), (0.05, squeak)), 0.45)
save("door", mix((0, lp(noise(0.15), 400) * env(int(SR*0.15), 0.002, curve=12)), (0.02, sine_sweep(160, 120, 0.15) * env(int(SR*0.15), 0.002, curve=10))), 0.55)

# --- ambience: bird chirps (4 variations) ---
for i in range(4):
    notes = []
    base = rng.uniform(2800, 4200)
    for k in range(rng.integers(2, 5)):
        f0 = base * rng.uniform(0.85, 1.15)
        notes.append((k * rng.uniform(0.07, 0.12), sine_sweep(f0, f0 * rng.uniform(1.15, 1.5), 0.06, 0.6) * env(int(SR*0.06), 0.004, curve=5)))
    save(f"bird{i}", mix(*notes), 0.25)
# --- build-8c: a distant steam train (two whistle blasts over soft chuffs). Kept last so the
# random draws above (bird chirps) stay the same.
def whistle(d, bend=0.0):
    tt = t(d)
    y = np.zeros(len(tt))
    for f, w in ((392, 1.0), (494, 0.8), (587, 0.6)):
        fr = f * (1 + bend * np.minimum(1, tt / 0.15) - 0.015 * np.maximum(0, tt - d + 0.2) / 0.2)
        ph = 2 * np.pi * np.cumsum(fr) / SR
        y += w * (np.sin(ph) + 0.25 * np.sin(2 * ph))
    breath = bp(noise(d), 900, 3000) * 0.35
    shape = np.minimum(1, tt / 0.06) * np.minimum(1, (d - tt) / 0.12)
    return lp(y + breath, 2600) * shape
def chuffs(n, gap, d=0.16):
    return mix(*[(k * gap, bp(noise(d), 200, 1400) * env(int(SR * d), 0.01, curve=7) * (0.7 + 0.3 * (k % 2))) for k in range(n)])
train = mix((0, chuffs(14, 0.24) * 0.5), (0.25, whistle(0.55, 0.01)), (0.95, whistle(1.0, 0.01)))
save("train", lp(train, 3000), 0.5)
print("ok", len(os.listdir(OUT)))

# --- build-9e: more animal voices, hooves, the new machines. (After everything else, like the
# train, so the random draws above stay the same.)
def voice(f, d, formants, rough=0.0, att=0.05, rel=0.12):
    """A buzzy source through a few resonances: f = the pitch curve (Hz per sample)."""
    ph = 2 * np.pi * np.cumsum(f) / SR
    src = sum(np.sin(k * ph) / k ** 0.8 for k in range(1, 26)) + rough * noise(d)[:len(f)] * 2
    y = sum(g * bp(src, lo, hi) for lo, hi, g in formants)
    tt = np.arange(len(f)) / SR
    return y * np.minimum(1, tt / att) * np.minimum(1, np.maximum(0, d - tt) / rel)
def baa(d=0.85, f0=310):
    tt = t(d)
    wob = np.clip((tt - 0.1) / 0.1, 0, 1)
    f = f0 * (1.0 + 0.07 * np.sin(np.pi * tt / d) - 0.1 * tt / d + 0.035 * wob * np.sin(2 * np.pi * 8.5 * tt))
    y = voice(f, d, ((600, 1000, 1.0), (1500, 2100, 0.7), (2500, 3200, 0.25)), 0.12)
    return lp(y * (1 - 0.42 * wob * (0.5 + 0.5 * np.sin(2 * np.pi * 8.5 * tt))), 4200)
save("baa", baa(), 0.42)
def neigh(d=1.35):
    tt = t(d)
    f = np.interp(tt, [0, 0.12, 0.35, 0.9, d], [650, 1050, 980, 620, 380]) * (1 + 0.06 * np.sin(2 * np.pi * 11 * tt) * np.clip(tt / 0.2, 0, 1))
    y = voice(f, d, ((700, 1300, 1.0), (1700, 2700, 0.6)), 0.18, 0.05, 0.25)
    y *= 1 - 0.4 * (0.5 + 0.5 * np.sin(2 * np.pi * 11 * tt))
    snort = bp(noise(0.4), 250, 1500) * env(int(SR * 0.4), 0.02, curve=5) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t(0.4)))
    return lp(mix((0, y / np.max(np.abs(y))), (1.3, snort * 0.7)), 4000)
save("neigh", neigh(), 0.4)
def quack(f0, d=0.17):
    tt = t(d)
    f = f0 * (1.12 - 0.3 * tt / d)
    return voice(f, d, ((900, 1500, 1.0), (2000, 2900, 0.6)), 0.25, 0.012, 0.06)
save("quack", mix((0, quack(255)), (0.23, quack(240) * 0.9), (0.44, quack(225) * 0.7)), 0.4)
for i in range(2):   # hooves on grass
    d = 0.12
    y = mix((0, lp(noise(d), 700 + i * 120) * env(int(SR * d), 0.001, curve=13)), (0, sine_sweep(190 - i * 25, 85, 0.07) * env(int(SR * 0.07), 0.001, curve=9) * 0.7))
    save(f"hoof{i}", mix((0, y), (0.085, y * 0.6)), 0.4)
wood = lambda f: tone(f, 0.1, (1, 0.4, 0.2), 20) + lp(noise(0.1), 1800) * env(int(SR * 0.1), 0.001, curve=22) * 0.6
save("machine", mix((0, wood(210)), (0.12, bp(noise(0.5), 500, 2200) * np.abs(np.sin(np.linspace(0, 14, int(SR * 0.5)))) ** 3 * 0.5), (0.2, wood(170) * 0.6), (0.42, wood(190) * 0.6), (0.66, wood(240) * 0.8)), 0.45)
d = 0.9; tt = t(d)
saw_n = bp(noise(d), 1800, 6500) * (0.55 + 0.45 * np.sin(2 * np.pi * 5.5 * tt)) + 0.35 * sum(np.sin(2 * np.pi * 620 * k * tt * (1 + 0.02 * np.sin(2 * np.pi * 5.5 * tt))) / k for k in range(1, 5))
save("saw", saw_n * np.minimum(1, tt / 0.08) * np.minimum(1, (d - tt) / 0.25), 0.3)
d = 1.4; tt = t(d)
buzz = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.03 * np.sin(2 * np.pi * r * tt + r))) / SR) * w for f, r, w in ((215, 3.1, 1), (228, 2.3, .8), (430, 3.7, .5), (652, 2.9, .25)))
save("bees", lp(buzz, 1800) * np.sin(np.pi * tt / d) ** 1.5, 0.22)
save("fire", mix((0, lp(noise(0.9), 500) * np.sin(np.pi * np.linspace(0, 1, int(SR * 0.9))) * 0.5), *[(rng.uniform(0.05, 0.8), bp(noise(0.03), 1500, 6000) * env(int(SR * 0.03), 0.001, curve=9) * rng.uniform(0.4, 1)) for _ in range(12)]), 0.35)
