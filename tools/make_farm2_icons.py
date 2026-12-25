"""build-9b on: icons for the granary, plow, pipe and the later machines and goods (128 px, flat
fill + darker outline, like the other icons). Usage: python tools/make_farm2_icons.py game/ui/icons"""
import math, sys, cairocffi as cairo

OUT = sys.argv[1]


def hexc(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def fs(c, fill, line, lw=5):
    c.set_source_rgb(*hexc(fill)); c.fill_preserve()
    c.set_source_rgb(*hexc(line)); c.set_line_width(lw); c.stroke()


def poly(c, pts, fill, line, lw=5):
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path(); fs(c, fill, line, lw)


def rr(c, x, y, w, h, r, fill, line, lw=5):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    c.close_path(); fs(c, fill, line, lw)


def el(c, x, y, rx, ry, fill, line, lw=5, rot=0.0):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(rx, ry); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
    fs(c, fill, line, lw)


def ln(c, pts, col, w=5):
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.set_source_rgb(*hexc(col)); c.set_line_width(w); c.stroke()


def granary(c):
    for x in (34, 64, 94):
        rr(c, x - 7, 100, 14, 16, 3, "b3aca1", "6e675e", 4)
    rr(c, 22, 48, 84, 54, 4, "c4523f", "7d2c20")
    for x in (36, 50, 78, 92):
        ln(c, [(x, 52), (x, 99)], "a03d2d", 3)
    poly(c, [(12, 52), (64, 12), (116, 52), (108, 60), (64, 27), (20, 60)], "7a6a60", "4a3f38")
    el(c, 64, 74, 19, 19, "f6f0e4", "7d2c20", 4)
    ln(c, [(64, 90), (64, 60)], "b8892e", 4)
    for k in range(3):
        for s in (-1, 1):
            el(c, 64 + s * 5, 62 + k * 8, 3.4, 5.5, "f0cf62", "b8892e", 2, s * 0.5)


def plow(c):
    ln(c, [(12, 40), (104, 40)], "2c567a", 18); ln(c, [(12, 40), (104, 40)], "4b8abd", 10)
    ln(c, [(104, 40), (120, 30)], "2c567a", 12)
    for x in (26, 58, 90):
        ln(c, [(x, 40), (x + 4, 74)], "2c567a", 11); ln(c, [(x, 40), (x + 4, 74)], "4b8abd", 5)
        c.move_to(x - 8, 70); c.curve_to(x + 14, 68, x + 22, 84, x + 26, 102)
        c.curve_to(x + 8, 104, x - 6, 94, x - 8, 70); c.close_path(); fs(c, "ccd2d8", "6b737b", 4)
    c.move_to(6, 116)
    for k in range(6):
        c.curve_to(12 + k * 19, 98, 18 + k * 19, 98, 25 + k * 19, 114)
    c.line_to(120, 122); c.line_to(6, 122); c.close_path(); fs(c, "8a5a36", "55351d", 4)


def pipe(c):
    c.set_line_join(cairo.LINE_JOIN_MITER)
    ln(c, [(4, 86), (64, 86), (64, 34), (124, 34)], "2f6a99", 34)
    ln(c, [(4, 86), (64, 86), (64, 34), (124, 34)], "6fb7ea", 24)
    ln(c, [(4, 80), (58, 80), (58, 28), (124, 28)], "a9d8f6", 5)
    for x, y, w, h in ((30, 64, 12, 44), (86, 12, 12, 44)):
        rr(c, x, y, w, h, 4, "e3c26a", "927032", 4)
    c.move_to(98, 78); c.curve_to(112, 98, 116, 104, 116, 110); c.arc(98, 108, 18, 0, math.pi)
    c.curve_to(80, 104, 86, 96, 98, 78); c.close_path(); fs(c, "6fc0f2", "2f7fb8", 4)


ICONS = {k: v for k, v in list(globals().items()) if callable(v) and k not in ("hexc", "fs", "poly", "rr", "el", "ln")}
if __name__ == "__main__":
    want = sys.argv[2:] or list(ICONS)
    for n in want:
        s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128)
        c = cairo.Context(s)
        c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
        ICONS[n](c)
        s.write_to_png("%s/%s.png" % (OUT, n))
