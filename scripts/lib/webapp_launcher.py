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

Atenção: com o canal ligado o Chrome se declara automatizado
(navigator.webdriver = true), e sites atrás do Cloudflare (Claude, ChatGPT)
não passam da verificação "Confirme que é humano". Esses apps não usam este
lançador (webapps.sh: EXTRA=(--direto)).

  * links de certos sites podem abrir em outro app web (--rota): no Outlook
    de uma empresa, o link do Teams abre no Teams da mesma empresa;
  * links protegidos do Outlook (safelinks) são desembrulhados antes.

Uso: webapp_launcher.py [--manter HOSTS] [--sem-login] [--rota HOSTS DESKTOP]...
                        [--origem URL --permitir PERMS]... -- COMANDO-DO-CHROME...
  --manter HOSTS       hosts que ficam no app (vírgula; vale para subdomínios)
  --sem-login          nem as janelas de login ficam no app: todo link sai
  --rota HOSTS DESKTOP links desses hosts abrem no app web do .desktop
  --origem URL         origem que recebe as permissões seguintes
  --permitir PERMS     permissões do CDP (vírgula), ex.: notifications,audioCapture
"""
import json
import os
import shlex
import subprocess
import sys
import threading
from urllib.parse import parse_qs, urlsplit

# logins que abrem em janela própria e precisam ficar no app
LOGIN = ["login.microsoftonline.com", "login.live.com", "login.microsoft.com",
         "accounts.google.com", "appleid.apple.com"]


def hosts(texto):
    return [h.strip().lower() for h in texto.split(",") if h.strip()]


def argumentos(argv):
    manter, permissoes, origem, rotas, login = [], [], None, [], True
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--":
            return (manter + (LOGIN if login else [])), rotas, permissoes, argv[i + 1:]
        if a == "--manter":
            manter += hosts(argv[i + 1])
            i += 2
        elif a == "--sem-login":
            login = False
            i += 1
        elif a == "--rota":
            rotas.append((hosts(argv[i + 1]), argv[i + 2]))
            i += 3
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


def do_host(url, lista):
    host = (urlsplit(url).hostname or "").lower()
    return any(host == h or host.endswith("." + h) for h in lista)


def fica_no_app(url, manter):
    if urlsplit(url).scheme not in ("http", "https"):
        return True   # about:, blob:, data:, chrome: ficam onde estão
    return do_host(url, manter)


def desembrulhar(url):
    """Link protegido do Outlook (safelinks) → o endereço de verdade."""
    parte = urlsplit(url)
    if (parte.hostname or "").lower().endswith("safelinks.protection.outlook.com"):
        dentro = parse_qs(parte.query).get("url")
        if dentro and urlsplit(dentro[0]).scheme in ("http", "https"):
            return dentro[0]
    return url


def comando_do_app(desktop, url):
    """O Exec= do .desktop de outro app web, abrindo direto no endereço."""
    try:
        with open(desktop, encoding="utf-8") as f:
            linha = next(l for l in f if l.startswith("Exec="))
        partes = shlex.split(linha[5:].strip())
    except (OSError, StopIteration, ValueError):
        return None
    trocou = False
    for i, parte in enumerate(partes):
        if parte.startswith("--app="):
            partes[i], trocou = "--app=" + url, True
    return partes if trocou else None


def abrir_no_app(desktop, url):
    """Abre no app web de destino; se não der, no navegador padrão."""
    comando = comando_do_app(desktop, url)
    if not comando:
        return abrir_fora(url)
    try:
        subprocess.Popen(comando, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError:
        abrir_fora(url)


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


def vigiar(canal, manter, rotas, permissoes):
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
        real = desembrulhar(url)
        destino = next((d for lista, d in rotas if do_host(real, lista)), None)
        if destino:
            canal.enviar("Target.closeTarget", targetId=alvo)
            abrir_no_app(destino, real)
        elif not fica_no_app(real, manter):
            canal.enviar("Target.closeTarget", targetId=alvo)
            abrir_fora(real)


def main():
    manter, rotas, permissoes, comando = argumentos(sys.argv[1:])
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
    threading.Thread(target=vigiar, args=(canal, manter, rotas, permissoes), daemon=True).start()
    sys.exit(proc.wait())


if __name__ == "__main__":
    main()
