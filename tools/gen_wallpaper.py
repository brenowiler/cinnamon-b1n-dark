#!/usr/bin/env python3
"""Gera o papel de parede b1n dark: mapa tático procedural (SVG).

Uso: tools/gen_wallpaper.py [saída.svg] [largura] [altura]

Tudo é sintético e determinístico (semente fixa): malha de ruas irregular,
avenidas, rio, curvas de nível, retícula, uma geofence em ciano e marcadores.
Contraste baixo de propósito: fica atrás dos ícones da área de trabalho.
Para PNG: renderize o SVG (ex.: rsvg-convert, Inkscape ou um navegador).
"""
import math
import random
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "b1n-dark-wallpaper.svg"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 3840
H = int(sys.argv[3]) if len(sys.argv) > 3 else 2160
rnd = random.Random(1612)
S = W / 3840  # escala de traço

BG0, BG1 = "#0e1316", "#121a1e"
STREET, STREET_HI = "#1f2b31", "#2a3a42"
RIVER, RIVER_EDGE = "#163845", "#245868"
CONTOUR, GRID = "#172126", "#151d21"
CYAN, AMBER, RED, FG_DIM = "#2ec4b6", "#e0a23a", "#d0505a", "#5c6873"


def noise(x, y, seed=0.0):
    """Ruído suave barato (soma de senoides)."""
    return (math.sin(x * 0.0021 + seed) * 0.5 + math.sin(y * 0.0017 - seed * 1.3) * 0.5
            + math.sin((x + y) * 0.0009 + seed * 0.7) * 0.6
            + math.sin((x - y) * 0.0031 + seed * 2.1) * 0.25)


def path(points, close=False):
    d = "M%.1f %.1f" % points[0] + "".join(" L%.1f %.1f" % p for p in points[1:])
    return d + (" Z" if close else "")


def smooth(points):
    """Catmull-Rom → Bézier cúbica."""
    d = "M%.1f %.1f" % points[0]
    for i in range(len(points) - 1):
        p0 = points[max(i - 1, 0)]
        p1, p2 = points[i], points[i + 1]
        p3 = points[min(i + 2, len(points) - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (c1 + c2 + p2)
    return d


out = []
add = out.append
add('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (W, H, W, H))
add('<defs><radialGradient id="vig" cx="50%%" cy="48%%" r="75%%">'
    '<stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>'
    '<radialGradient id="fence" cx="50%%" cy="50%%" r="50%%">'
    '<stop offset="0" stop-color="%s" stop-opacity="0.10"/>'
    '<stop offset="1" stop-color="%s" stop-opacity="0.02"/></radialGradient></defs>' % (BG1, BG0, CYAN, CYAN))
add('<rect width="100%" height="100%" fill="url(#vig)"/>')

# curvas de nível
for k in range(14):
    level = -1.4 + k * 0.2
    cx, cy = W * (0.25 + 0.5 * rnd.random()), H * (0.2 + 0.6 * rnd.random())
    r0 = (180 + k * 90) * S
    pts = []
    for a in range(0, 360, 6):
        t = math.radians(a)
        r = r0 * (1 + 0.28 * noise(math.cos(t) * 900, math.sin(t) * 900, level * 3))
        pts.append((cx + r * math.cos(t) * 1.5, cy + r * math.sin(t)))
    pts.append(pts[0])
    add('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f"/>' % (smooth(pts), CONTOUR, 1.6 * S))

# retícula fina
step = 160 * S
x = 0.0
while x < W:
    add('<line x1="%.1f" y1="0" x2="%.1f" y2="%d" stroke="%s" stroke-width="%.1f"/>' % (x, x, H, GRID, S))
    x += step
y = 0.0
while y < H:
    add('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="%s" stroke-width="%.1f"/>' % (y, W, y, GRID, S))
    y += step

# malha de ruas: grade deformada por ruído + falhas aleatórias
cell = 92 * S
cols, rows = int(W / cell) + 3, int(H / cell) + 3
node = {}
for i in range(cols):
    for j in range(rows):
        bx, by = (i - 1) * cell, (j - 1) * cell
        ang = 0.35 * noise(bx, by, 4.0)  # bairros com orientações diferentes
        dx = bx - W / 2
        dy = by - H / 2
        x = W / 2 + dx * math.cos(ang) - dy * math.sin(ang) + rnd.uniform(-0.22, 0.22) * cell
        y = H / 2 + dx * math.sin(ang) + dy * math.cos(ang) + rnd.uniform(-0.22, 0.22) * cell
        node[i, j] = (x, y)
streets = []
for (i, j), p in node.items():
    for di, dj in ((1, 0), (0, 1)):
        q = node.get((i + di, j + dj))
        if q and rnd.random() > 0.16:
            streets.append((p, q))
add('<g stroke="%s" stroke-width="%.1f" stroke-linecap="square" fill="none">' % (STREET, 2.2 * S))
for p, q in streets:
    add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (p + q))
add('</g>')

# avenidas
add('<g stroke="%s" stroke-width="%.1f" fill="none" stroke-linecap="round">' % (STREET_HI, 6 * S))
for k in range(5):
    horizontal = k % 2 == 0
    pts = []
    base = (0.18 + 0.16 * k) * (H if horizontal else W)
    for t in range(-1, 12):
        u = t / 10
        if horizontal:
            pts.append((u * W, base + 160 * S * noise(u * 5000, base, k)))
        else:
            pts.append((base + 180 * S * noise(base, u * 5000, k), u * H))
    add('<path d="%s"/>' % smooth(pts))
add('</g>')

# rio
pts = []
for t in range(-1, 13):
    u = t / 11
    pts.append((u * W, H * (0.62 + 0.13 * math.sin(u * 5.3 + 0.8) + 0.05 * math.sin(u * 13.0))))
d = smooth(pts)
add('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (d, RIVER_EDGE, 64 * S))
add('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (d, RIVER, 56 * S))

# geofence
fx, fy, fr = W * 0.58, H * 0.42, 430 * S
add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#fence)" stroke="%s" stroke-opacity="0.55" '
    'stroke-width="%.1f"/>' % (fx, fy, fr, CYAN, 2.5 * S))
add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-opacity="0.25" '
    'stroke-width="%.1f" stroke-dasharray="%.1f %.1f"/>' % (fx, fy, fr * 0.62, CYAN, 1.5 * S, 10 * S, 14 * S))
for a in range(0, 360, 10):
    t = math.radians(a)
    r1 = fr - (22 if a % 90 == 0 else 10) * S
    add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-opacity="0.5" stroke-width="%.1f"/>'
        % (fx + fr * math.cos(t), fy + fr * math.sin(t), fx + r1 * math.cos(t), fy + r1 * math.sin(t), CYAN, 1.5 * S))

# marcadores (ponto vermelho com halo) e um alvo em âmbar no centro da cerca
marks = [(0.21, 0.30), (0.36, 0.71), (0.74, 0.24), (0.83, 0.66), (0.47, 0.18), (0.66, 0.80)]
for mx, my in marks:
    x, y = mx * W, my * H
    add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-opacity="0.35" stroke-width="%.1f"/>'
        % (x, y, 26 * S, RED, 1.5 * S))
    add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" fill-opacity="0.85"/>' % (x, y, 8 * S, RED))
add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-width="%.1f"/>' % (fx, fy, 14 * S, AMBER, 2.5 * S))
add('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (fx, fy, 5 * S, AMBER))
for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
    add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f"/>'
        % (fx + dx * 22 * S, fy + dy * 22 * S, fx + dx * 44 * S, fy + dy * 44 * S, AMBER, 2.5 * S))

# moldura técnica: marcas de canto e escala
m, L = 48 * S, 70 * S
for cx, cy, sx, sy in ((m, m, 1, 1), (W - m, m, -1, 1), (m, H - m, 1, -1), (W - m, H - m, -1, -1)):
    add('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f"/>'
        % (path([(cx, cy + sy * L), (cx, cy), (cx + sx * L, cy)]), FG_DIM, 2 * S))
sx0, sy0 = W - m - 400 * S, H - m - 40 * S
add('<g stroke="%s" stroke-width="%.1f">' % (FG_DIM, 2 * S))
add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (sx0, sy0, sx0 + 320 * S, sy0))
for k in range(5):
    add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (sx0 + k * 80 * S, sy0 - 10 * S, sx0 + k * 80 * S, sy0))
add('</g>')
add('</svg>')

with open(OUT, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print(OUT)
