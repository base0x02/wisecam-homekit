#!/usr/bin/env python3
"""Draw the wordmark as the logo that can be shown on the video.

  make_osd.py <wordmark.svg> <images folder>

White letters with a dark edge, like the time, so that they can be read on any
picture by day and night. The video programs want raw BGRA pixels, and have the
name and size of the small one built in, so both keep Thingino's file names.
The wordmark must be outlines: paths with only M, L and Z.
"""
import re, sys
from pathlib import Path

FINE = 8  # samples per pixel, each way


def shapes(svg):
    out = []
    for d in re.findall(r'<path[^>]*\sd="([^"]*)"', svg):
        assert not re.search(r'[^MLZ\d\s.,-]', d), 'the wordmark has curves: turn them into short lines'
        for part in re.findall(r'M[^M]*', d):
            n = [float(x) for x in re.findall(r'-?\d*\.?\d+', part)]
            out.append(list(zip(n[::2], n[1::2])))
    assert out, 'no outlines in the wordmark'
    return out


def cover(polys, w, h):
    """How much of each pixel the letters cover, 0 to 1 (non-zero winding)."""
    acc = [[0] * w for _ in range(h)]
    for sy in range(h * FINE):
        y = (sy + .5) / FINE
        hits = []
        for p in polys:
            for (x1, y1), (x2, y2) in zip(p, p[1:] + p[:1]):
                if (y1 <= y) != (y2 <= y):
                    hits.append((x1 + (y - y1) * (x2 - x1) / (y2 - y1), 1 if y2 > y1 else -1))
        hits.sort()
        wind = 0
        for (x, d), (nx, _) in zip(hits, hits[1:]):
            wind += d
            if wind:
                for sx in range(max(0, round(x * FINE)), min(w * FINE, round(nx * FINE))):
                    acc[sy // FINE][sx // FINE] += 1
    return [[v / FINE ** 2 for v in row] for row in acc]


def draw(polys, w, h, edge):
    xs, ys = [x for p in polys for x, _ in p], [y for p in polys for _, y in p]
    k = min((w - 2 * edge) / (max(xs) - min(xs)), (h - 2 * edge) / (max(ys) - min(ys)))
    ox, oy = w - edge - k * max(xs), h - edge - k * max(ys)  # it sits at the bottom right
    ink = cover([[(ox + k * x, oy + k * y) for x, y in p] for p in polys], w, h)
    r = int(edge + 1)
    near = [(dx, dy, max(0, min(1, edge + .5 - (dx * dx + dy * dy) ** .5))) for dx in range(-r, r + 1) for dy in range(-r, r + 1)]
    px = bytearray()
    for y in range(h):
        for x in range(w):
            a = ink[y][x]
            dark = max((ink[y + dy][x + dx] * f for dx, dy, f in near if f and 0 <= y + dy < h and 0 <= x + dx < w), default=0) * .75
            alpha = a + dark * (1 - a)
            c = round(255 * a / alpha) if alpha else 0
            px += bytes((c, c, c, round(255 * alpha)))
    return bytes(px)


if __name__ == '__main__':
    polys = shapes(Path(sys.argv[1]).read_text())
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for w, h, edge in ((210, 64, 2), (100, 30, 1)):
        (out / f'thingino_{w}x{h}.bgra').write_bytes(draw(polys, w, h, edge))
    print('logo for the video drawn')
