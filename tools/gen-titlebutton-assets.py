#!/usr/bin/env python3
"""
Gera os glifos dos botões de janela para janelas CSD (headerbar) em GTK 3/4,
com a MESMA geometria de traço 1px usada no metacity-theme-3.xml (Muffin),
para que — e □ e × sejam idênticos em janelas SSD e CSD.

Uso: python3 tools/gen-titlebutton-assets.py <diretório-de-saída> [...]
Estados: normal (#c4cfdc), backdrop (#5e6068), hover (#ffffff).
"""
import os, sys

COLORS = {"normal": "#c4cfdc", "backdrop": "#5e6068", "hover": "#ffffff"}
S = 12  # caixa 12×12 px, centro em (6,6) — como width/2, height/2 no Metacity

def svg(body, color):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            f'<g fill="none" stroke="{color}" stroke-width="1">{body}</g></svg>\n')

# Coordenadas = as expressões do metacity-theme-3.xml com c=6 (+0.5 = pixel nítido)
GLYPHS = {
    # minimize: linha (c-5, c+3) → (c+4, c+3)
    "minimize": '<path shape-rendering="crispEdges" d="M1 9.5H11"/>',
    # maximize: retângulo (c-5, c-5) 9×9 (contorno de 10 px)
    "maximize": '<rect shape-rendering="crispEdges" x="1.5" y="1.5" width="9" height="9"/>',
    # restore: retângulo (c-5, c-3) 7×7 + cantoneira superior direita
    "restore": '<g shape-rendering="crispEdges"><rect x="1.5" y="3.5" width="7" height="7"/>'
               '<path d="M3 1.5H10.5V9"/></g>',
    # close: diagonais (c-4,c-4)→(c+4,c+4) e (c+4,c-4)→(c-4,c+4)
    "close": '<path d="M2 2L10 10M10 2L2 10"/>',
}

def main(outs):
    for out in outs:
        os.makedirs(out, exist_ok=True)
        for g, body in GLYPHS.items():
            for state, color in COLORS.items():
                with open(os.path.join(out, f"titlebutton-{g}-{state}.svg"), "w") as f:
                    f.write(svg(body, color))
        print(f"{len(GLYPHS) * len(COLORS)} glifos em {out}")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
