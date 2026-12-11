"""Farm-market UI skin for Pocket Acres: wood frames, kraft seed-packet paper,
chalkboard tags, a striped awning and a postcard. Each is a small 9-patch PNG."""
import math, random, sys, os
import cairocffi as cairo

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=1.0):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def rrect(cr, x, y, w, h, r):
    cr.new_sub_path()
    cr.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    cr.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    cr.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    cr.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cr.close_path()


def surface(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    return s, cairo.Context(s)


def wood_fill(cr, x, y, w, h, base, seed, vertical=False):
    """Fill the current clip with planks of wood and a soft grain."""
    rnd = random.Random(seed)
    cr.set_source_rgba(*hexc(base))
    cr.rectangle(x, y, w, h)
    cr.fill()
    # grain: thin wavy darker/lighter lines
    n = int((w if vertical else h) / 3)
    for i in range(n):
        t = (i + rnd.random()) * 3
        dark = rnd.random() < 0.6
        cr.set_source_rgba(*(hexc("5e3418", 0.10 + rnd.random() * 0.10) if dark else hexc("ffe0b0", 0.08 + rnd.random() * 0.06)))
        cr.set_line_width(0.8 + rnd.random() * 0.9)
        amp = 0.6 + rnd.random() * 1.2
        ph = rnd.random() * 6.28
        if vertical:
            cr.move_to(x + t, y)
            for k in range(0, int(h) + 4, 4):
                cr.line_to(x + t + math.sin(k / 9 + ph) * amp, y + k)
        else:
            cr.move_to(x, y + t)
            for k in range(0, int(w) + 4, 4):
                cr.line_to(x + k, y + t + math.sin(k / 9 + ph) * amp)
        cr.stroke()


def nail(cr, x, y, r=2.6):
    cr.set_source_rgba(*hexc("4a2c14"))
    cr.arc(x, y, r, 0, 6.283)
    cr.fill()
    cr.set_source_rgba(*hexc("d9b48a", 0.9))
    cr.arc(x - r * 0.35, y - r * 0.35, r * 0.4, 0, 6.283)
    cr.fill()


def paper_fill(cr, x, y, w, h, base, seed, fibres=140):
    rnd = random.Random(seed)
    cr.set_source_rgba(*hexc(base))
    cr.rectangle(x, y, w, h)
    cr.fill()
    for i in range(fibres):
        px, py = x + rnd.random() * w, y + rnd.random() * h
        a = rnd.random() * 6.28
        l = 1 + rnd.random() * 3
        cr.set_source_rgba(*hexc("b08a5a", 0.05 + rnd.random() * 0.07))
        cr.set_line_width(0.6)
        cr.move_to(px, py)
        cr.line_to(px + math.cos(a) * l, py + math.sin(a) * l)
        cr.stroke()


def wood_panel(name, size, frame, radius, inner_r, seed):
    s, cr = surface(size, size)
    pad = 3  # room for the drop shadow
    W = size - pad * 2
    # drop shadow
    rrect(cr, pad, pad + 3, W, W - 3, radius)
    cr.set_source_rgba(*hexc("4a2c14", 0.55))
    cr.fill()
    # wood frame
    rrect(cr, pad, pad, W, W - 4, radius)
    cr.save()
    cr.clip()
    wood_fill(cr, 0, 0, size, size, "b07a46", seed)
    # bevel: light top-left, dark bottom-right
    g = cairo.LinearGradient(0, pad, 0, size)
    g.add_color_stop_rgba(0, *hexc("ffe3b8", 0.35))
    g.add_color_stop_rgba(0.12, *hexc("ffe3b8", 0.0))
    g.add_color_stop_rgba(0.88, *hexc("3a200c", 0.0))
    g.add_color_stop_rgba(1, *hexc("3a200c", 0.30))
    cr.set_source(g)
    cr.paint()
    cr.restore()
    rrect(cr, pad + 1, pad + 1, W - 2, W - 6, radius - 1)
    cr.set_source_rgba(*hexc("5a3218"))
    cr.set_line_width(2.4)
    cr.stroke()
    # paper inside
    ix, iy = pad + frame, pad + frame
    iw, ih = W - frame * 2, W - 4 - frame * 2
    rrect(cr, ix - 1.5, iy - 1.5, iw + 3, ih + 3, inner_r + 1.5)
    cr.set_source_rgba(*hexc("6b3d1c", 0.85))
    cr.fill()
    rrect(cr, ix, iy, iw, ih, inner_r)
    cr.save()
    cr.clip()
    paper_fill(cr, ix, iy, iw, ih, "fff5e1", seed + 1, int(iw * ih / 40))
    # inner shadow under the frame
    g = cairo.LinearGradient(0, iy, 0, iy + 10)
    g.add_color_stop_rgba(0, *hexc("8a5a36", 0.28))
    g.add_color_stop_rgba(1, *hexc("8a5a36", 0.0))
    cr.set_source(g)
    cr.rectangle(ix, iy, iw, 10)
    cr.fill()
    cr.restore()
    # corner nails
    c = frame * 0.5 + pad
    for nx, ny in [(c, c), (size - c, c), (c, size - c - 4), (size - c, size - c - 4)]:
        nail(cr, nx, ny, max(1.8, frame * 0.17))
    s.write_to_png(f"{OUT}/{name}.png")


def sign(name, w, h, seed):
    """A wooden plank sign for window titles."""
    s, cr = surface(w, h)
    rrect(cr, 2, 6, w - 4, h - 8, 12)
    cr.set_source_rgba(*hexc("3a200c", 0.5))
    cr.fill()
    rrect(cr, 2, 2, w - 4, h - 8, 12)
    cr.save()
    cr.clip()
    wood_fill(cr, 0, 0, w, h, "c48a50", seed)
    # two planks
    cr.set_source_rgba(*hexc("6b3d1c", 0.45))
    cr.set_line_width(1.6)
    cr.move_to(0, h / 2 - 1)
    cr.line_to(w, h / 2 - 1)
    cr.stroke()
    g = cairo.LinearGradient(0, 0, 0, h)
    g.add_color_stop_rgba(0, *hexc("ffe8c4", 0.35))
    g.add_color_stop_rgba(0.3, *hexc("ffe8c4", 0.0))
    g.add_color_stop_rgba(1, *hexc("3a200c", 0.25))
    cr.set_source(g)
    cr.paint()
    cr.restore()
    rrect(cr, 3, 3, w - 6, h - 10, 11)
    cr.set_source_rgba(*hexc("5a3218"))
    cr.set_line_width(2.6)
    cr.stroke()
    for nx in (16, w - 16):
        for ny in (16, h - 22):
            nail(cr, nx, ny, 2.8)
    s.write_to_png(f"{OUT}/{name}.png")


def kraft(name, w, h, seed, base="ecd3a4", stitch="9c7344"):
    """Seed-packet kraft paper with a stitched edge."""
    s, cr = surface(w, h)
    rrect(cr, 1, 3, w - 2, h - 4, 8)
    cr.set_source_rgba(*hexc("6b4326", 0.35))
    cr.fill()
    rrect(cr, 1, 1, w - 2, h - 4, 8)
    cr.save()
    cr.clip()
    paper_fill(cr, 0, 0, w, h, base, seed, int(w * h / 18))
    cr.restore()
    rrect(cr, 1.5, 1.5, w - 3, h - 5, 7.5)
    cr.set_source_rgba(*hexc("b08a5a"))
    cr.set_line_width(1.5)
    cr.stroke()
    cr.set_dash([4, 3])
    rrect(cr, 6, 6, w - 12, h - 14, 5)
    cr.set_source_rgba(*hexc(stitch, 0.8))
    cr.set_line_width(1.3)
    cr.stroke()
    cr.set_dash([])
    s.write_to_png(f"{OUT}/{name}.png")


def chalk(name, w, h, seed):
    s, cr = surface(w, h)
    rrect(cr, 1, 3, w - 2, h - 4, 7)
    cr.set_source_rgba(*hexc("3a200c", 0.45))
    cr.fill()
    rrect(cr, 1, 1, w - 2, h - 4, 7)
    cr.save()
    cr.clip()
    wood_fill(cr, 0, 0, w, h, "b07a46", seed)
    cr.restore()
    rrect(cr, 6, 6, w - 12, h - 14, 4)
    cr.save()
    cr.clip()
    cr.set_source_rgba(*hexc("37463c"))
    cr.paint()
    rnd = random.Random(seed)
    for i in range(int(w * h / 30)):  # chalk dust
        cr.set_source_rgba(1, 1, 1, rnd.random() * 0.06)
        cr.arc(rnd.random() * w, rnd.random() * h, rnd.random() * 1.6, 0, 6.283)
        cr.fill()
    cr.restore()
    rrect(cr, 1.5, 1.5, w - 3, h - 5, 6.5)
    cr.set_source_rgba(*hexc("5a3218"))
    cr.set_line_width(1.8)
    cr.stroke()
    s.write_to_png(f"{OUT}/{name}.png")


def awning(name, stripe=28, h=46):
    """One repeat of a red/cream striped awning with a scalloped edge (tiles sideways)."""
    w = stripe * 2
    s, cr = surface(w, h)
    body = h - 14
    for i, col in enumerate(["d9574a", "fff1d6"]):
        x = i * stripe
        cr.set_source_rgba(*hexc(col))
        cr.rectangle(x, 0, stripe, body)
        cr.fill()
        # scallop
        cr.arc(x + stripe / 2, body, stripe / 2, 0, math.pi)
        cr.fill()
    # fold shading
    for i in range(2):
        g = cairo.LinearGradient(i * stripe, 0, (i + 1) * stripe, 0)
        g.add_color_stop_rgba(0, 0, 0, 0, 0.0)
        g.add_color_stop_rgba(0.85, 0, 0, 0, 0.0)
        g.add_color_stop_rgba(1, *hexc("5a2010", 0.18))
        cr.set_source(g)
        cr.rectangle(i * stripe, 0, stripe, body + stripe / 2)
        cr.fill()
    g = cairo.LinearGradient(0, 0, 0, 10)
    g.add_color_stop_rgba(0, *hexc("5a2010", 0.35))
    g.add_color_stop_rgba(1, *hexc("5a2010", 0.0))
    cr.set_source(g)
    cr.rectangle(0, 0, w, 10)
    cr.fill()
    s.write_to_png(f"{OUT}/{name}.png")


def postcard(name, w, h, seed):
    s, cr = surface(w, h)
    rrect(cr, 2, 5, w - 4, h - 6, 6)
    cr.set_source_rgba(*hexc("4a2c14", 0.4))
    cr.fill()
    rrect(cr, 2, 2, w - 4, h - 6, 6)
    cr.save()
    cr.clip()
    paper_fill(cr, 0, 0, w, h, "fffaf0", seed, int(w * h / 30))
    # airmail border
    k = 0
    x = -8
    while x < w + h:
        cr.set_source_rgba(*hexc("d9574a" if k % 2 == 0 else "5b8fc7"))
        cr.move_to(x, 0)
        cr.line_to(x + 8, 0)
        cr.line_to(x + 8 - h, h)
        cr.line_to(x - h, h)
        cr.close_path()
        cr.fill()
        x += 8
        k += 1
    rrect(cr, 7, 7, w - 14, h - 16, 3)
    cr.set_source_rgba(*hexc("fffaf0"))
    cr.fill()
    cr.restore()
    # stamp, top right
    sx, sy, sw, sh = w - 40, 12, 26, 30
    cr.set_source_rgba(*hexc("f4e3bf"))
    cr.rectangle(sx, sy, sw, sh)
    cr.fill()
    cr.set_source_rgba(*hexc("7aa85a"))
    cr.rectangle(sx + 4, sy + 4, sw - 8, sh - 8)
    cr.fill()
    cr.set_source_rgba(*hexc("f2c14e"))
    cr.arc(sx + sw / 2, sy + sh / 2 - 2, 5, 0, 6.283)
    cr.fill()
    cr.set_source_rgba(*hexc("8a5a36", 0.6))
    cr.set_line_width(1.2)
    cr.arc(sx - 4, sy + sh / 2 + 4, 11, 0, 6.283)
    cr.stroke()
    s.write_to_png(f"{OUT}/{name}.png")


wood_panel("panel_wood", 128, 22, 24, 12, 3)
wood_panel("panel_wood_s", 72, 11, 14, 7, 5)
sign("sign", 192, 80, 7)
kraft("kraft", 72, 48, 9)
kraft("kraft_light", 72, 48, 11, base="f7e8c8", stitch="c09a66")
chalk("chalk", 64, 44, 13)
awning("awning")
postcard("postcard", 200, 120, 17)
print("ok")
