"""build-8a: icons for the new big-field crops and their seed packets (128 px, flat fill +
darker outline, like the existing ones). Packets: the wheat packet with its picture swapped."""
import math, sys, cairocffi as cairo
from PIL import Image

OUT = sys.argv[1]
REF = sys.argv[2]  # the folder with seed_wheat.png
LW = 5.0

def hexc(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def surf():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    return s, c

def fillstroke(c, fill, line, lw=LW):
    c.set_source_rgb(*hexc(fill)); c.fill_preserve()
    c.set_source_rgb(*hexc(line)); c.set_line_width(lw); c.stroke()

def ellipse(c, x, y, rx, ry, rot=0.0):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(rx, ry); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()

def stem(c, pts, col, w=6):
    c.move_to(*pts[0])
    if len(pts) == 4:
        c.curve_to(*pts[1], *pts[2], *pts[3])
    else:
        for p in pts[1:]: c.line_to(*p)
    c.set_source_rgb(*hexc(col)); c.set_line_width(w); c.stroke()

def leaf(c, x0, y0, x1, y1, bulge, fill="6cbf45", line="3f8a2c"):
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    dx, dy = x1 - x0, y1 - y0
    n = math.hypot(dx, dy); nx, ny = -dy / n * bulge, dx / n * bulge
    c.move_to(x0, y0); c.curve_to(mx + nx, my + ny, mx + nx, my + ny, x1, y1)
    c.curve_to(mx - nx, my - ny, mx - nx, my - ny, x0, y0); c.close_path()
    fillstroke(c, fill, line, 4)

def rice(c):
    # a stalk that arches over, grains hanging along the nodding head
    leaf(c, 56, 118, 24, 76, 9)
    stem(c, [(56, 124), (54, 70), (58, 26), (92, 30)], "7fae46", 6)
    def at(t):
        # the head: from the top of the arch down toward the right
        x = 70 + 34 * t; y = 26 + 70 * t * t
        return x, y
    for i in range(8):
        t = i / 7
        x, y = at(t)
        for sgn in (-1, 1):
            ellipse(c, x + sgn * 7, y + 4, 5.5, 9, 0.35 * sgn - 0.4)
            fillstroke(c, "f1dc8e", "b39a45", 3.5)
    stem(c, [(62, 26), (78, 28), (96, 50), (104, 96)], "b39a45", 3)

def barley(c):
    stem(c, [(64, 124), (64, 70)], "c98a2c", 6)
    for i in range(5):
        y = 70 - i * 11
        for sgn in (-1, 1):
            ellipse(c, 64 + sgn * 8, y, 7, 11, sgn * 0.45); fillstroke(c, "ecd27a", "b8892e", 4)
            c.move_to(64 + sgn * 11, y - 8); c.line_to(64 + sgn * 26, y - 34)
            c.set_source_rgb(*hexc("b8892e")); c.set_line_width(3); c.stroke()
    ellipse(c, 64, 18, 6, 10); fillstroke(c, "ecd27a", "b8892e", 4)

def oats(c):
    stem(c, [(64, 124), (64, 90), (62, 50), (64, 12)], "b5a160", 5)
    for i, (y, s) in enumerate([(24, -1), (38, 1), (50, -1), (62, 1), (74, -1), (30, 1), (56, -1)]):
        x0, y0 = 64, y
        x1, y1 = 64 + s * 22, y + 16
        c.move_to(x0, y0); c.line_to(x1, y1 - 6); c.set_source_rgb(*hexc("b5a160")); c.set_line_width(3); c.stroke()
        ellipse(c, x1, y1, 6, 10, s * 0.3); fillstroke(c, "f1e6b8", "a89356", 4)

def soy(c):
    leaf(c, 34, 108, 20, 60, 12)
    # a pod: three bumps
    c.move_to(36, 96)
    for i in range(3):
        cx = 50 + i * 18
        c.curve_to(cx - 12, 70 - i * 8, cx + 10, 68 - i * 8, cx + 8, 82 - i * 8)
    c.curve_to(108, 46, 112, 54, 104, 62)
    c.curve_to(80, 100, 52, 112, 36, 96); c.close_path()
    fillstroke(c, "9fd067", "4f8a2c")
    for i in range(3):
        ellipse(c, 54 + i * 18, 84 - i * 9, 7, 8); fillstroke(c, "c3e48d", "6aa344", 3)

def sunflower(c):
    stem(c, [(64, 124), (64, 90)], "4f9a30", 7)
    leaf(c, 64, 112, 26, 96, 9)
    for i in range(14):
        a = i * 2 * math.pi / 14
        ellipse(c, 64 + math.cos(a) * 30, 52 + math.sin(a) * 30, 9, 17, a + math.pi / 2)
        fillstroke(c, "f7c72c", "c98a1c", 4)
    c.arc(64, 52, 22, 0, 2 * math.pi); fillstroke(c, "6b4423", "4a2c14", 4)
    for i in range(9):
        a = i * 2.4; r = 4 + (i % 3) * 5
        c.arc(64 + math.cos(a) * r, 52 + math.sin(a) * r, 2.2, 0, 2 * math.pi)
        c.set_source_rgb(*hexc("8a5a30")); c.fill()

def canola(c):
    stem(c, [(64, 124), (64, 60)], "4f9a30", 6)
    stem(c, [(64, 90), (40, 64)], "4f9a30", 5)
    stem(c, [(64, 82), (90, 58)], "4f9a30", 5)
    leaf(c, 64, 116, 94, 98, 8)
    for (x, y, r) in [(64, 40, 17), (38, 56, 14), (92, 50, 14), (52, 26, 11), (78, 26, 11)]:
        for k in range(4):
            a = k * math.pi / 2 + 0.6
            ellipse(c, x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, r * 0.5, r * 0.36, a)
            fillstroke(c, "f7dc3a", "c9a21c", 3.5)
        c.arc(x, y, r * 0.2, 0, 2 * math.pi); c.set_source_rgb(*hexc("e0a81c")); c.fill()

DRAW = {"rice": rice, "barley": barley, "oats": oats, "soybeans": soy, "sunflower": sunflower, "canola": canola}
SEED = {"rice": "seed_rice", "barley": "seed_barley", "oats": "seed_oats", "soybeans": "seed_soy", "sunflower": "seed_sunflower", "canola": "seed_canola"}

bag = Image.open(REF + "/seed_wheat.png").convert("RGBA")
px = bag.load()
for x in range(44, 85):
    for y in range(48, 113):
        if px[x, y][3] > 0:
            px[x, y] = (231, 201, 143, 255)

for name, fn in DRAW.items():
    s, c = surf(); fn(c)
    path = "%s/%s.png" % (OUT, name)
    s.write_to_png(path)
    icon = Image.open(path).convert("RGBA").resize((54, 54), Image.LANCZOS)
    pk = bag.copy()
    pk.alpha_composite(icon, (37, 54))
    pk.save("%s/%s.png" % (OUT, SEED[name]))
print("ok")
