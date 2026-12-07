"""Two seamless cozy music loops (day + night) for Pocket Acres. Placeholder-quality but pleasant."""
import numpy as np, sys
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile

SR = 44100
rng = np.random.default_rng(11)

def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def midi(n): return 440.0 * 2 ** ((n - 69) / 12)

def mallet(f, d):
    n = int(SR * d); tt = np.arange(n) / SR
    y = np.sin(2*np.pi*f*tt) + 0.35*np.sin(2*np.pi*f*4.0*tt)*np.exp(-tt*18) + 0.15*np.sin(2*np.pi*f*2*tt)*np.exp(-tt*6)
    return y * np.minimum(1, tt/0.004) * np.exp(-tt*3.2)
def musicbox(f, d):
    n = int(SR * d); tt = np.arange(n) / SR
    y = np.sin(2*np.pi*f*tt) + 0.4*np.sin(2*np.pi*f*5.04*tt)*np.exp(-tt*10) + 0.2*np.sin(2*np.pi*f*2.0*tt)*np.exp(-tt*4)
    return y * np.minimum(1, tt/0.002) * np.exp(-tt*2.2)
def flute(f, d):
    n = int(SR * d); tt = np.arange(n) / SR
    vib = 1 + 0.006*np.sin(2*np.pi*5.2*tt) * np.minimum(1, tt/0.3)
    ph = 2*np.pi*np.cumsum(f*vib)/SR
    y = np.sin(ph) + 0.18*np.sin(2*ph) + 0.06*np.sin(3*ph)
    y += lp(rng.uniform(-1, 1, n), 3000) * 0.04
    a = np.minimum(1, tt/0.06) * np.minimum(1, np.maximum(0, (d - tt))/0.12)
    return y * a
def bass(f, d):
    n = int(SR * d); tt = np.arange(n) / SR
    y = np.sin(2*np.pi*f*tt) + 0.25*np.sin(2*np.pi*f*2*tt)
    return y * np.minimum(1, tt/0.01) * np.exp(-tt*1.6) * np.minimum(1, np.maximum(0, d-tt)/0.05)
def pad(freqs, d):
    n = int(SR * d); tt = np.arange(n) / SR; y = np.zeros(n)
    for f in freqs:
        for det in (-0.004, 0.0, 0.004):
            ph = 2*np.pi*f*(1+det)*tt + rng.uniform(0, 6.28)
            y += sum(np.sin(k*ph)/k for k in range(1, 7))
    y = lp(y, 900)
    a = np.minimum(1, tt/0.6) * np.minimum(1, np.maximum(0, d-tt)/0.6)
    return y * a / len(freqs)
def shaker(d):
    n = int(SR*d); tt = np.arange(n)/SR
    return hp(rng.uniform(-1, 1, n), 6000) * np.minimum(1, tt/0.005) * np.exp(-tt*45)

def place(buf, s, start, gain, pan=0.0):
    i = int(start * SR)
    if i >= buf.shape[1]: return
    s = s[:buf.shape[1]-i]
    buf[0, i:i+len(s)] += s * gain * (1 - pan) * 0.5 * 2 ** 0.5
    buf[1, i:i+len(s)] += s * gain * (1 + pan) * 0.5 * 2 ** 0.5

def reverb(buf, secs=2.2, wet=0.22):
    n = int(SR*secs); tt = np.arange(n)/SR
    out = np.zeros_like(buf)
    for ch in range(2):
        ir = rng.uniform(-1, 1, n) * np.exp(-tt*3.0/secs*2.3)
        ir = lp(ir, 5000); ir /= np.sqrt(np.sum(ir**2))
        out[ch] = fftconvolve(buf[ch], ir)[:buf.shape[1] + 0][:buf.shape[1]]
    return buf + out * wet

# Chords as (root midi, chord tones midi) in F major
F, Dm, Bb, C, Gm, Am, C7 = 53, 50, 46, 48, 43, 45, 48
CH = {
    'Fmaj7': (41, [53, 57, 60, 64]), 'Dm7': (38, [50, 53, 57, 60]), 'Bbmaj7': (46, [50, 53, 57, 58]),
    'Csus': (36, [48, 53, 55, 60]), 'C': (36, [48, 52, 55, 60]), 'Gm7': (43, [50, 53, 55, 58]),
    'Am7': (45, [48, 52, 55, 57]), 'Bb': (46, [50, 53, 58, 62]),
}
SCALE = [65, 67, 69, 72, 74, 77, 79, 81]  # F pentatonic-ish (F G A C D F G A)

def render(prog, bpm, kind, bars_mel, out):
    beat = 60 / bpm; bar = beat * 4
    total = len(prog) * bar
    tail = 3.0
    buf = np.zeros((2, int(SR * (total + tail))))
    # Melody: a 2-bar motif, varied per phrase (seeded = deterministic)
    motif_rhythm = [1.5, 0.5, 1, 1, 2, 1, 1]  # beats, sums to 8
    def phrase(seed, chord_tones):
        r = np.random.default_rng(seed)
        idx = r.integers(2, 6); notes = []
        for d in motif_rhythm:
            idx = int(np.clip(idx + r.choice([-2, -1, -1, 1, 1, 2, 0]), 0, len(SCALE)-1))
            notes.append((SCALE[idx], d))
        return notes
    for b, name in enumerate(prog):
        root, tones = CH[name]
        t0 = b * bar
        if kind == 'day':
            place(buf, bass(midi(root), beat*1.8), t0, 0.55)
            place(buf, bass(midi(root+7), beat*1.8), t0 + 2*beat, 0.4)
            arp = [0, 1, 2, 3, 2, 1, 2, 3]
            for k, a in enumerate(arp):
                sw = 0.04 * beat if k % 2 else 0.0
                place(buf, mallet(midi(tones[a] + 12), 1.2), t0 + k*beat/2 + sw, 0.16 + (0.05 if k == 0 else 0), pan=(-0.35 if k % 2 else 0.25))
            for k in range(8):
                place(buf, shaker(0.08), t0 + k*beat/2 + (0.04*beat if k % 2 else 0), 0.05 if k % 2 else 0.03, pan=0.4)
            place(buf, pad([midi(x) for x in tones], bar + 0.4), t0, 0.06)
        else:
            place(buf, bass(midi(root), bar), t0, 0.35)
            place(buf, pad([midi(x) for x in tones], bar + 0.6), t0, 0.09)
            for k, a in enumerate([0, 2, 3, 2]):
                place(buf, mallet(midi(tones[a] + 12), 2.0), t0 + k*beat, 0.09, pan=(-0.3 if k % 2 else 0.3))
    # melody over chosen bars, in 2-bar phrases
    for p, start_bar in enumerate(bars_mel):
        notes = phrase(100 + (p % 4) * 7 + (p // 4), None)
        t = start_bar * bar
        for n, d in notes:
            if kind == 'day':
                place(buf, flute(midi(n), d*beat*0.95), t, 0.17, pan=0.05)
            else:
                place(buf, musicbox(midi(n + 12), 2.5), t, 0.13, pan=-0.1)
            t += d * beat
    buf = reverb(buf, 2.6 if kind == 'night' else 2.0, 0.28 if kind == 'night' else 0.2)
    # Seamless loop: wrap the tail back onto the start.
    n = int(SR * total)
    loop = buf[:, :n].copy(); loop[:, :buf.shape[1]-n] += buf[:, n:]
    loop /= np.max(np.abs(loop)) / 0.7
    wavfile.write(out, SR, (loop.T * 32767).astype(np.int16))
    print(out, round(total, 1), "s")

day = ['Fmaj7', 'Dm7', 'Bbmaj7', 'Csus', 'Fmaj7', 'Dm7', 'Bbmaj7', 'C',
       'Gm7', 'Am7', 'Bbmaj7', 'C', 'Gm7', 'Am7', 'Bb', 'Csus'] * 2
render(day, 88, 'day', [2, 4, 6, 10, 12, 18, 20, 22, 26, 28], sys.argv[1] + "/music_day.wav")
night = ['Fmaj7', 'Dm7', 'Bbmaj7', 'Csus', 'Gm7', 'Am7', 'Bbmaj7', 'C'] * 2
render(night, 64, 'night', [2, 6, 10, 14], sys.argv[1] + "/music_night.wav")
