#!/usr/bin/env python3
"""
Gera configs/qt/b1n-dark.conf — esquema de cores do qt5ct/qt6ct.

ATENÇÃO: o qt5ct descarta EM SILÊNCIO o arquivo se cada linha não tiver
exatamente 21 cores (QPalette::NColorRoles do Qt 5). O papel Accent do
Qt >= 6.6 fica de fora; o Qt 6 o deriva de Highlight.

Uso: python3 tools/gen-qt-palette.py configs/qt/b1n-dark.conf
"""
import sys

ROLES = ["WindowText", "Button", "Light", "Midlight", "Dark", "Mid", "Text", "BrightText",
         "ButtonText", "Base", "Window", "Shadow", "Highlight", "HighlightedText", "Link",
         "LinkVisited", "AlternateBase", "NoRole", "ToolTipBase", "ToolTipText", "PlaceholderText"]
assert len(ROLES) == 21

ACTIVE = dict(WindowText="#d5dbe0", Button="#1e252b", Light="#3a4550", Midlight="#2a323a",
              Dark="#0c0f11", Mid="#252d34", Text="#d5dbe0", BrightText="#ffffff",
              ButtonText="#d5dbe0", Base="#181d22", Window="#121619", Shadow="#000000",
              Highlight="#e0a23a", HighlightedText="#121619", Link="#2ec4b6",
              LinkVisited="#6fa8a2", AlternateBase="#1b2126", NoRole="#121619",
              ToolTipBase="#0c0f11", ToolTipText="#d5dbe0", PlaceholderText="#5c6873")
# Janela sem foco = regra do GTK :backdrop: superfícies iguais, texto um degrau abaixo.
INACTIVE = dict(ACTIVE, WindowText="#8b97a2", Text="#8b97a2", ButtonText="#8b97a2",
                Highlight="#8a6528", HighlightedText="#d5dbe0")
DISABLED = dict(ACTIVE, WindowText="#5c6873", Text="#5c6873", ButtonText="#5c6873",
                Button="#181d22", Base="#121619", Highlight="#2a323a",
                HighlightedText="#8b97a2", Link="#3f7f78")

def line(d):
    return ", ".join("#ff" + d[r][1:] for r in ROLES)

def main(out):
    with open(out, "w") as f:
        f.write("# b1n dark — paleta Qt (qt5ct/qt6ct). Gerado por tools/gen-qt-palette.py\n"
                "# Mesmos tokens do GTK: bg0 #121619 · bg1 #181d22 · âmbar=seleção · ciano=ativo\n"
                "[ColorScheme]\n"
                f"active_colors={line(ACTIVE)}\n"
                f"disabled_colors={line(DISABLED)}\n"
                f"inactive_colors={line(INACTIVE)}\n")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
