#!/usr/bin/env python3
"""Deriva um tema de ícones com pastas recoloridas (b1n dark).

Uso: recolor_icons.py ORIGEM DESTINO NOME [MATIZ] [SATURAÇÃO]

Lê ORIGEM/places/scalable/{folder*,user-*}.svg (Kora Grey), troca a matiz das
cores azul-acinzentadas pela MATIZ (graus, padrão 190 = azul-petróleo) e
multiplica a saturação, mantendo a luminosidade de cada tom. Cinzas neutros
(glifos, sombras) ficam como estão. Links simbólicos são recriados. Escreve
DESTINO/index.theme herdando o tema de origem.
"""
import colorsys
import os
import re
import sys

COLOR = re.compile(r"rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)|#([0-9a-fA-F]{6})\b")


def shift(r, g, b, hue, sat_mult):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    if s < 0.04 or s > 0.45:  # cinza neutro ou cor de destaque: mantém
        return None
    s = min(0.85, s * sat_mult)
    r2, g2, b2 = colorsys.hls_to_rgb(hue / 360, l, s)
    return tuple(round(c * 255) for c in (r2, g2, b2))


def recolor(text, hue, sat_mult):
    def sub(m):
        if m.group(4):
            v = m.group(4)
            rgb = tuple(int(v[i:i + 2], 16) for i in (0, 2, 4))
        else:
            rgb = tuple(int(m.group(i)) for i in (1, 2, 3))
        new = shift(*rgb, hue, sat_mult)
        if new is None:
            return m.group(0)
        if m.group(4):
            return "#%02x%02x%02x" % new
        return "rgb(%d,%d,%d)" % new
    return COLOR.sub(sub, text)


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    src, dst, name = sys.argv[1:4]
    hue = float(sys.argv[4]) if len(sys.argv) > 4 else 190.0
    sat_mult = float(sys.argv[5]) if len(sys.argv) > 5 else 4.6
    sdir = os.path.join(src, "places", "scalable")
    ddir = os.path.join(dst, "places", "scalable")
    os.makedirs(ddir, exist_ok=True)
    names = sorted(n for n in os.listdir(sdir)
                   if n.endswith(".svg") and (n.startswith("folder") or n.startswith("user-")))
    count = 0
    for n in names:
        sp, dp = os.path.join(sdir, n), os.path.join(ddir, n)
        if os.path.islink(sp):
            target = os.readlink(sp)
            local = os.path.basename(target)
            if "/" not in target and local in names:
                os.symlink(local, dp)        # aponta para a versão recolorida
            else:
                os.symlink(os.path.realpath(sp), dp)
            continue
        with open(sp, encoding="utf-8") as f:
            text = f.read()
        with open(dp, "w", encoding="utf-8") as f:
            f.write(recolor(text, hue, sat_mult))
        count += 1
    base = os.path.basename(os.path.normpath(src))
    out = []
    with open(os.path.join(src, "index.theme"), encoding="utf-8") as f:
        for line in f:
            if line.startswith("Name="):
                line = "Name=%s\n" % name
            elif line.startswith("Comment="):
                line = "Comment=Kora com pastas azul-petróleo (b1n dark)\n"
            elif line.startswith("Inherits="):
                line = "Inherits=%s,%s\n" % (base, line.split("=", 1)[1].strip())
            out.append(line)
    with open(os.path.join(dst, "index.theme"), "w", encoding="utf-8") as f:
        f.writelines(out)
    print(count)


if __name__ == "__main__":
    main()
