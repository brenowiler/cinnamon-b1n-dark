#!/usr/bin/env python3
"""b1n dark — liga o tema escuro do HopToDesk num HopToDesk2.toml.

O HopToDesk desenha a própria interface (Sciter), sem seguir o tema GTK; o
que dá para mudar é a opção dele "allow-darktheme" (Configurações > Tema
escuro), guardada na seção [options] do HopToDesk2.toml. Mexe só nessa linha
e mantém o resto do arquivo como está.

Uso: hoptodesk_tema.py ARQUIVO [Y|N]
"""
import os
import re
import sys

CHAVE = "allow-darktheme"


def aplicar(texto, valor):
    linha = f"{CHAVE} = '{valor}'" if valor == "Y" else None
    linhas = texto.splitlines()
    inicio = next((i for i, l in enumerate(linhas) if l.strip() == "[options]"), None)
    if inicio is None:
        if linha:
            if linhas and linhas[-1].strip():
                linhas.append("")
            linhas += ["[options]", linha]
        return "\n".join(linhas) + "\n"
    fim = next((i for i in range(inicio + 1, len(linhas))
                if re.match(r"\s*\[", linhas[i])), len(linhas))
    padrao = re.compile(r"\s*['\"]?" + re.escape(CHAVE) + r"['\"]?\s*=")
    achou = next((i for i in range(inicio + 1, fim) if padrao.match(linhas[i])), None)
    if achou is not None:
        if linha:
            linhas[achou] = linha
        else:
            del linhas[achou]
    elif linha:
        linhas.insert(inicio + 1, linha)
    return "\n".join(linhas) + "\n"


def main():
    caminho = sys.argv[1]
    valor = sys.argv[2] if len(sys.argv) > 2 else "Y"
    try:
        with open(caminho, encoding="utf-8") as f:
            texto = f.read()
    except FileNotFoundError:
        texto = ""
    novo = aplicar(texto, valor)
    if novo == texto:
        return
    os.makedirs(os.path.dirname(caminho) or ".", exist_ok=True)
    tmp = caminho + ".b1n"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(novo)
    os.replace(tmp, caminho)


if __name__ == "__main__":
    main()
