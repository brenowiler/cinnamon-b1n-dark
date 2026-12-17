#!/usr/bin/env python3
"""b1n dark — lançador dos apps web (scripts/webapps.sh).

Abre o Chrome do app web e conversa com ele por um canal privado
(--remote-debugging-pipe: dois descritores herdados, sem porta de rede, que
nenhum outro programa alcança). Por esse canal:

  * links para fora do site abrem no navegador padrão (xdg-open), já logado,
    em vez de numa janela solta do perfil do app. Janelas do próprio site e
    de login (Microsoft, Google, Apple) continuam no app;
  * as permissões do site são liberadas a cada abertura (notificações e,
    conforme o app, microfone, câmera e área de transferência), sem o
    Chrome perguntar.

Se o canal falhar, o app abre e funciona como antes, só sem esses ajustes.

Uso: webapp_launcher.py [--manter HOSTS] [--origem URL --permitir PERMS]...
                        -- COMANDO-DO-CHROME...
  --manter HOSTS     hosts que ficam no app (vírgula; vale para subdomínios)
  --origem URL       origem que recebe as permissões seguintes
  --permitir PERMS   permissões do CDP (vírgula), ex.: notifications,audioCapture
"""
import json
import os
import subprocess
import sys
import threading
from urllib.parse import urlsplit

# logins que abrem em janela própria e precisam ficar no app
LOGIN = ["login.microsoftonline.com", "login.live.com", "login.microsoft.com",
         "accounts.google.com", "appleid.apple.com"]


def argumentos(argv):
    manter, permissoes, origem = list(LOGIN), [], None
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--":
            return manter, permissoes, argv[i + 1:]
        if a == "--manter":
            manter += [h.strip().lower() for h in argv[i + 1].split(",") if h.strip()]
            i += 2
        elif a == "--origem":
            origem = argv[i + 1]
            i += 2
        elif a == "--permitir":
            if origem:
                permissoes.append((origem, [p for p in argv[i + 1].split(",") if p]))
            i += 2
        else:
            break
    sys.exit("uso: webapp_launcher.py [opções] -- comando do Chrome")


def fica_no_app(url, manter):
    parte = urlsplit(url)
    if parte.scheme not in ("http", "https"):
        return True   # about:, blob:, data:, chrome: ficam onde estão
    host = (parte.hostname or "").lower()
    return any(host == h or host.endswith("." + h) for h in manter)


class Canal:
    """CDP pelo pipe: mensagens JSON terminadas em \\0."""

    def __init__(self, saida, entrada):
        self.saida, self.entrada = saida, entrada
        self.proximo = 0
        self.trava = threading.Lock()

    def enviar(self, metodo, **params):
        with self.trava:
            self.proximo += 1
            msg = json.dumps({"id": self.proximo, "method": metodo, "params": params})
            os.write(self.saida, msg.encode() + b"\0")

    def mensagens(self):
        buf = b""
        while True:
            try:
                bloco = os.read(self.entrada, 65536)
            except OSError:
                return
            if not bloco:
                return
            buf += bloco
            while b"\0" in buf:
                cru, buf = buf.split(b"\0", 1)
                try:
                    yield json.loads(cru)
                except ValueError:
                    continue


def abrir_fora(url):
    try:
        subprocess.Popen(["xdg-open", url], stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
    except OSError:
        pass


def vigiar(canal, manter, permissoes):
    canal.enviar("Target.setDiscoverTargets", discover=True)
    for origem, perms in permissoes:
        canal.enviar("Browser.grantPermissions", origin=origem, permissions=perms)
    principal = None      # a janela do app (primeira página)
    decididas = set()     # páginas já avaliadas (decide-se uma vez, no 1º endereço)
    for msg in canal.mensagens():
        metodo = msg.get("method")
        if metodo not in ("Target.targetCreated", "Target.targetInfoChanged"):
            continue
        info = msg.get("params", {}).get("targetInfo", {})
        if info.get("type") != "page":
            continue
        alvo, url = info.get("targetId"), info.get("url", "")
        if principal is None:
            principal = alvo
        if alvo == principal or alvo in decididas:
            continue
        if not url or url.startswith("about:"):
            continue          # window.open ainda sem endereço: espera a mudança
        decididas.add(alvo)
        if not fica_no_app(url, manter):
            canal.enviar("Target.closeTarget", targetId=alvo)
            abrir_fora(url)


def main():
    manter, permissoes, comando = argumentos(sys.argv[1:])
    if not comando:
        sys.exit("uso: webapp_launcher.py [opções] -- comando do Chrome")
    # o Chrome lê comandos no descritor 3 e responde no 4
    ler_chrome, escrever_nosso = os.pipe()
    ler_nosso, escrever_chrome = os.pipe()

    def no_filho():
        # cópias acima de 4 antes: um pipe que já fosse o 3 ou o 4 seria
        # sobrescrito ou fecharia no exec
        a, b = os.dup(ler_chrome), os.dup(escrever_chrome)
        os.dup2(a, 3)
        os.dup2(b, 4)

    try:
        proc = subprocess.Popen(comando + ["--remote-debugging-pipe"],
                                preexec_fn=no_filho, close_fds=False)
    except OSError as erro:
        sys.exit(f"não abriu o navegador: {erro}")
    os.close(ler_chrome)
    os.close(escrever_chrome)
    canal = Canal(escrever_nosso, ler_nosso)
    threading.Thread(target=vigiar, args=(canal, manter, permissoes), daemon=True).start()
    sys.exit(proc.wait())


if __name__ == "__main__":
    main()
