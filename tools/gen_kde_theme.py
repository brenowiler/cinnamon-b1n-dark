#!/usr/bin/env python3
"""Gera os arquivos do b1n dark para KDE Plasma 6 a partir de uma paleta só.

Saída em kde/ (versionada; rode de novo depois de mudar a paleta):

  color-schemes/B1nDark.colors        esquema de cores (apps Qt, Plasma, KWin)
  desktoptheme/b1n-dark/              Plasma Style: painéis, popups, dicas,
                                      realce de listas e indicador da dock
  aurorae/b1n-dark/                   decoração de janelas (SVG, KWin/Aurorae)
  konsole/b1n-dark.colorscheme        cores do terminal
  konsole/b1n.profile                 perfil do Konsole (JetBrains Mono)
  wallpaper/b1n-dark/metadata.json    pacote do papel de parede (imagens: ver README)

Uso: python3 tools/gen_kde_theme.py
"""
from __future__ import annotations

import json
import os
import textwrap

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "kde")

# ---------------------------------------------------------------- paleta ---
# Mesma paleta do tema GTK (themes/b1n-dark/gtk-3.0/gtk.css)
P = {
    "bg0": "#121619",       # fundo principal (grafite)
    "bg1": "#181d22",       # painéis, barras, popups
    "bg2": "#1e252b",       # superfícies elevadas / hover
    "bg3": "#252d34",       # pressionado / campos
    "border": "#2a323a",    # divisórias 1px
    "border_hi": "#3a4550", # borda de controles e janelas
    "fg": "#d5dbe0",
    "fg_dim": "#8b97a2",
    "fg_muted": "#5c6873",
    "cyan": "#2ec4b6",
    "amber": "#e0a23a",
    "red": "#d0505a",
    "green": "#8fcf4f",
    "yellow": "#e3c84a",
    "purple": "#a77fc2",
    "sel": "#2f3a42",
}
TERM = ["#181d22", "#d0505a", "#8fcf4f", "#e3c84a", "#4f8fc0", "#a77fc2", "#2ec4b6", "#c4ccd3",
        "#3a4550", "#e8707a", "#a9e06c", "#f0da74", "#79b0dc", "#c4a0dc", "#5fe0d2", "#f2f5f7"]


def rgb(hexc: str) -> str:
    h = hexc.lstrip("#")
    return ",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def write(rel: str, text: str) -> None:
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


# --------------------------------------------------------- color scheme ---
def color_scheme() -> str:
    def group(name, bg, bg_alt, fg=P["fg"], fg_inactive=P["fg_dim"]):
        return textwrap.dedent(f"""\
            [Colors:{name}]
            BackgroundAlternate={rgb(bg_alt)}
            BackgroundNormal={rgb(bg)}
            DecorationFocus={rgb(P['amber'])}
            DecorationHover={rgb(P['cyan'])}
            ForegroundActive={rgb(P['cyan'])}
            ForegroundInactive={rgb(fg_inactive)}
            ForegroundLink={rgb(P['cyan'])}
            ForegroundNegative={rgb(P['red'])}
            ForegroundNeutral={rgb(P['yellow'])}
            ForegroundNormal={rgb(fg)}
            ForegroundPositive={rgb(P['green'])}
            ForegroundVisited={rgb(P['purple'])}

            """)

    parts = [
        textwrap.dedent("""\
            # b1n dark — esquema de cores do KDE Plasma (gerado por tools/gen_kde_theme.py)

            [ColorEffects:Disabled]
            Color=56,56,56
            ColorAmount=0
            ColorEffect=0
            ContrastAmount=0.65
            ContrastEffect=1
            IntensityAmount=0.1
            IntensityEffect=2

            [ColorEffects:Inactive]
            ChangeSelectionColor=true
            Color=112,111,110
            ColorAmount=0.025
            ColorEffect=2
            ContrastAmount=0.1
            ContrastEffect=2
            Enable=false
            IntensityAmount=0
            IntensityEffect=0

            """),
        group("Button", P["bg2"], P["bg3"]),
        group("Complementary", P["bg0"], P["bg1"]),
        group("Header", P["bg1"], P["bg0"]),
        group("Header][Inactive", P["bg0"], P["bg1"]),
        # seleção âmbar com texto escuro, como no GTK
        textwrap.dedent(f"""\
            [Colors:Selection]
            BackgroundAlternate={rgb('#8a6528')}
            BackgroundNormal={rgb(P['amber'])}
            DecorationFocus={rgb(P['amber'])}
            DecorationHover={rgb(P['cyan'])}
            ForegroundActive={rgb(P['bg0'])}
            ForegroundInactive={rgb(P['bg2'])}
            ForegroundLink={rgb(P['bg0'])}
            ForegroundNegative={rgb('#7a1f27')}
            ForegroundNeutral={rgb('#5a4a00')}
            ForegroundNormal={rgb(P['bg0'])}
            ForegroundPositive={rgb('#2f5410')}
            ForegroundVisited={rgb('#4a2a5e')}

            """),
        group("Tooltip", P["bg1"], P["bg0"]),
        group("View", P["bg1"], P["bg2"]),
        group("Window", P["bg0"], P["bg1"]),
        textwrap.dedent(f"""\
            [General]
            ColorScheme=B1nDark
            Name=b1n dark
            shadeSortColumn=true

            [KDE]
            contrast=4

            [WM]
            activeBackground={rgb(P['bg1'])}
            activeBlend={rgb(P['fg'])}
            activeForeground={rgb(P['fg'])}
            inactiveBackground={rgb(P['bg0'])}
            inactiveBlend={rgb(P['fg_dim'])}
            inactiveForeground={rgb(P['fg_dim'])}
            """),
    ]
    return "".join(parts)


# ------------------------------------------------------------ frame SVG ---
class Svg:
    """Monta um SVG com elementos nomeados (FrameSvg do KDE)."""

    def __init__(self):
        self.items: list[str] = []
        self.y = 0
        self.w = 0

    def rect(self, eid, x, y, w, h, fill="none", opacity=1.0, extra=""):
        op = f' fill-opacity="{opacity:g}"' if opacity < 1 else ""
        idattr = f' id="{eid}"' if eid else ""
        self.items.append(f'<rect{idattr} x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}"{op}{extra}/>')

    def group(self, eid, inner: list[str]):
        self.items.append(f'<g id="{eid}">' + "".join(inner) + "</g>")

    def frame(self, prefix, fill, border, alpha=1.0, b=1, c=12, hint=None, border_alpha=1.0,
              borders=("top", "bottom", "left", "right")):
        """Moldura 3x3: cantos/bordas de b px na cor border, centro c px em fill."""
        p = f"{prefix}-" if prefix else ""
        x0, y0 = 0, self.y
        cells = {
            "topleft": (x0, y0, b, b), "top": (x0 + b, y0, c, b), "topright": (x0 + b + c, y0, b, b),
            "left": (x0, y0 + b, b, c), "center": (x0 + b, y0 + b, c, c), "right": (x0 + b + c, y0 + b, b, c),
            "bottomleft": (x0, y0 + b + c, b, b), "bottom": (x0 + b, y0 + b + c, c, b),
            "bottomright": (x0 + b + c, y0 + b + c, b, b),
        }
        for name, (x, y, w, h) in cells.items():
            if name == "center":
                self.rect(p + name, x, y, w, h, fill, alpha)
            else:
                drawn = any(s in name for s in borders)
                self.rect(p + name, x, y, w, h, border if drawn else fill,
                          border_alpha if drawn else alpha)
        hv, hh = (hint if isinstance(hint, tuple) else (hint, hint)) if hint else (0, 0)
        if hint:  # margens internas do conteúdo (hint-*-margin): (vertical, horizontal)
            hx = x0 + 2 * b + c + 4
            self.rect(p + "hint-top-margin", hx, y0, 1, hv, "none")
            self.rect(p + "hint-bottom-margin", hx + 2, y0, 1, hv, "none")
            self.rect(p + "hint-left-margin", hx + 4, y0, hh, 1, "none")
            self.rect(p + "hint-right-margin", hx + 4, y0 + 2, hh, 1, "none")
        self.w = max(self.w, 2 * b + c + 4 + hh + 8)
        self.y += 2 * b + c + max(4, hv) + 4

    def text(self) -> str:
        h = self.y + 2
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{h}" '
                f'viewBox="0 0 {self.w} {h}">\n  ' + "\n  ".join(self.items) + "\n</svg>\n")


def frame_svg(fill, border, alpha=1.0, hint=None, border_alpha=1.0, extra_prefixes=()):
    s = Svg()
    s.frame("", fill, border, alpha, hint=hint, border_alpha=border_alpha)
    for pre in extra_prefixes:
        s.frame(pre, fill, border, alpha, hint=hint, border_alpha=border_alpha)
    return s.text()


def indicator_svg() -> str:
    """widgets/tasks: estados dos itens do gerenciador de tarefas (dock).

    Aberto: traço curto e fino cinza-claro centralizado na base (as quinas
    largas e transparentes encurtam a borda inferior, que é a única visível).
    Em foco: fundo ardósia sutil + traço mais claro. Atenção: traço âmbar.
    """
    s = Svg()
    cw, ch, c = 20, 3, 8   # quinas 20x3: o traço fica com (largura - 40) px

    def state(prefix, line, line_alpha, bg="none", bg_alpha=0.0):
        p = f"{prefix}-"
        x0, y0 = 0, s.y
        # centro e bordas laterais/superior: fundo (transparente ou ardósia)
        s.rect(p + "topleft", x0, y0, cw, ch, bg, bg_alpha)
        s.rect(p + "top", x0 + cw, y0, c, ch, bg, bg_alpha)
        s.rect(p + "topright", x0 + cw + c, y0, cw, ch, bg, bg_alpha)
        s.rect(p + "left", x0, y0 + ch, cw, c, bg, bg_alpha)
        s.rect(p + "center", x0 + cw, y0 + ch, c, c, bg, bg_alpha)
        s.rect(p + "right", x0 + cw + c, y0 + ch, cw, c, bg, bg_alpha)
        s.rect(p + "bottomleft", x0, y0 + ch + c, cw, ch, bg, bg_alpha)
        s.rect(p + "bottomright", x0 + cw + c, y0 + ch + c, cw, ch, bg, bg_alpha)
        # borda inferior: 1px do fundo + traço de 2px
        by = y0 + ch + c
        s.group(p + "bottom", [
            f'<rect x="{x0 + cw}" y="{by}" width="{c}" height="1" fill="{bg}" fill-opacity="{bg_alpha:g}"/>',
            f'<rect x="{x0 + cw}" y="{by + 1}" width="{c}" height="2" fill="{line}" fill-opacity="{line_alpha:g}"/>',
        ])
        # margens do conteúdo: sem elas o Plasma usa as quinas (20 px) como
        # recuo do ícone e o dock fica com ícones minúsculos e espaçados
        hx = x0 + 2 * cw + c + 4
        for i, (side, w, h) in enumerate((("top", 1, 2), ("bottom", 1, 4),
                                          ("left", 3, 1), ("right", 3, 1))):
            s.rect(p + f"hint-{side}-margin", hx + 2 * i, y0, w, h, "none")
        s.w = max(s.w, 2 * cw + c + 4 + 10)
        s.y += 2 * ch + c + 4

    for loc in ("", "south-", "north-", "west-", "east-"):
        state(loc + "normal", P["fg_dim"], 0.9)
        state(loc + "minimized", P["fg_muted"], 0.9)
        state(loc + "focus", P["fg"], 1.0, "#ffffff", 0.06)
        state(loc + "hover", P["fg_dim"], 0.9, "#ffffff", 0.08)
        state(loc + "attention", P["amber"], 1.0, P["amber"], 0.10)
    return s.text()


def viewitem_svg() -> str:
    """widgets/viewitem: realce de itens (menu, listas): ardósia + marca âmbar à esquerda."""
    s = Svg()

    def state(prefix, bg, bg_alpha, marker=None):
        b, c = 2, 12
        p = f"{prefix}-"
        x0, y0 = 0, s.y
        for name, (x, y, w, h) in {
            "topleft": (x0, y0, b, b), "top": (x0 + b, y0, c, b), "topright": (x0 + b + c, y0, b, b),
            "left": (x0, y0 + b, b, c), "center": (x0 + b, y0 + b, c, c), "right": (x0 + b + c, y0 + b, b, c),
            "bottomleft": (x0, y0 + b + c, b, b), "bottom": (x0 + b, y0 + b + c, c, b),
            "bottomright": (x0 + b + c, y0 + b + c, b, b),
        }.items():
            if marker and name in ("topleft", "left", "bottomleft"):
                s.rect(p + name, x, y, w, h, marker)
            else:
                s.rect(p + name, x, y, w, h, bg, bg_alpha)
        s.w = max(s.w, 2 * b + c + 4)
        s.y += 2 * b + c + 4

    state("normal", "#000000", 0.0)
    state("hover", "#ffffff", 0.06)
    state("selected", P["sel"], 1.0, P["amber"])
    state("selected+hover", P["sel"], 1.0, P["amber"])
    state("pressed", P["bg3"], 1.0, P["amber"])
    return s.text()


def desktoptheme() -> None:
    base = "desktoptheme/b1n-dark"
    meta = {
        "KPlugin": {
            "Authors": [{"Name": "b1n dark"}],
            "Category": "",
            "Description": "Grafite, borda de 1px, cantos retos; segue o esquema de cores b1n dark",
            "Id": "b1n-dark",
            "License": "GPL-3.0-or-later",
            "Name": "b1n dark",
            "Version": "1.1",
        },
        "X-Plasma-API-Minimum-Version": "6.0",
    }
    write(f"{base}/metadata.json", json.dumps(meta, indent=4, ensure_ascii=False) + "\n")
    write(f"{base}/metadata.desktop", textwrap.dedent("""\
        [Desktop Entry]
        Name=b1n dark
        Comment=Grafite, borda de 1px, cantos retos
        X-KDE-PluginInfo-Name=b1n-dark
        X-KDE-PluginInfo-Version=1.1
        X-KDE-PluginInfo-License=GPL-3.0-or-later
        X-Plasma-API=5.0

        [Settings]
        FallbackTheme=default
        """))
    write(f"{base}/plasmarc", textwrap.dedent("""\
        [Settings]
        FallbackTheme=default

        [ContrastEffect]
        enabled=true
        contrast=0.2
        intensity=0.6
        saturation=1

        [AdaptiveTransparency]
        enabled=true
        """))

    dialog = frame_svg(P["bg1"], P["border_hi"], hint=6)
    dialog_tr = frame_svg(P["bg1"], P["border_hi"], alpha=0.94, hint=6)
    # painel/dock: fundo levemente translúcido (com desfoque do KWin quando há)
    panel = frame_svg(P["bg1"], P["border_hi"], alpha=0.90, hint=(3, 10), border_alpha=0.85)
    panel_tr = frame_svg(P["bg1"], P["border_hi"], alpha=0.72, hint=(3, 10), border_alpha=0.75)
    panel_solid = frame_svg(P["bg1"], P["border_hi"], hint=(3, 10))
    for sub, d, pn in (("", dialog, panel), ("translucent/", dialog_tr, panel_tr),
                       ("opaque/", dialog, panel_solid), ("solid/", dialog, panel_solid)):
        write(f"{base}/{sub}dialogs/background.svg", d)
        write(f"{base}/{sub}widgets/tooltip.svg", d)
        write(f"{base}/{sub}widgets/background.svg", d)
        write(f"{base}/{sub}widgets/panel-background.svg", pn)
    write(f"{base}/widgets/tasks.svg", indicator_svg())
    write(f"{base}/widgets/viewitem.svg", viewitem_svg())


# --------------------------------------------------------------- Aurorae ---
TITLE_H, BTN_W = 24, 30


def aurorae() -> None:
    base = "aurorae/b1n-dark"
    write(f"{base}/metadata.desktop", textwrap.dedent("""\
        [Desktop Entry]
        Name=b1n dark
        Comment=Barra fina, borda de 1px, cantos retos
        X-KDE-PluginInfo-Name=b1n-dark
        X-KDE-PluginInfo-Version=1.0
        X-KDE-PluginInfo-License=GPL-3.0-or-later
        X-KDE-PluginInfo-Category=
        """))
    write(f"{base}/b1n-darkrc", textwrap.dedent(f"""\
        [General]
        ActiveTextColor={rgb(P['fg'])}
        InactiveTextColor={rgb(P['fg_dim'])}
        UseTextShadow=false
        TitleAlignment=Left
        TitleVerticalAlignment=Center
        Animation=0
        Shadow=true
        DecorationPosition=0

        [Layout]
        BorderLeft=1
        BorderRight=1
        BorderBottom=1
        BorderTop=0
        TitleEdgeTop=1
        TitleEdgeBottom=1
        TitleEdgeLeft=1
        TitleEdgeRight=1
        TitleEdgeTopMaximized=0
        TitleEdgeBottomMaximized=1
        TitleEdgeLeftMaximized=0
        TitleEdgeRightMaximized=0
        TitleBorderLeft=8
        TitleBorderRight=8
        TitleHeight={TITLE_H}
        ButtonWidth={BTN_W}
        ButtonHeight={TITLE_H}
        ButtonSpacing=0
        ButtonMarginTop=0
        ButtonMarginTopMaximized=0
        ExplicitButtonSpacer=8
        PaddingTop=0
        PaddingBottom=0
        PaddingLeft=0
        PaddingRight=0
        """))
    s = Svg()
    # moldura da janela: o centro (sob a barra de título) é o fundo da barra
    s.frame("decoration", P["bg1"], P["border_hi"])
    s.frame("decoration-inactive", P["bg0"], P["border"])
    s.frame("decoration-maximized", P["bg1"], P["bg1"])
    s.frame("decoration-maximized-inactive", P["bg0"], P["bg0"])
    write(f"{base}/decoration.svg", s.text())

    glyphs = {
        "minimize": '<path d="M10 12.5h10" stroke="{c}" stroke-width="1" fill="none"/>',
        "maximize": '<rect x="10.5" y="7.5" width="9" height="9" stroke="{c}" stroke-width="1" fill="none"/>',
        "restore": ('<path d="M12.5 7.5h7v7" stroke="{c}" stroke-width="1" fill="none"/>'
                    '<rect x="10.5" y="9.5" width="7" height="7" stroke="{c}" stroke-width="1" fill="none"/>'),
        "close": '<path d="M10.5 7.5l9 9M19.5 7.5l-9 9" stroke="{c}" stroke-width="1.1" fill="none"/>',
    }
    for name, g in glyphs.items():
        hover_bg = P["red"] if name == "close" else P["bg3"]
        hover_fg = "#ffffff" if name == "close" else P["fg"]
        press_bg = "#a83d46" if name == "close" else P["border_hi"]
        states = [
            ("active", "none", P["fg"]), ("hover", hover_bg, hover_fg), ("pressed", press_bg, hover_fg),
            ("deactivated", "none", P["fg_muted"]),
            ("inactive", "none", P["fg_dim"]), ("hover-inactive", hover_bg, hover_fg),
            ("pressed-inactive", press_bg, hover_fg), ("deactivated-inactive", "none", P["fg_muted"]),
        ]
        items = []
        for i, (pre, bg, fg) in enumerate(states):
            y = i * (TITLE_H + 4)
            inner = g.replace("{c}", fg)
            items.append(
                f'<g id="{pre}-center" transform="translate(0,{y})">'
                f'<rect width="{BTN_W}" height="{TITLE_H}" fill="{bg}"/>{inner}</g>')
        h = len(states) * (TITLE_H + 4)
        write(f"{base}/{name}.svg",
              f'<svg xmlns="http://www.w3.org/2000/svg" width="{BTN_W}" height="{h}" viewBox="0 0 {BTN_W} {h}">\n  '
              + "\n  ".join(items) + "\n</svg>\n")


# --------------------------------------------------------------- Konsole ---
def konsole() -> None:
    lines = ["# b1n dark — Konsole (gerado por tools/gen_kde_theme.py)", ""]

    def entry(name, color):
        lines.extend([f"[{name}]", f"Color={rgb(color)}", ""])

    entry("Background", P["bg0"])
    entry("BackgroundFaint", P["bg0"])
    entry("BackgroundIntense", P["bg0"])
    entry("Foreground", P["fg"])
    entry("ForegroundFaint", P["fg_dim"])
    entry("ForegroundIntense", "#f2f5f7")
    for i in range(8):
        entry(f"Color{i}", TERM[i])
        entry(f"Color{i}Faint", TERM[i])
        entry(f"Color{i}Intense", TERM[i + 8])
    lines.extend(["[General]", "Anchor=0.5,0.5", "Blur=false", "ColorRandomization=false",
                  "Description=b1n dark", "FillStyle=Tile", "Opacity=1", "Wallpaper=", ""])
    write("konsole/b1n-dark.colorscheme", "\n".join(lines))
    write("konsole/b1n.profile", textwrap.dedent("""\
        [Appearance]
        ColorScheme=b1n-dark
        Font=JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
        UseFontLineChararacters=true

        [Cursor Options]
        CursorShape=0
        CustomCursorColor=224,162,58
        CustomCursorTextColor=18,22,25
        UseCustomCursorColor=true

        [General]
        Name=b1n
        Parent=FALLBACK/
        TerminalMargin=6

        [Interaction Options]
        TextEditorCmd=6
        TextEditorCmdCustom=code --goto PATH:LINE:COLUMN

        [Scrolling]
        HistoryMode=2
        """))


def wallpaper_meta() -> None:
    """Pacote de papel de parede do Plasma (as imagens vêm de tools/raster)."""
    meta = {"KPlugin": {"Authors": [{"Name": "b1n dark"}], "Id": "b1n-dark",
                        "License": "GPL-3.0-or-later", "Name": "b1n dark — mapa tático"}}
    write("wallpaper/b1n-dark/metadata.json", json.dumps(meta, indent=4, ensure_ascii=False) + "\n")


def main() -> None:
    write("color-schemes/B1nDark.colors", color_scheme())
    desktoptheme()
    aurorae()
    konsole()
    wallpaper_meta()
    print("kde/ gerado")


if __name__ == "__main__":
    main()
