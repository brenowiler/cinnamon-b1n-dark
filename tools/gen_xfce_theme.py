#!/usr/bin/env python3
"""Gera os arquivos do b1n dark para Xfce a partir de uma paleta só.

Saída (versionada; rode de novo depois de mudar a paleta):

  themes/b1n-dark/xfwm4/              decoração de janelas (themerc + PNG)
  themes/b1n-dark/xfce-notify-4.0/    bolhas de notificação (xfce4-notifyd)
  xfce/terminal/b1n-dark.theme        esquema de cores do xfce4-terminal

Uso: python3 tools/gen_xfce_theme.py   (requer python3-pil)
"""
from __future__ import annotations

import os
import textwrap

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THEME = os.path.join(ROOT, "themes", "b1n-dark")

# Mesma paleta do tema GTK (themes/b1n-dark/gtk-3.0/gtk.css)
P = {
    "bg0": "#121619", "bg1": "#181d22", "bg2": "#1e252b", "bg3": "#252d34",
    "border": "#2a323a", "border_hi": "#3a4550",
    "fg": "#d5dbe0", "fg_dim": "#8b97a2", "fg_muted": "#5c6873",
    "cyan": "#2ec4b6", "amber": "#e0a23a", "red": "#d0505a", "red_dk": "#a83d46",
    "green": "#8fcf4f", "yellow": "#e3c84a", "purple": "#a77fc2", "sel": "#2f3a42",
}
TERM = ["#181d22", "#d0505a", "#8fcf4f", "#e3c84a", "#4f8fc0", "#a77fc2", "#2ec4b6", "#c4ccd3",
        "#3a4550", "#e8707a", "#a9e06c", "#f0da74", "#79b0dc", "#c4a0dc", "#5fe0d2", "#f2f5f7"]

TITLE_H = 24   # altura da barra de título
BTN_W = 30     # largura dos botões
SIDE = 3       # bordas laterais/inferior: 1px de contorno + 2px de fundo (área de redimensionar)


def write(path: str, text: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def hex2rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# ------------------------------------------------------------- xfwm4 ---
def xfwm4() -> None:
    out = os.path.join(THEME, "xfwm4")
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        os.remove(os.path.join(out, f))

    def save(name, im):
        im.save(os.path.join(out, name + ".png"))

    looks = {   # fundo da barra, contorno
        "active": (P["bg1"], P["border_hi"]),
        "inactive": (P["bg0"], P["border"]),
    }
    for st, (bar, edge) in looks.items():
        # barra de título: 1px de contorno no topo, o resto no fundo da barra
        t = Image.new("RGBA", (1, TITLE_H), hex2rgba(bar))
        t.putpixel((0, 0), hex2rgba(edge))
        for i in range(1, 6):
            save(f"title-{i}-{st}", t)
        # cantos de cima: contorno à esquerda/direita e no topo
        for side, x in (("left", 0), ("right", SIDE - 1)):
            c = Image.new("RGBA", (SIDE, TITLE_H), hex2rgba(bar))
            d = ImageDraw.Draw(c)
            d.line([(0, 0), (SIDE - 1, 0)], fill=hex2rgba(edge))
            d.line([(x, 0), (x, TITLE_H - 1)], fill=hex2rgba(edge))
            save(f"top-{side}-{st}", c)
        # laterais e base: contorno de 1px por fora, fundo da janela por dentro
        for side, box in (("left", (SIDE, 1)), ("right", (SIDE, 1)), ("bottom", (1, SIDE))):
            e = Image.new("RGBA", box, hex2rgba(P["bg0"]))
            d = ImageDraw.Draw(e)
            if side == "left":
                d.point((0, 0), fill=hex2rgba(edge))
            elif side == "right":
                d.point((SIDE - 1, 0), fill=hex2rgba(edge))
            else:
                d.point((0, SIDE - 1), fill=hex2rgba(edge))
            save(f"{side}-{st}", e)
        for side, x in (("left", 0), ("right", SIDE - 1)):
            b = Image.new("RGBA", (SIDE, SIDE), hex2rgba(P["bg0"]))
            d = ImageDraw.Draw(b)
            d.line([(0, SIDE - 1), (SIDE - 1, SIDE - 1)], fill=hex2rgba(edge))
            d.line([(x, 0), (x, SIDE - 1)], fill=hex2rgba(edge))
            save(f"bottom-{side}-{st}", b)

    # glifos com a mesma geometria do tema GTK/Aurorae (traço de 1px, nítido)
    def glyph(name, d, c, cx):
        oy = (TITLE_H - 24) // 2
        if name == "hide":
            d.line([(cx - 5, 12 + oy), (cx + 4, 12 + oy)], fill=c)
        elif name == "maximize":
            d.rectangle([(cx - 5, 7 + oy), (cx + 4, 16 + oy)], outline=c)
        elif name == "maximize-toggled":
            d.line([(cx - 3, 7 + oy), (cx + 4, 7 + oy)], fill=c)
            d.line([(cx + 4, 7 + oy), (cx + 4, 14 + oy)], fill=c)
            d.rectangle([(cx - 5, 9 + oy), (cx + 2, 16 + oy)], outline=c)
        elif name in ("menu", "shade", "stick"):
            # discretos: um quadradinho, uma seta e um ponto
            if name == "menu":
                d.rectangle([(cx - 3, 9 + oy), (cx + 2, 14 + oy)], outline=c)
            elif name == "shade":
                d.line([(cx - 4, 13 + oy), (cx, 9 + oy), (cx + 4, 13 + oy)], fill=c)
            else:
                d.ellipse([(cx - 2, 10 + oy), (cx + 2, 14 + oy)], outline=c)

    def close_glyph(c):
        # diagonais antisserrilhadas: desenha em 4x e reduz
        k = 4
        big = Image.new("RGBA", (BTN_W * k, TITLE_H * k), (0, 0, 0, 0))
        d = ImageDraw.Draw(big)
        x0, y0, x1, y1 = 10.5, 7.5, 19.5, 16.5
        w = int(1.1 * k)
        d.line([(x0 * k, y0 * k), (x1 * k, y1 * k)], fill=c, width=w)
        d.line([(x1 * k, y0 * k), (x0 * k, y1 * k)], fill=c, width=w)
        return big.resize((BTN_W, TITLE_H), Image.LANCZOS)

    names = ["hide", "maximize", "maximize-toggled", "close", "menu", "shade", "shade-toggled",
             "stick", "stick-toggled"]
    for name in names:
        base = name.replace("-toggled", "") if name.startswith(("shade", "stick")) else name
        is_close = name == "close"
        hover_bg = P["red"] if is_close else P["bg3"]
        press_bg = P["red_dk"] if is_close else P["border_hi"]
        hover_fg = "#ffffff" if is_close else P["fg"]
        for wst, (bar, edge) in looks.items():
            idle_fg = P["fg"] if wst == "active" else P["fg_dim"]
            states = {"": (bar, idle_fg), "prelight": (hover_bg, hover_fg),
                      "pressed": (press_bg, hover_fg)}
            for bst, (bg, fg) in states.items():
                if wst == "inactive" and bst:
                    continue
                im = Image.new("RGBA", (BTN_W, TITLE_H), hex2rgba(bg))
                d = ImageDraw.Draw(im)
                d.line([(0, 0), (BTN_W - 1, 0)], fill=hex2rgba(edge if bg == bar else bg))
                if is_close:
                    im.alpha_composite(close_glyph(hex2rgba(fg)))
                else:
                    glyph(base, d, hex2rgba(fg), BTN_W // 2)
                save(f"{name}-{bst or wst}", im)
        # inativo com o mouse em cima: igual ao ativo
        for bst in ("prelight", "pressed"):
            src = os.path.join(out, f"{name}-{bst}.png")
            Image.open(src).save(os.path.join(out, f"{name}-inactive-{bst}.png"))

    write(os.path.join(out, "themerc"), textwrap.dedent(f"""\
        # b1n dark — xfwm4 (gerado por tools/gen_xfce_theme.py)
        # barra fina de {TITLE_H}px, contorno de 1px, cantos retos
        active_text_color={P['fg']}
        inactive_text_color={P['fg_dim']}
        active_text_shadow_color={P['bg1']}
        inactive_text_shadow_color={P['bg0']}
        title_shadow_active=false
        title_shadow_inactive=false
        full_width_title=true
        title_alignment=left
        title_horizontal_offset=8
        title_vertical_offset_active=0
        title_vertical_offset_inactive=0
        button_offset=0
        button_spacing=0
        maximized_offset=0
        shadow_delta_height=0
        shadow_delta_width=0
        shadow_delta_x=0
        shadow_delta_y=-2
        shadow_opacity=55
        """))


# ------------------------------------------------------ xfce4-notifyd ---
def notify() -> None:
    write(os.path.join(THEME, "xfce-notify-4.0", "gtk.css"), textwrap.dedent(f"""\
        /* b1n dark — notificações (xfce4-notifyd) */
        #XfceNotifyWindow {{
          background-color: {P['bg1']};
          border: 1px solid {P['border_hi']};
          border-left: 3px solid {P['cyan']};
          border-radius: 0;
          box-shadow: none;
          color: {P['fg']};
        }}
        #XfceNotifyWindow:hover {{ border-color: {P['border_hi']}; border-left-color: {P['amber']}; }}
        #XfceNotifyWindow label#summary {{ font-weight: 600; color: {P['fg']}; }}
        #XfceNotifyWindow label#body {{ color: {P['fg_dim']}; }}
        #XfceNotifyWindow button {{
          background: {P['bg2']}; border: 1px solid {P['border_hi']}; border-radius: 0;
          color: {P['fg']}; box-shadow: none; text-shadow: none;
        }}
        #XfceNotifyWindow button:hover {{ background: {P['bg3']}; border-color: {P['amber']}; }}
        #XfceNotifyWindow progressbar trough {{ background: {P['bg3']}; border: none; border-radius: 0; min-height: 4px; }}
        #XfceNotifyWindow progressbar progress {{ background: {P['cyan']}; border: none; border-radius: 0; min-height: 4px; }}
        """))


# --------------------------------------------------- xfce4-terminal ---
def terminal() -> None:
    write(os.path.join(ROOT, "xfce", "terminal", "b1n-dark.theme"), textwrap.dedent(f"""\
        [Scheme]
        Name=b1n dark
        ColorForeground={P['fg']}
        ColorBackground={P['bg0']}
        ColorCursor={P['amber']}
        ColorCursorForeground={P['bg0']}
        ColorCursorUseDefault=FALSE
        ColorSelection={P['sel']}
        ColorSelectionBackground={P['sel']}
        ColorSelectionUseDefault=FALSE
        ColorBold={P['fg']}
        ColorBoldUseDefault=TRUE
        TabActivityColor={P['amber']}
        ColorPalette={';'.join(TERM)}
        """))


def main() -> None:
    xfwm4()
    notify()
    terminal()
    print("tema Xfce gerado: xfwm4, xfce-notify-4.0, terminal")


if __name__ == "__main__":
    main()
