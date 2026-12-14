#!/usr/bin/env python3
"""Ícone SVG de app web do b1n dark.

  webapp_icon.py DESTINO.svg ORIGEM.svg|- MONOGRAMA [SELO]

ORIGEM é o ícone do tema (Papirus, Kora…) que vai ao fundo; com "-" o ícone é
um quadrado b1n com o MONOGRAMA (ex.: "Gp"). SELO é uma letra num quadrado no
canto inferior direito (a inicial da empresa), para distinguir apps iguais
de contas diferentes no painel e no menu. Só a biblioteca padrão do Python.
"""
import re
import sys
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
XLINK = "http://www.w3.org/1999/xlink"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", XLINK)

BG, FG, LINE = "#1c1c1e", "#e1ebf7", "#3d3f43"
FONT = "JetBrainsMono Nerd Font, JetBrains Mono, monospace"


def _num(v, default):
    m = re.match(r"\s*([0-9.]+)", v or "")
    return float(m.group(1)) if m else default


def _el(parent, tag, **attrs):
    return ET.SubElement(parent, f"{{{SVG}}}{tag}", {k.replace("_", "-"): str(v) for k, v in attrs.items()})


def build(src, mono, badge):
    root = ET.Element(f"{{{SVG}}}svg", {"width": "64", "height": "64", "viewBox": "0 0 64 64"})
    if src != "-":
        inner = ET.parse(src).getroot()
        if not inner.get("viewBox"):
            w, h = _num(inner.get("width"), 64), _num(inner.get("height"), 64)
            inner.set("viewBox", f"0 0 {w:g} {h:g}")
        inner.attrib.update({"x": "0", "y": "0", "width": "64", "height": "64"})
        root.append(inner)
    else:
        _el(root, "rect", x=4.5, y=4.5, width=55, height=55, fill=BG, stroke=LINE, stroke_width=1)
        t = _el(root, "text", x=32, y=40.5 if not badge else 37, fill=FG, font_family=FONT,
                font_weight="bold", font_size=22, text_anchor="middle")
        t.text = mono
    if badge:
        _el(root, "rect", x=37, y=37, width=26, height=26, fill=BG, stroke=FG, stroke_width=2)
        t = _el(root, "text", x=50, y=56.5, fill=FG, font_family=FONT, font_weight="bold",
                font_size=19, text_anchor="middle")
        t.text = badge[:1].upper()
    return ET.ElementTree(root)


def main(argv):
    if len(argv) not in (4, 5):
        sys.exit(__doc__)
    dst, src, mono = argv[1:4]
    badge = argv[4] if len(argv) == 5 else ""
    build(src, mono, badge).write(dst, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main(sys.argv)
