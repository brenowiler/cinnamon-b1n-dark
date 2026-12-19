#!/usr/bin/env python3
"""
b1n dark — utilitários para aplicar perfis visuais em arquivos de configuração
de aplicativos, sem perder o conteúdo existente.

  profile_tools.py json-merge  ALVO FONTE      mescla objeto JSON (aceita JSONC no alvo)
  profile_tools.py json-set    ALVO CAMINHO VALOR_JSON   ex.: browser.custom_chrome_frame false
  profile_tools.py ini-set     ALVO SEÇÃO CHAVE VALOR
  profile_tools.py kv-set      ALVO CHAVE VALOR   (formato "chave: valor", ex. Wireshark)
  profile_tools.py eq-set      ALVO CHAVE VALOR   (formato "chave=valor", ex. Eclipse .prefs)

Sai com código 2 se o alvo existir mas não puder ser interpretado com
segurança (nesse caso nada é gravado).
"""
import json
import os
import re
import sys
import tempfile


def _atomic_write(path, text):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(path)), prefix=".b1n-")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(text)
    if os.path.exists(path):
        os.chmod(tmp, os.stat(path).st_mode & 0o777)
    os.replace(tmp, path)


def strip_jsonc(text):
    """Remove comentários // e /* */ fora de strings e vírgulas finais."""
    out, i, n, in_str = [], 0, len(text), False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(text[i + 1]); i += 2; continue
            if c == '"':
                in_str = False
            i += 1
        elif c == '"':
            in_str = True; out.append(c); i += 1
        elif text.startswith("//", i):
            j = text.find("\n", i); i = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2); i = n if j < 0 else j + 2
        else:
            out.append(c); i += 1
    return re.sub(r",(\s*[}\]])", r"\1", "".join(out))


def load_json(path):
    if not os.path.exists(path) or not open(path, encoding="utf-8").read().strip():
        return {}
    try:
        data = json.loads(strip_jsonc(open(path, encoding="utf-8").read()))
    except ValueError as e:
        sys.stderr.write(f"não foi possível interpretar {path}: {e}\n")
        sys.exit(2)
    if not isinstance(data, dict):
        sys.stderr.write(f"{path} não é um objeto JSON\n")
        sys.exit(2)
    return data


def deep_merge(dst, src):
    for k, v in src.items():
        if isinstance(v, dict) and isinstance(dst.get(k), dict):
            deep_merge(dst[k], v)
        else:
            dst[k] = v
    return dst


def cmd_json_merge(target, source):
    data = load_json(target)
    src = json.loads(strip_jsonc(open(source, encoding="utf-8").read()))
    _atomic_write(target, json.dumps(deep_merge(data, src), indent=4, ensure_ascii=False) + "\n")


def cmd_json_set(target, dotted, value):
    data = load_json(target)
    node = data
    keys = dotted.split(".")
    for k in keys[:-1]:
        if not isinstance(node.get(k), dict):
            node[k] = {}
        node = node[k]
    node[keys[-1]] = json.loads(value)
    _atomic_write(target, json.dumps(data, separators=(",", ":"), ensure_ascii=False))


def _set_line(target, pattern, newline, section=None):
    lines = open(target, encoding="utf-8").read().splitlines() if os.path.exists(target) else []
    if section is None:
        for i, l in enumerate(lines):
            if re.match(pattern, l):
                lines[i] = newline
                break
        else:
            lines.append(newline)
    else:
        header = f"[{section}]"
        try:
            start = next(i for i, l in enumerate(lines) if l.strip() == header)
        except StopIteration:
            if lines and lines[-1].strip():
                lines.append("")
            lines += [header, newline]
        else:
            end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines))
            for i in range(start + 1, end):
                if re.match(pattern, lines[i]):
                    lines[i] = newline
                    break
            else:
                insert = end
                while insert > start + 1 and not lines[insert - 1].strip():
                    insert -= 1
                lines.insert(insert, newline)
    _atomic_write(target, "\n".join(lines) + "\n")


def cmd_ini_set(target, section, key, value):
    _set_line(target, rf"^{re.escape(key)}\s*=", f"{key}={value}", section)


def cmd_kv_set(target, key, value):
    _set_line(target, rf"^#?\s*{re.escape(key)}\s*:", f"{key}: {value}")


def cmd_eq_set(target, key, value):
    _set_line(target, rf"^{re.escape(key)}\s*=", f"{key}={value}")


# Permissões do CDP (as do webapp_launcher) -> configurações de conteúdo do Chrome
CHROME_PERMS = {"notifications": "notifications", "audioCapture": "media_stream_mic",
                "videoCapture": "media_stream_camera", "clipboardReadWrite": "clipboard",
                "clipboardSanitizedWrite": "clipboard"}


def cmd_chrome_perms(target, origin, perms):
    """Libera permissões de um site direto nas preferências do perfil do Chrome
    (sem o canal de automação, que sites com Cloudflare recusam)."""
    data = load_json(target)
    u = origin.rstrip("/")
    if u.count(":") < 2:
        u += ":443" if u.startswith("https://") else ":80"
    pattern = u + ",*"
    exc = data.setdefault("profile", {}).setdefault("content_settings", {}).setdefault("exceptions", {})
    for p in perms.split(","):
        tipo = CHROME_PERMS.get(p.strip())
        if tipo:
            exc.setdefault(tipo, {})[pattern] = {"setting": 1}
    _atomic_write(target, json.dumps(data, separators=(",", ":"), ensure_ascii=False))


def main(argv):
    cmds = {"json-merge": (cmd_json_merge, 2), "json-set": (cmd_json_set, 3),
            "chrome-perms": (cmd_chrome_perms, 3),
            "ini-set": (cmd_ini_set, 4), "kv-set": (cmd_kv_set, 3), "eq-set": (cmd_eq_set, 3)}
    if len(argv) < 2 or argv[1] not in cmds or len(argv) - 2 != cmds[argv[1]][1]:
        sys.exit(__doc__)
    cmds[argv[1]][0](*argv[2:])


if __name__ == "__main__":
    main(sys.argv)
