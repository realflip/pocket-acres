"""build-8d: calm world labels. Paper speech bubbles for the little signs over buildings
(round: icon only; pill: icon + a short number), one per tone, plus the duck pond icon.
Usage: python make_bubbles.py <game folder>
Writes ui/skin/bubble_<shape>_<tone>.png and ui/icons/pond.png (flat fill + darker outline)."""
import math, os, sys
import cairocffi as cairo

GAME = sys.argv[1]
TONES = {"plain": "8a5a36", "ready": "3f8f2e", "warn": "d98a2b", "alert": "c8423a"}
FILL = "fff7e8"


def hexc(h, a=1.0):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (a,)


def bubble_path(c, x0, y0, x1, y1, r, tail_x, tail_h):
    # A rounded box with a little tail under it, pointing down at the building.
    c.new_path()
    c.arc(x1 - r, y0 + r, r, -math.pi / 2, 0)
    c.arc(x1 - r, y1 - r, r, 0, math.pi / 2)
    c.line_to(tail_x + 13, y1)
    c.line_to(tail_x, y1 + tail_h)
    c.line_to(tail_x - 13, y1)
    c.arc(x0 + r, y1 - r, r, math.pi / 2, math.pi)
    c.arc(x0 + r, y0 + r, r, math.pi, 1.5 * math.pi)
    c.close_path()


def bubble(w, tone, path):
    h = 148
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    x0, y0, x1, y1 = 8, 6, w - 8, 120
    r = (y1 - y0) / 2
    # soft shadow
    c.save(); c.translate(0, 5)
    bubble_path(c, x0, y0, x1, y1, r, w / 2, 20)
    c.set_source_rgba(*hexc("3a2614", 0.28)); c.fill()
    c.restore()
    bubble_path(c, x0, y0, x1, y1, r, w / 2, 20)
    c.set_source_rgba(*hexc(FILL)); c.fill_preserve()
    c.set_source_rgba(*hexc(TONES[tone])); c.set_line_width(8); c.stroke()
    s.write_to_png(path)


def pond_icon(path):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 128, 128)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)

    def ellipse(x, y, rx, ry):
        c.save(); c.translate(x, y); c.scale(rx, ry); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()

    def fs(fill, line, lw=5):
        c.set_source_rgba(*hexc(fill)); c.fill_preserve()
        c.set_source_rgba(*hexc(line)); c.set_line_width(lw); c.stroke()

    ellipse(64, 84, 56, 32); fs("a39b90", "6f685f")   # stone rim
    ellipse(64, 84, 46, 24); fs("6fb6d0", "3f7f99", 4)  # water
    c.new_path(); c.move_to(40, 82); c.line_to(56, 82); c.move_to(70, 92); c.line_to(90, 92)
    c.set_source_rgba(*hexc("bfe3ef")); c.set_line_width(4); c.stroke()
    ellipse(94, 76, 9, 5); fs("6cbf45", "3f8a2c", 3)  # lily pad
    for x, top in ((20, 30), (28, 40), (14, 44)):       # reeds
        c.new_path(); c.move_to(x, 84); c.line_to(x + 2, top)
        c.set_source_rgba(*hexc("5a8f2e")); c.set_line_width(5); c.stroke()
        ellipse(x + 2, top + 8, 4, 9); fs("8a5a36", "5a3a22", 2.5)
    # a little white duck on the water
    ellipse(66, 78, 15, 9); fs("fbfaf5", "5a3a22", 4)
    ellipse(78, 64, 7, 7); fs("fbfaf5", "5a3a22", 4)
    c.new_path(); c.move_to(84, 63); c.line_to(93, 65); c.line_to(84, 68); c.close_path(); fs("f2a33a", "b86a1e", 2.5)
    c.new_path(); c.arc(79, 62, 1.6, 0, 2 * math.pi); c.set_source_rgba(*hexc("2a1e14")); c.fill()
    s.write_to_png(path)


for d in ("skin", "icons"):
    os.makedirs(os.path.join(GAME, "ui", d), exist_ok=True)
for tone in TONES:
    bubble(136, tone, os.path.join(GAME, "ui", "skin", "bubble_round_%s.png" % tone))
    bubble(236, tone, os.path.join(GAME, "ui", "skin", "bubble_pill_%s.png" % tone))
    # build-8i: wider pills, so longer text ("Ready", "12/14", "\u00d710") fits inside (WorldBubble.PILL_WIDTHS)
    for w in (300, 370, 450, 540):
        bubble(w, tone, os.path.join(GAME, "ui", "skin", "bubble_pill%d_%s.png" % (w, tone)))
pond_icon(os.path.join(GAME, "ui", "icons", "pond.png"))
print("ok")
