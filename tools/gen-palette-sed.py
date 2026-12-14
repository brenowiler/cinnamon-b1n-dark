#!/usr/bin/env python3
"""Gera configs/palettes/<nome>.sed: troca as cores da paleta base do b1n
(grafite médio + azul) pelas de uma variação. Aplicado pelo install.sh nas
cópias instaladas (CSS, QSS, SVG, paleta Qt, VS Code, Firefox, terminal).

Duas passadas (cor -> marcador -> cor nova) para uma troca não pegar o
resultado de outra. Vale também para o formato #ffRRGGBB da paleta Qt.

Uso: python3 tools/gen-palette-sed.py
"""
import os

# Equilux (cinza neutro, sem tom azulado, contraste baixo). Só os valores de
# cor vêm do tema Equilux (github.com/ddnexus/equilux-theme); o CSS é o do b1n.
EQUILUX = {
    # superfícies
    "#2a2a2d": "#323232",  # bg0: janela, barra lateral
    "#313134": "#2d2d2d",  # bg1: barra de título, painel, barras
    "#242427": "#3c3c3c",  # view: listas e campos (no Equilux, mais claros que a janela)
    "#38383c": "#373737",  # bg2: botões
    "#3f3f43": "#414141",  # bg3: pressionado / hover
    "#3a3a3e": "#3a3a3a", "#444449": "#444444", "#2f2f33": "#2f2f2f", "#363639": "#363636",
    "#3f3f44": "#3f3f3f", "#2e2e31": "#414141", "#3d3d42": "#4b4b4b", "#3a3a3f": "#464646",
    "#2e2e32": "#444444", "#4b4b52": "#484848", "#45474d": "#474747", "#444448": "#444444",
    "#222225": "#2a2a2a", "#1f1f22": "#262626", "#1c1c1e": "#2d2d2d",
    # bordas
    "#3b3b3f": "#424242", "#4b4b50": "#4e4e4e", "#48484d": "#4a4a4a", "#4a4a4f": "#474747",
    "#56565c": "#575757", "#4f4f55": "#505050", "#5a5a60": "#5c5c5c", "#626268": "#666666",
    # texto
    "#e1ebf7": "#bebebe", "#9ba7b5": "#969696", "#74747b": "#6e6e6e", "#c4cfdc": "#a8a8a8",
    "#f4f8fc": "#d2d2d2", "#e8eaee": "#bebebe", "#c9ccd2": "#9a9a9a", "#e6efff": "#cfcfcf",
    # destaque: cinza (o "primary" do Equilux) no lugar do azul
    "#4a8eff": "#626262", "#5c9aff": "#6e6e6e", "#3b7cec": "#555555", "#3f73cc": "#505050",
    "#6fa5ff": "#b6b6ff", "#a48cf0": "#8888af",
    # estados
    "#fa6d80": "#d36d6d", "#ff8d9c": "#f1a8a8", "#e5485c": "#844848", "#d43a4e": "#733e3e",
    "#f05a6d": "#945454", "#cef058": "#92dd92", "#ffd330": "#c7c77b",
}
EQUILUX_RGBA = {
    "rgba(74, 142, 255,": "rgba(128, 128, 128,",
    "rgba(225, 235, 247,": "rgba(190, 190, 190,",
    "rgba(250, 109, 128,": "rgba(241, 168, 168,",
    "rgba(42, 42, 45,": "rgba(50, 50, 50,",
    "rgba(44, 44, 48,": "rgba(66, 66, 66,",
}

def gen(name, hexmap, rgbamap):
    lines = [f"# gerado por tools/gen-palette-sed.py — variação {name}"]
    pairs = []
    for old, new in hexmap.items():
        pairs.append((old, new))
        pairs.append(("#ff" + old[1:], "#ff" + new[1:]))  # paleta Qt (#AARRGGBB)
    # #ffRRGGBB antes de #RRGGBB não importa: o "#" exige o prefixo exato
    for i, (old, _) in enumerate(pairs):
        lines.append(f"s/{old}/@@B1N{i:03d}@@/gI")
    for i, (old, _) in enumerate(rgbamap.items()):
        lines.append(f"s/{old.replace('(', '[(]')}/@@B1NR{i:02d}@@/g")
    for i, (_, new) in enumerate(pairs):
        lines.append(f"s/@@B1N{i:03d}@@/{new}/g")
    for i, (_, new) in enumerate(rgbamap.items()):
        lines.append(f"s/@@B1NR{i:02d}@@/{new}/g")
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "configs", "palettes", f"{name}.sed")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print(out)

gen("equilux", EQUILUX, EQUILUX_RGBA)
