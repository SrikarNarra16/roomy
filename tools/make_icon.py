"""Draws Roomy's app icon (1024 x 1024 PNG) and the mark as an SVG.

The mark is the home screen's storage ring with the slice Roomy frees lifted out of it.
Same geometry as RoomyMark in ios/Roomy/Design/Components.swift.

    python3 tools/make_icon.py            # writes the app icon and docs/brand/roomy-mark*.svg
"""
import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STROKE, LIFT = 0.17, 0.06
RING, SLICE = (14, 262), (-72, -12)

# Background: the app's accent green, a touch lighter at the top.
BG_TOP, BG_BOTTOM = (16, 150, 118), (8, 112, 88)
RING_COLOUR, SLICE_COLOUR = (255, 255, 255), (176, 245, 222)


def arc_points(cx, cy, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def stroke_arc(draw, pts, width, colour):
    for x, y in pts:
        draw.ellipse([x - width / 2, y - width / 2, x + width / 2, y + width / 2], fill=colour)


def draw_mark(draw, ox, oy, side, ring, slice_):
    w = STROKE * side
    r = side / 2 - w / 2 - LIFT * side
    cx, cy = ox + side / 2, oy + side / 2
    stroke_arc(draw, arc_points(cx, cy, r, *RING, 600), w, ring)
    mid = math.radians(sum(SLICE) / 2)
    stroke_arc(draw, arc_points(cx + math.cos(mid) * LIFT * side, cy + math.sin(mid) * LIFT * side,
                                r, *SLICE, 200), w, slice_)


def icon(path, size=1024, scale=4):
    big = size * scale
    im = Image.new("RGB", (big, big))
    d = ImageDraw.Draw(im)
    for y in range(big):
        f = y / (big - 1)
        d.line([(0, y), (big, y)], fill=tuple(round(BG_TOP[i] + (BG_BOTTOM[i] - BG_TOP[i]) * f) for i in range(3)))
    side = big * 0.58
    draw_mark(d, (big - side) / 2, (big - side) / 2, side, RING_COLOUR, SLICE_COLOUR)
    im.resize((size, size), Image.LANCZOS).save(path)


def svg(ring, slice_):
    """The mark in a 100 x 100 box, as two round-capped arcs."""
    side, w = 100, STROKE * 100
    r = side / 2 - w / 2 - LIFT * side

    def arc(a0, a1, dx=0.0, dy=0.0):
        x0, y0 = 50 + dx + r * math.cos(math.radians(a0)), 50 + dy + r * math.sin(math.radians(a0))
        x1, y1 = 50 + dx + r * math.cos(math.radians(a1)), 50 + dy + r * math.sin(math.radians(a1))
        large = 1 if (a1 - a0) % 360 > 180 else 0
        return f"M{x0:.2f} {y0:.2f}A{r:.2f} {r:.2f} 0 {large} 1 {x1:.2f} {y1:.2f}"

    mid = math.radians(sum(SLICE) / 2)
    dx, dy = math.cos(mid) * LIFT * side, math.sin(mid) * LIFT * side
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" fill="none" '
            f'stroke-width="{w:.2f}" stroke-linecap="round">'
            f'<path d="{arc(*RING)}" stroke="{ring}"/>'
            f'<path d="{arc(*SLICE, dx, dy)}" stroke="{slice_}"/></svg>\n')


if __name__ == "__main__":
    icon(os.path.join(ROOT, "ios/Roomy/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))
    brand = os.path.join(ROOT, "docs/brand")
    os.makedirs(brand, exist_ok=True)
    for name, ring, slice_ in [("roomy-mark.svg", "#141414", "#0E9B7B"),
                               ("roomy-mark-dark.svg", "#F2F2EF", "#4FD6AE")]:
        with open(os.path.join(brand, name), "w") as f:
            f.write(svg(ring, slice_))
    print("ok")
