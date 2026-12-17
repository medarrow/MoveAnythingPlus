"""Builds Textures/PointArrows.tga: the 3x3 anchor point icons as one atlas.

Layout: 256 x 256, a 4 x 4 grid of 64 px cells. The first nine cells, read row by row, are
TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT (the order of
MoveAnything_PointGrid in MA_Options.lua). Icons are white with a dark outline so the
addon can tint them with SetVertexColor.

Plain Python, no dependencies:  python tools/make_point_arrows.py
"""
import math
import os
import struct

SIZE = 256
CELL = 64
SS = 4            # supersampling per axis (antialiasing)
OUTLINE = 3.2     # outline width in px

# an arrow pointing up, in cell pixels (y grows downwards)
ARROW = [(32, 5), (55, 29), (41.5, 29), (41.5, 58), (22.5, 58), (22.5, 29), (9, 29)]

# clockwise rotation in degrees for each cell; None = the center ring
ORDER = [315, 0, 45, 270, None, 90, 225, 180, 135]


def rotate(points, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    out = []
    for x, y in points:
        dx, dy = x - 32, y - 32
        out.append((32 + dx * c - dy * s, 32 + dx * s + dy * c))
    return out


def inside(poly, x, y):
    hit = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def edge_dist(poly, x, y):
    best = 1e9
    n = len(poly)
    for i in range(n):
        ax, ay = poly[i]
        bx, by = poly[(i + 1) % n]
        vx, vy = bx - ax, by - ay
        t = ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)
        t = max(0.0, min(1.0, t))
        d = math.hypot(x - (ax + t * vx), y - (ay + t * vy))
        if d < best:
            best = d
    return best


def arrow_sample(poly):
    def f(x, y):
        if inside(poly, x, y):
            return 1          # fill
        if edge_dist(poly, x, y) <= OUTLINE:
            return 2          # outline
        return 0
    return f


def ring_sample(x, y):
    r = math.hypot(x - 32, y - 32)
    if 8.5 <= r <= 15.5:
        return 1
    if 8.5 - OUTLINE <= r <= 15.5 + OUTLINE:
        return 2
    return 0


def main():
    px = [[(0, 0, 0, 0)] * SIZE for _ in range(SIZE)]   # rows top to bottom, RGBA
    for idx, deg in enumerate(ORDER):
        ox, oy = (idx % 4) * CELL, (idx // 4) * CELL
        sample = ring_sample if deg is None else arrow_sample(rotate(ARROW, deg))
        for cy in range(CELL):
            for cx in range(CELL):
                fill = edge = 0
                for sy in range(SS):
                    for sx in range(SS):
                        v = sample(cx + (sx + 0.5) / SS, cy + (sy + 0.5) / SS)
                        if v == 1:
                            fill += 1
                        elif v == 2:
                            edge += 1
                n = SS * SS
                a = (fill + edge) / n
                if a <= 0:
                    continue
                g = int(round(255 * fill / (fill + edge)))   # white fill, black outline
                px[oy + cy][ox + cx] = (g, g, g, int(round(255 * a)))

    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, '..', 'Textures', 'PointArrows.tga')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'wb') as f:
        # uncompressed true-colour, 32 bpp, 8 alpha bits, bottom-left origin
        f.write(struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8))
        for row in reversed(px):
            f.write(b''.join(struct.pack('BBBB', b, g, r, a) for r, g, b, a in row))
    print('wrote', os.path.normpath(out))


if __name__ == '__main__':
    main()
