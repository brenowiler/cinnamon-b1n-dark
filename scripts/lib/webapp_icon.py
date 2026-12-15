#!/usr/bin/env python3
"""Ícone SVG de app web do b1n dark.

  webapp_icon.py DESTINO.svg ORIGEM.svg|- MONOGRAMA [SELO] [--glifo=#RRGGBB]

ORIGEM é o ícone do tema (Papirus, Kora…) que vai ao fundo; com "-" o ícone é
um quadrado b1n com o MONOGRAMA (ex.: "Gp"). SELO é uma letra num quadrado no
canto inferior direito (a inicial da empresa), para distinguir apps iguais
de contas diferentes no painel e no menu. Com --glifo, o quadro de fundo da
ORIGEM (retângulos no primeiro nível) sai e o desenho fica só o logotipo, na
cor dada e ampliado, em formato livre como os ícones do Teams e do Outlook.
Só a biblioteca padrão do Python.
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


def _glifo(inner, cor, zoom=1.45):
    """Tira o quadro (retângulos do primeiro nível), pinta os traços com a cor
    e amplia o desenho a partir do centro."""
    for el in list(inner):
        if el.tag == f"{{{SVG}}}rect":
            inner.remove(el)
    for el in inner.iter(f"{{{SVG}}}path"):
        style = re.sub(r"(^|;)\s*(fill|filter)\s*:[^;]*", "", el.get("style", "")).strip(";")
        el.set("style", f"fill:{cor};{style}" if style else f"fill:{cor}")
        el.attrib.pop("fill", None)
        el.attrib.pop("filter", None)
    vb = [float(v) for v in inner.get("viewBox").split()]
    cx, cy = vb[0] + vb[2] / 2, vb[1] + vb[3] / 2
    g = ET.Element(f"{{{SVG}}}g", {"transform": f"translate({cx:g} {cy:g}) scale({zoom:g}) translate({-cx:g} {-cy:g})"})
    for el in list(inner):
        if el.tag.split("}")[-1] in ("defs", "title", "metadata"):
            continue
        inner.remove(el)
        g.append(el)
    inner.append(g)


def build(src, mono, badge, glifo=""):
    root = ET.Element(f"{{{SVG}}}svg", {"width": "64", "height": "64", "viewBox": "0 0 64 64"})
    if src != "-":
        inner = ET.parse(src).getroot()
        if not inner.get("viewBox"):
            w, h = _num(inner.get("width"), 64), _num(inner.get("height"), 64)
            inner.set("viewBox", f"0 0 {w:g} {h:g}")
        if glifo:
            _glifo(inner, glifo)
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
    glifo = ""
    args = []
    for a in argv[1:]:
        if a.startswith("--glifo="):
            glifo = a.split("=", 1)[1]
            if not re.fullmatch(r"#[0-9a-fA-F]{6}", glifo):
                sys.exit(f"cor inválida: {glifo}")
        else:
            args.append(a)
    if len(args) not in (3, 4):
        sys.exit(__doc__)
    dst, src, mono = args[:3]
    badge = args[3] if len(args) == 4 else ""
    build(src, mono, badge, glifo).write(dst, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main(sys.argv)
