"""build-8l: icons for fishing, foraging and planting trees (flat fill + darker outline, 128 px,
like the other item icons). Usage: python make_fishing_icons.py <game folder>
Writes ui/icons/<id>.png for the rod, the sapling, a generic fish (the catch meter), every fish
in Game.FISH and every wild find in Game.FORAGE_ITEMS."""
import math, os, sys
import cairocffi as cairo

GAME = sys.argv[1]
OUT = os.path.join(GAME, "ui", "icons")
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=1.0):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (a,)


def new():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    return s, c


def fs(c, fill, line, lw=5):
    c.set_source_rgba(*hexc(fill)); c.fill_preserve()
    c.set_source_rgba(*hexc(line)); c.set_line_width(lw); c.stroke()


def ellipse(c, x, y, rx, ry, rot=0.0):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(rx, ry); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()


def dot(c, x, y, r, col):
    c.new_path(); c.arc(x, y, r, 0, 2 * math.pi); c.set_source_rgba(*hexc(col)); c.fill()


def fish(path, body, belly, line, fin=None, spots=None, long=1.0, stripes=None, whisk=False):
    s, c = new()
    L = 44 * min(long, 1.05)
    c.translate(6, 0)
    # tail
    c.new_path(); c.move_to(64 - L + 8, 64); c.line_to(64 - L - 16, 44); c.line_to(64 - L - 12, 64); c.line_to(64 - L - 16, 84); c.close_path()
    fs(c, fin or body, line, 4)
    # body
    c.new_path(); ellipse(c, 64, 64, L, 24)
    fs(c, body, line, 5)
    c.save(); ellipse(c, 64, 64, L, 24); c.clip()
    ellipse(c, 64, 80, L, 14); c.set_source_rgba(*hexc(belly)); c.fill()
    if stripes:
        for k in range(4):
            x = 44 + k * 14 * long
            c.new_path(); c.move_to(x, 42); c.line_to(x - 4, 74); c.set_line_width(5); c.set_source_rgba(*hexc(stripes)); c.stroke()
    if spots:
        for (x, y) in ((50, 56), (62, 52), (74, 58), (58, 66), (80, 50)):
            dot(c, x, y, 3, spots)
    c.restore()
    c.new_path(); ellipse(c, 64, 64, L, 24); c.set_source_rgba(*hexc(line)); c.set_line_width(5); c.stroke()
    # top fin
    c.new_path(); c.move_to(54, 42); c.line_to(66, 28); c.line_to(76, 42); c.close_path(); fs(c, fin or body, line, 4)
    # eye
    dot(c, 64 + L - 14, 58, 5, "fbfaf5"); dot(c, 64 + L - 13, 58, 2.6, "2a1e14")
    if whisk:
        c.new_path(); c.move_to(64 + L - 4, 66); c.curve_to(64 + L + 8, 70, 64 + L + 10, 80, 64 + L + 4, 88)
        c.move_to(64 + L - 6, 70); c.curve_to(64 + L + 2, 78, 64 + L, 88, 64 + L - 6, 94)
        c.set_source_rgba(*hexc(line)); c.set_line_width(3); c.stroke()
    s.write_to_png(path)


FISH = {
    "fish": dict(body="7aa6c4", belly="cfe3ee", line="3f6a86"),
    "sunfish": dict(body="e3a23a", belly="f6d48a", line="9a5e1e", spots="c65a2a", long=0.85),
    "carp": dict(body="b89a54", belly="e8d8a0", line="6e5a2a", long=1.05),
    "perch": dict(body="a8b84a", belly="eef0c0", line="5e6a22", stripes="4e5a1e", fin="e07a3a"),
    "bass": dict(body="5f8f4a", belly="dfe8c8", line="2f5226", long=1.1),
    "trout": dict(body="8aa0b0", belly="f2d8d8", line="4a5a68", spots="3a3a44", long=1.1),
    "catfish": dict(body="6e6258", belly="c8beb0", line="3a322c", long=1.15, whisk=True),
    "pike": dict(body="6a8a4a", belly="e0e8c0", line="34482a", spots="d8e0a8", long=1.25),
    "golden_carp": dict(body="f5c628", belly="fff0a0", line="b5821a", fin="f08a24", long=1.05),
}
for k, v in FISH.items():
    fish(os.path.join(OUT, k + ".png"), **v)


def rod(path):
    s, c = new()
    c.new_path(); c.move_to(22, 112); c.line_to(104, 18); c.set_source_rgba(*hexc("5a3a22")); c.set_line_width(9); c.stroke()
    c.new_path(); c.move_to(22, 112); c.line_to(104, 18); c.set_source_rgba(*hexc("b07a48")); c.set_line_width(5); c.stroke()
    c.new_path(); c.move_to(22, 112); c.line_to(40, 92); c.set_source_rgba(*hexc("3a2a22")); c.set_line_width(10); c.stroke()
    ellipse(c, 44, 96, 10, 10); fs(c, "d8d2c6", "6e6a62", 4)
    c.new_path(); c.move_to(104, 18); c.curve_to(112, 50, 108, 80, 100, 96)
    c.set_source_rgba(*hexc("f4efe6")); c.set_line_width(2.5); c.stroke()
    ellipse(c, 100, 100, 7, 7); fs(c, "d8402f", "8a2a1e", 3)
    s.write_to_png(path)


def sapling(path):
    s, c = new()
    c.new_path(); c.move_to(34, 100); c.line_to(94, 100); c.line_to(86, 118); c.line_to(42, 118); c.close_path(); fs(c, "8a5a36", "5a3a22", 4)
    c.new_path(); c.move_to(64, 100); c.line_to(64, 40); c.set_source_rgba(*hexc("7a5236")); c.set_line_width(7); c.stroke()
    for (x, y, rot) in ((48, 54, -0.6), (80, 50, 0.6), (58, 34, -0.2), (74, 70, 0.5), (52, 76, -0.5)):
        c.new_path(); ellipse(c, x, y, 16, 9, rot); fs(c, "6cbf45", "3f8a2c", 4)
    s.write_to_png(path)


def forage(name, path):
    s, c = new()
    if name in ("morel", "chanterelle"):
        cap = "8a6a44" if name == "morel" else "f0b030"
        line = "5a3a22" if name == "morel" else "a8721a"
        for (x, sc) in ((48, 0.85), (78, 1.0)):
            c.new_path(); c.rectangle(x - 7 * sc, 72, 14 * sc, 36 * sc); fs(c, "efe2c0", "a89878", 4)
            if name == "morel":
                ellipse(c, x, 62, 16 * sc, 26 * sc); fs(c, cap, line, 4)
                for k in range(3):
                    dot(c, x - 5 + k * 5, 56 + k * 7, 3, "5a3a22")
            else:
                c.new_path(); c.move_to(x - 24 * sc, 64); c.curve_to(x - 10, 40, x + 10, 40, x + 24 * sc, 64); c.close_path(); fs(c, cap, line, 4)
    elif name in ("dandelion", "wildflower"):
        cols = ["f5d22a"] if name == "dandelion" else ["e86a9a", "f5f0e8", "9a7ad8"]
        for k, (x, y) in enumerate(((44, 46), (64, 34), (84, 48))):
            c.new_path(); c.move_to(64, 116); c.line_to(x, y); c.set_source_rgba(*hexc("4f8f36")); c.set_line_width(5); c.stroke()
            col = cols[k % len(cols)]
            for p in range(8):
                a = p * math.pi / 4
                ellipse(c, x + math.cos(a) * 9, y + math.sin(a) * 9, 7, 7); fs(c, col, "a87a2a" if name == "dandelion" else "7a4a6a", 2.5)
            dot(c, x, y, 6, "e8a020")
    elif name in ("blackberry", "holly"):
        leaf = "3f7a2e" if name == "blackberry" else "2f6a2a"
        for (x, y, r) in ((40, 70, 0.5), (88, 70, -0.5), (64, 46, 0)):
            c.new_path(); ellipse(c, x, y, 24, 14, r); fs(c, leaf, "1e4a1a", 4)
        col = "3a1e3a" if name == "blackberry" else "d0302a"
        for (x, y) in ((54, 78), (68, 74), (62, 90), (76, 88), (48, 92)):
            ellipse(c, x, y, 9, 9); fs(c, col, "1a0e1a" if name == "blackberry" else "7a1a14", 3)
    elif name == "hazelnut":
        for (x, y) in ((48, 72), (78, 66), (64, 90)):
            ellipse(c, x, y, 17, 15); fs(c, "a8743c", "5a3a1a", 4)
            c.new_path(); c.move_to(x - 14, y - 6); c.curve_to(x - 4, y - 18, x + 4, y - 18, x + 14, y - 6); c.close_path(); fs(c, "6aa84a", "3f6a2a", 3)
    elif name == "pinecone":
        ellipse(c, 64, 70, 26, 40); fs(c, "8a5a36", "4a2e1a", 5)
        for row in range(6):
            for k in range(3):
                x = 48 + k * 16 + (row % 2) * 8 - 4
                y = 40 + row * 11
                c.new_path(); c.move_to(x - 6, y); c.line_to(x, y + 7); c.line_to(x + 6, y)
                c.set_source_rgba(*hexc("4a2e1a")); c.set_line_width(3); c.stroke()
    s.write_to_png(path)


rod(os.path.join(OUT, "rod.png"))
sapling(os.path.join(OUT, "sapling.png"))
for n in ["morel", "dandelion", "blackberry", "wildflower", "chanterelle", "hazelnut", "holly", "pinecone"]:
    forage(n, os.path.join(OUT, n + ".png"))
print("ok")
