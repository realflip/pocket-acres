"""build-9a: the axe icon and the Pen tool icons (shape, gate, trough), drawn
like the other item icons (flat fill + darker outline, 128 px).
Usage: python make_farm_icons.py <game folder>"""
import math, os, sys
import cairocffi as cairo

OUT = os.path.join(sys.argv[1], "ui", "icons")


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


def rrect(c, x, y, w, h, r):
    c.new_path()
    for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        c.arc(cx, cy, r, math.radians(a), math.radians(a + 90))
    c.close_path()


def axe(name, steel, line, shine):
    s, c = new()
    c.translate(64, 64); c.rotate(math.radians(35)); c.scale(0.86, 0.86); c.translate(-58, -62)
    # handle, with a slight curve and a flared foot
    c.new_path(); c.move_to(58, 14); c.curve_to(56, 50, 52, 80, 56, 104); c.line_to(50, 118); c.line_to(73, 118)
    c.curve_to(70, 90, 70, 50, 70, 14); c.close_path()
    fs(c, "c98a4b", "8a5a36")
    # head: poll on the right, the blade flaring out to the left
    c.new_path(); c.move_to(80, 22); c.line_to(80, 48); c.line_to(54, 48); c.curve_to(42, 50, 32, 58, 24, 70)
    c.curve_to(10, 50, 10, 24, 24, 4); c.curve_to(32, 14, 42, 21, 54, 22); c.close_path()
    fs(c, "d2533f", "7f3027")
    # the bright steel edge
    c.new_path(); c.move_to(24, 4); c.curve_to(10, 24, 10, 50, 24, 70); c.line_to(34, 59); c.curve_to(27, 44, 27, 28, 34, 14); c.close_path()
    fs(c, steel, line, 4)
    c.new_path(); c.move_to(20, 22); c.curve_to(17, 32, 17, 42, 20, 52)
    c.set_source_rgba(*hexc(shine)); c.set_line_width(4); c.stroke()
    s.write_to_png(os.path.join(OUT, name + ".png"))


def rail(c, x, y, w, h):
    rrect(c, x, y, w, h, 4); fs(c, "c98a4b", "8a5a36", 4)


axe("axe", "c3cbd6", "5b6470", "ffffff")

# gate: two tall posts and a braced gate between them
s, c = new()
c.new_path(); c.save(); c.translate(64, 108); c.scale(56, 9); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
c.set_source_rgba(*hexc("bfe08a")); c.fill()
rail(c, 30, 46, 68, 11); rail(c, 30, 82, 68, 11)
c.new_path(); c.move_to(34, 88); c.line_to(94, 52); c.set_source_rgba(*hexc("8a5a36")); c.set_line_width(12); c.stroke()
c.new_path(); c.move_to(34, 88); c.line_to(94, 52); c.set_source_rgba(*hexc("dba468")); c.set_line_width(5); c.stroke()
rail(c, 16, 24, 15, 86); rail(c, 97, 24, 15, 86)
s.write_to_png(os.path.join(OUT, "gate.png"))

# trough: a wooden tub of water
s, c = new()
rail(c, 26, 84, 12, 24); rail(c, 90, 84, 12, 24)
c.new_path(); c.move_to(10, 50); c.line_to(118, 50); c.line_to(108, 92); c.line_to(20, 92); c.close_path(); fs(c, "c98a4b", "8a5a36")
c.new_path(); c.save(); c.translate(64, 50); c.scale(52, 11); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); fs(c, "6fc3e4", "8a5a36")
c.new_path(); c.move_to(40, 49); c.curve_to(48, 45, 54, 53, 62, 49); c.set_source_rgba(*hexc("d8f2fb")); c.set_line_width(4); c.stroke()
s.write_to_png(os.path.join(OUT, "trough.png"))

# shape: an L-shaped pen seen from above, with a plus where it can grow
s, c = new()
c.new_path(); c.move_to(18, 18); c.line_to(62, 18); c.line_to(62, 64); c.line_to(110, 64); c.line_to(110, 110); c.line_to(18, 110); c.close_path()
c.set_source_rgba(*hexc("bfe08a")); c.fill_preserve()
c.set_source_rgba(*hexc("8a5a36")); c.set_line_width(13); c.stroke_preserve()
c.set_source_rgba(*hexc("dba468")); c.set_line_width(6); c.stroke()
for (x0, y0, x1, y1) in ((92, 20, 92, 48), (78, 34, 106, 34)):
    c.new_path(); c.move_to(x0, y0); c.line_to(x1, y1); c.set_source_rgba(*hexc("5a9a3a")); c.set_line_width(9); c.stroke()
s.write_to_png(os.path.join(OUT, "pen_shape.png"))
