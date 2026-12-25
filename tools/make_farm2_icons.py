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


# ---------------------------------------------------------------- build-9d
W, WD, WL = "c98f55", "7a4d26", "e2b27a"   # wood, its outline, its light
M, MD = "c3c9cf", "6b737b"                 # metal


def drop_shape(c, x, y, r, fill, line, lw=5):
    c.move_to(x, y - r * 1.7); c.curve_to(x + r * .5, y - r * .9, x + r, y - r * .3, x + r, y + r * .1)
    c.arc(x, y + r * .1, r, 0, math.pi); c.curve_to(x - r, y - r * .3, x - r * .5, y - r * .9, x, y - r * 1.7); c.close_path(); fs(c, fill, line, lw)


def apple_at(c, x, y, r, lw=5):
    c.move_to(x, y - r * .7); c.curve_to(x + r * .5, y - r * 1.15, x + r * 1.25, y - r * .7, x + r, y + r * .15)
    c.curve_to(x + r * .85, y + r * .9, x + r * .3, y + r * 1.15, x, y + r * .92)
    c.curve_to(x - r * .3, y + r * 1.15, x - r * .85, y + r * .9, x - r, y + r * .15)
    c.curve_to(x - r * 1.25, y - r * .7, x - r * .5, y - r * 1.15, x, y - r * .7); c.close_path(); fs(c, "e0483c", "8d2219", lw)


def leaf(c, x, y, s, fill="7cc24a", line="3f8a2c"):
    c.move_to(x, y); c.curve_to(x + s * .2, y - s * .8, x + s * .8, y - s * .8, x + s * 1.2, y - s * .6)
    c.curve_to(x + s, y, x + s * .5, y + s * .2, x, y); c.close_path(); fs(c, fill, line, 4)


def bottle(c, x, y, w, h, fill, line, cork="c98f55"):
    rr(c, x - 7, y - h - 26, 14, 14, 3, cork, WD, 4)
    c.move_to(x - 9, y - h - 14); c.line_to(x + 9, y - h - 14); c.line_to(x + 10, y - h)
    c.curve_to(x + w / 2, y - h + 10, x + w / 2, y - h + 16, x + w / 2, y - h + 26); c.line_to(x + w / 2, y - 6)
    c.curve_to(x + w / 2, y, x + w / 2 - 4, y, x + w / 2 - 8, y); c.line_to(x - w / 2 + 8, y)
    c.curve_to(x - w / 2, y, x - w / 2, y - 4, x - w / 2, y - 8); c.line_to(x - w / 2, y - h + 26)
    c.curve_to(x - w / 2, y - h + 14, x - 10, y - h + 10, x - 10, y - h); c.close_path(); fs(c, fill, line)


def churn(c):
    ln(c, [(26, 116), (48, 66)], WD, 13); ln(c, [(102, 116), (80, 66)], WD, 13)
    ln(c, [(26, 116), (48, 66)], W, 6); ln(c, [(102, 116), (80, 66)], W, 6)
    el(c, 64, 56, 46, 36, WL, WD)
    for x in (42, 64, 86):
        c.move_to(x, 22); c.curve_to(x + (x - 64) * .35, 40, x + (x - 64) * .35, 72, x, 90); c.set_source_rgb(*hexc(MD)); c.set_line_width(7); c.stroke()
    rr(c, 52, 12, 24, 13, 4, W, WD); ln(c, [(108, 56), (118, 56), (118, 34)], MD, 7); el(c, 118, 31, 6, 7, "d8453a", "8d2219", 4)


def oilpress(c):
    rr(c, 14, 104, 100, 16, 4, W, WD); rr(c, 20, 22, 14, 84, 3, WL, WD); rr(c, 94, 22, 14, 84, 3, WL, WD)
    rr(c, 14, 14, 100, 16, 4, W, WD); rr(c, 57, 4, 14, 56, 3, M, MD, 4)
    for y in (36, 45, 54):
        ln(c, [(55, y), (73, y - 4)], MD, 4)
    rr(c, 40, 58, 48, 12, 3, W, WD); rr(c, 42, 72, 44, 32, 4, WL, WD); ln(c, [(42, 88), (86, 88)], MD, 6)
    drop_shape(c, 64, 96, 9, "f4c53a", "a87716", 4)


def hive(c):
    for k in range(5):
        w = (50, 47, 41, 32, 18)[k]
        rr(c, 64 - w, 96 - k * 19, w * 2, 22, 10, "f0c052" if k % 2 == 0 else "e3a93a", "95661a")
    el(c, 64, 106, 12, 11, "5b3a12", "3b250a", 4)
    for x, y in ((106, 26), (18, 42)):
        el(c, x - 4, y - 8, 6, 8, "f4fbff", "7d93a3", 3, -.5); el(c, x + 5, y - 8, 6, 8, "f4fbff", "7d93a3", 3, .5)
        el(c, x, y, 11, 8, "f6cc3c", "4a3410", 4); ln(c, [(x - 2, y - 6), (x - 2, y + 6)], "4a3410", 4); ln(c, [(x + 4, y - 5), (x + 4, y + 5)], "4a3410", 3)


def ciderpress(c):
    rr(c, 20, 20, 12, 82, 3, WL, WD); rr(c, 96, 20, 12, 82, 3, WL, WD); rr(c, 14, 12, 100, 14, 4, W, WD)
    rr(c, 58, 4, 12, 40, 3, M, MD, 4)
    for x in (48, 64, 80):
        apple_at(c, x, 50, 10, 4)
    for k in range(6):
        rr(c, 36 + k * 9.4, 56, 8, 38, 2, WL, WD, 3)
    ln(c, [(35, 66), (93, 66)], MD, 6); ln(c, [(35, 85), (93, 85)], MD, 6)
    rr(c, 12, 96, 104, 14, 4, W, WD); drop_shape(c, 64, 118, 6, "e8a52c", "9a6412", 3)


def smokehouse(c):
    rr(c, 26, 56, 76, 60, 3, "9a6538", "54331a")
    for y in (70, 84, 98):
        ln(c, [(29, y), (99, y)], "7a4d26", 3)
    poly(c, [(14, 62), (64, 24), (114, 62), (106, 70), (64, 40), (22, 70)], "7a6a60", "4a3f38")
    rr(c, 50, 76, 28, 40, 3, WL, WD); rr(c, 82, 18, 14, 28, 2, M, MD, 4)
    for x, y, r in ((92, 10, 8), (104, 4, 6)):
        el(c, x, y, r, r * .8, "eef0f2", "a4abb2", 3)
    el(c, 60, 96, 13, 7, "f0a060", "9a4f1c", 3); poly(c, [(72, 96), (82, 89), (82, 103)], "f0a060", "9a4f1c", 3)


def oven(c):
    rr(c, 84, 6, 20, 50, 3, "c4604a", "7a2f20"); rr(c, 80, 4, 28, 10, 3, M, MD, 4)
    c.move_to(14, 92); c.curve_to(14, 18, 114, 18, 114, 92); c.close_path(); fs(c, "f3e7cd", "9c8052")
    rr(c, 8, 90, 112, 28, 4, "c4604a", "7a2f20")
    for x in (34, 62, 90):
        ln(c, [(x, 92), (x, 104)], "8f3a29", 3)
    ln(c, [(10, 104), (118, 104)], "8f3a29", 3)
    c.move_to(38, 91); c.curve_to(38, 48, 90, 48, 90, 91); c.close_path(); fs(c, "4b2b1d", "7a2f20", 7)
    drop_shape(c, 64, 82, 12, "f58a2c", "d5521c", 4); drop_shape(c, 64, 85, 6, "ffd75a", "f5a72c", 2)


def sawmill(c):
    el(c, 74, 62, 42, 42, M, MD)
    for k in range(16):
        a = k * math.pi / 8
        poly(c, [(74 + math.cos(a) * 41, 62 + math.sin(a) * 41), (74 + math.cos(a + .2) * 52, 62 + math.sin(a + .2) * 52), (74 + math.cos(a + .32) * 41, 62 + math.sin(a + .32) * 41)], M, MD, 4)
    el(c, 74, 62, 39, 39, M, M, 1); el(c, 74, 62, 10, 10, "d8453a", "8d2219", 4)
    rr(c, 4, 70, 120, 14, 3, W, WD); rr(c, 18, 84, 12, 36, 2, WL, WD); rr(c, 98, 84, 12, 36, 2, WL, WD)
    rr(c, 4, 46, 50, 25, 11, "8a5a36", "4e2f17"); el(c, 50, 58.5, 9, 12, WL, WD, 4); el(c, 50, 58.5, 3, 5, WL, "b98246", 3)


def loom(c):
    rr(c, 16, 12, 12, 108, 3, WL, WD); rr(c, 100, 12, 12, 108, 3, WL, WD)
    for x in range(36, 97, 10):
        ln(c, [(x, 24), (x, 60)], "d8d2c2", 3)
    for k, col in enumerate(("f6f0e4", "4b8abd", "f6f0e4", "d8453a", "f6f0e4")):
        rr(c, 32, 52 + k * 10, 64, 10, 1, col, "8a7a5c", 2)
    rr(c, 8, 12, 112, 13, 5, W, WD); rr(c, 8, 100, 112, 13, 5, W, WD); rr(c, 26, 42, 76, 10, 3, W, WD, 4)


def butter(c):
    el(c, 64, 96, 56, 16, "eef3f6", "8b9aa5")
    poly(c, [(20, 62), (86, 62), (86, 94), (20, 94)], "fbd85c", "b88a1e"); poly(c, [(20, 62), (42, 42), (108, 42), (86, 62)], "ffeb99", "b88a1e")
    poly(c, [(86, 62), (108, 42), (108, 76), (86, 94)], "eebf3c", "b88a1e"); ln(c, [(34, 64), (34, 92)], "d9ab34", 3); ln(c, [(48, 64), (48, 92)], "d9ab34", 3)


def oil(c):
    bottle(c, 64, 120, 54, 82, "f7cd47", "a87716"); rr(c, 44, 72, 40, 28, 4, "fff6e0", "c9a35a", 4)
    for k in range(8):
        el(c, 64 + math.cos(k * .785) * 8, 86 + math.sin(k * .785) * 8, 4, 4, "f4b52c", "f4b52c", 1)
    el(c, 64, 86, 6, 6, "7a4a1c", "7a4a1c", 1)


def honey(c):
    rr(c, 26, 38, 76, 82, 16, "f5ab2a", "9a6412"); rr(c, 24, 20, 80, 20, 6, "f6f0e4", "9c8052")
    rr(c, 38, 60, 52, 38, 5, "fff1cf", "c98f33", 4)
    for dx, dy in ((0, -7), (-8, 6), (8, 6)):
        c.new_sub_path()
        for k in range(6):
            a = math.pi / 6 + k * math.pi / 3
            c.line_to(64 + dx + math.cos(a) * 8, 79 + dy + math.sin(a) * 8)
        c.close_path(); fs(c, "f8c548", "b47a18", 3)


def cider(c):
    bottle(c, 50, 120, 50, 84, "d98a2b", "7d4711"); rr(c, 31, 74, 38, 26, 4, "fff6e0", "c9a35a", 4); apple_at(c, 50, 87, 8, 3)
    apple_at(c, 94, 98, 21); ln(c, [(94, 82), (97, 72)], "5a3a1c", 5); leaf(c, 97, 78, 14)


def planks(c):
    for k, (x, y) in enumerate(((8, 84), (16, 58), (4, 32))):
        rr(c, x, y, 108, 22, 3, WL if k % 2 else "d9a066", WD)
        ln(c, [(x + 14, y + 8), (x + 52, y + 8)], "b98246", 3); ln(c, [(x + 44, y + 15), (x + 92, y + 15)], "b98246", 3)


def cloth(c):
    rr(c, 14, 30, 78, 76, 10, "5f9bd0", "2c567a")
    for x in (30, 50, 70):
        ln(c, [(x, 33), (x, 103)], "f6f0e4", 6)
    c.move_to(92, 32); c.line_to(116, 40); c.line_to(116, 114); c.line_to(40, 114); c.line_to(30, 106); c.line_to(92, 106); c.close_path(); fs(c, "88b8e2", "2c567a")
    el(c, 92, 68, 11, 37, "f6f0e4", "2c567a"); el(c, 92, 68, 4, 16, "5f9bd0", "2c567a", 4)


def bread(c):
    c.move_to(12, 88); c.curve_to(6, 44, 44, 34, 64, 34); c.curve_to(96, 34, 122, 50, 116, 88)
    c.curve_to(112, 104, 18, 104, 12, 88); c.close_path(); fs(c, "dd9a4e", "87501c")
    for x in (36, 60, 84):
        c.move_to(x - 4, 48); c.curve_to(x + 12, 54, x + 12, 66, x + 6, 74); c.set_source_rgb(*hexc("f6d6a0")); c.set_line_width(8); c.stroke()


def apple_pie(c):
    c.move_to(12, 70); c.line_to(26, 106); c.line_to(102, 106); c.line_to(116, 70); c.close_path(); fs(c, M, MD)
    c.move_to(10, 70); c.curve_to(20, 34, 108, 34, 118, 70); c.close_path(); fs(c, "e8ac5c", "87501c")
    for x in (36, 56, 76):
        ln(c, [(x, 66), (x + 16, 50)], "b56a28", 5)
    for k in range(9):
        el(c, 14 + k * 12.5, 70, 7, 7, "f0be72", "87501c", 4)
    leaf(c, 60, 34, 16); apple_at(c, 56, 32, 12, 4)


def pastries(c):
    c.move_to(12, 92); c.curve_to(8, 44, 46, 26, 70, 30); c.curve_to(104, 34, 122, 66, 114, 94)
    c.curve_to(104, 100, 98, 88, 92, 78); c.curve_to(76, 62, 54, 64, 40, 80); c.curve_to(34, 94, 24, 102, 12, 92); c.close_path(); fs(c, "e5a350", "87501c")
    for (a, b) in (((34, 48), (44, 76)), ((58, 34), (60, 66)), ((84, 38), (78, 68)), ((104, 58), (94, 78))):
        ln(c, [a, b], "b56a28", 5)


def cake(c):
    el(c, 64, 104, 54, 13, "eef3f6", "8b9aa5"); rr(c, 24, 52, 80, 50, 6, "f6d9a4", "9c6b3a")
    ln(c, [(26, 78), (102, 78)], "e86a8a", 8)
    c.move_to(20, 58); c.curve_to(20, 30, 108, 30, 108, 58)
    for k in range(4):
        c.curve_to(106 - k * 22, 74, 90 - k * 22, 74, 86 - k * 22, 58)
    c.close_path(); fs(c, "fff6f0", "c79aa0")
    for x in (44, 64, 84):
        el(c, x, 34, 8, 9, "e0483c", "8d2219", 4)


def honey_cake(c):
    poly(c, [(12, 66), (78, 40), (116, 62), (116, 98), (50, 116), (12, 98)], "e0a04a", "87501c")
    poly(c, [(12, 66), (78, 40), (116, 62), (50, 84)], "f7bd42", "a86e18"); ln(c, [(50, 86), (50, 114)], "87501c", 4)
    ln(c, [(14, 82), (50, 100), (114, 80)], "f6d9a4", 6)
    c.move_to(34, 78); c.curve_to(34, 100, 44, 100, 44, 82); c.close_path(); fs(c, "f7bd42", "a86e18", 3)
    for x, y in ((56, 60), (78, 56), (66, 70)):
        el(c, x, y, 7, 4.5, "fff1cf", "b88a3c", 3, .5)


def apple(c):
    apple_at(c, 62, 74, 40); el(c, 44, 62, 7, 12, "f59a8e", "f59a8e", 1, .4); ln(c, [(62, 48), (68, 22)], "5a3a1c", 8); leaf(c, 67, 38, 28)


def fertilizer(c):
    c.move_to(28, 34); c.curve_to(16, 60, 18, 100, 26, 118); c.line_to(102, 118); c.curve_to(110, 100, 112, 60, 100, 34); c.close_path(); fs(c, "efe3c4", "94794a")
    poly(c, [(28, 34), (22, 14), (44, 20), (64, 12), (84, 20), (106, 14), (100, 34)], "f7eed6", "94794a"); ln(c, [(28, 34), (100, 34)], "b8453a", 7)
    ln(c, [(64, 102), (64, 74)], "3f8a2c", 6); leaf(c, 64, 82, 22); c.save(); c.translate(128, 0); c.scale(-1, 1); leaf(c, 64, 78, 20); c.restore()


def spreader(c):
    ln(c, [(10, 74), (40, 74)], MD, 8); poly(c, [(26, 22), (102, 22), (80, 70), (48, 70)], "f0c03c", "95661a")
    rr(c, 20, 14, 88, 13, 5, "ffd968", "95661a"); rr(c, 40, 70, 48, 10, 3, M, MD)
    el(c, 42, 98, 18, 18, "4a4540", "2a2623"); el(c, 42, 98, 7, 7, "f0c03c", "95661a", 3); el(c, 86, 98, 18, 18, "4a4540", "2a2623"); el(c, 86, 98, 7, 7, "f0c03c", "95661a", 3)
    for x, y in ((112, 78), (118, 92), (108, 98), (120, 108), (110, 114)):
        el(c, x, y, 3, 3, "f7f0da", "94794a", 2)


def pizza(c):
    poly(c, [(64, 120), (12, 34), (116, 34)], "f8d064", "a86e18"); c.move_to(8, 38); c.curve_to(30, 10, 98, 10, 120, 38)
    c.curve_to(96, 30, 32, 30, 8, 38); c.close_path(); fs(c, "dd9a4e", "87501c")
    for x, y, r in ((46, 50, 10), (80, 56, 10), (62, 84, 9)):
        el(c, x, y, r, r, "d8453a", "8d2219", 4)
    leaf(c, 58, 60, 11); leaf(c, 88, 42, 9)


def fried_potatoes(c):
    for k, (x, a) in enumerate(((36, -.22), (50, -.08), (64, .02), (78, .12), (92, .25), (56, .16), (74, -.14))):
        c.save(); c.translate(x, 60); c.rotate(a); rr(c, -6, -44 + (k % 3) * 6, 12, 60, 2, "f8d064", "b47a18", 4); c.restore()
    poly(c, [(22, 58), (106, 58), (96, 118), (32, 118)], "d8453a", "8d2219"); ln(c, [(45, 62), (50, 114)], "f6f0e4", 7); ln(c, [(83, 62), (78, 114)], "f6f0e4", 7)


def fish_dinner(c):
    el(c, 64, 78, 58, 36, "f4f7f9", "8b9aa5"); el(c, 64, 76, 44, 25, "e4ebef", "c4ced5", 3)
    el(c, 56, 72, 30, 14, "e08a48", "8a4a1c", 5, -.1); poly(c, [(82, 68), (102, 54), (102, 82)], "e08a48", "8a4a1c"); el(c, 38, 71, 3, 3, "4a2a10", "4a2a10", 1)
    el(c, 64, 95, 9, 7, "f8d064", "b47a18", 4); el(c, 84, 92, 8, 6, "f8d064", "b47a18", 4); leaf(c, 40, 96, 13)


SMOKED = ["sunfish", "carp", "perch", "bass", "trout", "catfish", "pike", "golden_carp"]


def smoked_icons():
    """The fresh fish icons, browned, with a curl of smoke."""
    from PIL import Image
    for f in SMOKED:
        im = Image.open("%s/%s.png" % (OUT, f)).convert("RGBA").resize((128, 128))
        px = im.load()
        for y in range(128):
            for x in range(128):
                r, g, b, a = px[x, y]
                if a:
                    l = (r * .3 + g * .59 + b * .11) / 255
                    t = tuple(int(255 * (lo + (hi - lo) * l)) for lo, hi in ((.28, .98), (.12, .72), (.05, .38)))
                    px[x, y] = tuple(int(o * .25 + n * .75) for o, n in zip((r, g, b), t)) + (a,)
        s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128); c = cairo.Context(s)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        for x0 in (44, 72):
            for col, w in (("8d979f", 10), ("eef1f3", 5)):
                c.move_to(x0, 40); c.curve_to(x0 - 12, 30, x0 + 14, 22, x0 + 2, 8); c.set_source_rgb(*hexc(col)); c.set_line_width(w); c.stroke()
        s.write_to_png("/tmp/_smoke.png")
        im.alpha_composite(Image.open("/tmp/_smoke.png").convert("RGBA"))
        im.save("%s/smoked_%s.png" % (OUT, f))


ICONS = {k: v for k, v in list(globals().items()) if callable(v) and k not in ("hexc", "fs", "poly", "rr", "el", "ln", "drop_shape", "apple_at", "leaf", "bottle", "smoked_icons")}
if __name__ == "__main__":
    want = sys.argv[2:] or list(ICONS)
    for n in want:
        s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128)
        c = cairo.Context(s)
        c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
        ICONS[n](c)
        s.write_to_png("%s/%s.png" % (OUT, n))
    if not sys.argv[2:]:
        smoked_icons()
