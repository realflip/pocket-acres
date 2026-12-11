"""Tileable, light-grey textures for Pocket Acres buildings (tinted in the game by colour):
vertical wooden planks, roof shingles, and a stone/plaster speckle. All made here, no
outside art.  python tools/make_textures.py game/assets/textures"""
import sys, os, numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)
N = 256
rng = np.random.default_rng(3)


def tile_noise(scale, seed):
    """Smooth tileable noise: random grid, upscaled with wrap, blurred."""
    r = np.random.default_rng(seed)
    g = r.random((scale, scale))
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
    big = Image.new("L", (N * 3, N * 3))
    for i in range(3):
        for j in range(3):
            big.paste(img, (i * N, j * N))
    big = big.filter(ImageFilter.GaussianBlur(N / scale / 2.5))
    return np.asarray(big.crop((N, N, 2 * N, 2 * N))).astype(np.float32) / 255.0


def save(name, a):
    a = np.clip(a, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), "L").convert("RGB").save(os.path.join(OUT, name + ".png"))


# Planks: 8 vertical boards, dark gaps, wavy grain, a few knots, each board a bit different.
x = np.arange(N)[None, :].repeat(N, 0).astype(np.float32)
y = np.arange(N)[:, None].repeat(N, 1).astype(np.float32)
boards = 8
bw = N / boards
bi = np.floor(x / bw)
bx = (x % bw) / bw
shade = np.array([0.9 + 0.12 * rng.random() for _ in range(boards)])[bi.astype(int)]
n1 = tile_noise(8, 1)
grain = 0.5 + 0.5 * np.sin((x * 1.6 + n1 * 10 + bi * 13) * 0.45 + np.sin(y * 0.03 + bi) * 0.8)
plank = shade * (0.9 + 0.07 * grain) * (0.92 + 0.12 * tile_noise(32, 2))
gap = np.clip(1 - np.exp(-((bx - 0.0) ** 2) / 0.0012) - np.exp(-((bx - 1.0) ** 2) / 0.0012), 0, 1)
plank *= 0.55 + 0.45 * gap
plank *= 0.97 + 0.03 * np.clip(1 - bx * 4, 0, 1)  # light edge on one side
save("planks", plank)

# Shingles: rows of staggered tabs with a shadow under each row.
rows = 10
rh = N / rows
ri = np.floor(y / rh)
ry = (y % rh) / rh
tw = N / 8
tx = ((x + (ri % 2) * tw * 0.5) % tw) / tw
tab = np.array([0.86 + 0.16 * rng.random() for _ in range(rows * 16)])
tid = (ri * 16 + np.floor((x + (ri % 2) * tw * 0.5) / tw)).astype(int) % len(tab)
sh = tab[tid] * (0.92 + 0.1 * tile_noise(24, 4))
sh *= 0.6 + 0.4 * np.clip(ry * 3.0, 0, 1)  # shadow at the top of each row (under the row above)
sh *= 0.8 + 0.2 * np.clip(np.minimum(tx, 1 - tx) * 20, 0, 1)  # gaps between tabs
save("shingles", sh)

# Stone / plaster: soft blotches and speckle.
st = 0.82 + 0.12 * tile_noise(6, 5) + 0.08 * tile_noise(24, 6) + 0.05 * (rng.random((N, N)) - 0.5)
save("plaster", st)
print("ok")
