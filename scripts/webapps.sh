#!/usr/bin/env bash
# ==========================================================================
# b1n dark — apps web no lugar das versões Electron, com a moldura do sistema.
#
#   ChatGPT                    chatgpt.com
#   Claude                     claude.ai
#   Discord                    discord.com/app
#   WhatsApp <nome>            web.whatsapp.com          (um por número)
#   Outlook <empresa>          outlook.office.com/mail   (uma por conta 365)
#   Teams <empresa>            teams.cloud.microsoft     (uma por conta 365)
#
# Cada app abre no Chrome (ou Chromium) em janela própria, sem abas, com a
# barra de título do sistema: o Muffin/Mutter desenha a mesma moldura reta
# de 1 px das outras janelas. Cada um tem a própria pasta de dados
# (~/.local/share/b1n-dark/webapps/<app>), então:
#   • as contas nunca se misturam (nem com o seu Chrome pessoal);
#   • cada janela tem uma classe própria e o painel/dock mostra o ícone certo
#     (o Chrome dá a mesma identificação a dois "Teams" de perfis diferentes).
# Os ícones vêm do tema de ícones (Papirus) com a inicial da empresa no canto;
# ChatGPT e Claude, que os temas não desenham, usam os do MoreWaita (GPL-3.0),
# baixados de uma versão fixa e conferidos pelo SHA-256.
#
# Uso: scripts/webapps.sh [opções]
#   --contas LISTA   empresas do Microsoft 365 (vírgula; padrão: Teknisa,Sodexo)
#   --sem-ia         não cria ChatGPT e Claude
#   --sem-discord    não cria o Discord
#   --whatsapp LISTA números do WhatsApp (vírgula; padrão: Pessoal,Teknisa)
#   --sem-whatsapp   não cria o WhatsApp
#   --sem-365        não cria Outlook e Teams
#   --segundo-plano LISTA  apps que ficam abertos na barra do GNOME
#                    (vírgula, aceita *; padrão: discord,whatsapp-*,outlook-*)
#   --sem-segundo-plano    nenhum app em segundo plano
#   --remove         remove os atalhos e ícones (mantém logins e dados)
#   --purge          remove também as pastas de dados (sai das contas)
#   --list           lista os apps web instalados
# Segundo plano (GNOME, extensão b1n dark): nada abre sozinho. Depois que
# você abre um dos apps escolhidos, ele ganha um ícone na barra (clique
# mostra/esconde, botão direito encerra, com a contagem de não lidas) e
# volta escondido se a janela for fechada. A lista fica em
# ~/.config/b1n-dark/segundo-plano (vale na próxima sessão).
# Variáveis: B1N_CONTAS_365 (mesmo formato de --contas)
#            B1N_WHATSAPP (mesmo formato de --whatsapp)
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA/applications"
WEB_DIR="$DATA/b1n-dark/webapps"
ICON_DIR="$WEB_DIR/icons"
LAUNCHER="$WEB_DIR/b1n-webapp-launcher.py"
PREFIX="b1n-webapp-"
CONTAS="${B1N_CONTAS_365:-Teknisa,Sodexo}"
WHATS="${B1N_WHATSAPP:-Pessoal,Teknisa}"
IA=1 DISCORD=1 M365=1 MODE=install
BG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/b1n-dark/segundo-plano"
BG_PADRAO="discord,whatsapp-*,outlook-*"
BG=""

B1N_ARGS=("$@")
while [[ $# -gt 0 ]]; do
    case "$1" in
        --contas)  CONTAS="${2?informe a lista}"; shift ;;
        --sem-ia)  IA=0 ;;
        --sem-discord) DISCORD=0 ;;
        --whatsapp)    WHATS="${2?informe a lista}"; shift ;;
        --sem-whatsapp) WHATS="" ;;
        --sem-365) M365=0 ;;
        --segundo-plano) BG="${2?informe a lista}"; shift ;;
        --sem-segundo-plano) BG="-" ;;
        --remove)  MODE=remove ;;
        --purge)   MODE=purge ;;
        --list)    MODE=list ;;
        -h|--help) sed -n '3,41p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1 (veja --help)" ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."

# ------------------------------------------------------------- remoção ---
installed_slugs() {
    local f
    for f in "$APPS_DIR/$PREFIX"*.desktop; do
        [[ -f "$f" ]] && grep -q '^X-B1n-WebApp=true' "$f" || continue
        f="${f##*/"$PREFIX"}"; echo "${f%.desktop}"
    done
}

case "$MODE" in
    list)
        for s in $(installed_slugs); do
            printf '  %-22s %s\n' "$s" "$(sed -n 's/^Name=//p' "$APPS_DIR/$PREFIX$s.desktop" | head -1)"
        done
        exit 0 ;;
    remove|purge)
        b1n_log_start webapps "${B1N_ARGS[@]}"
        step "Removendo apps web"
        n=0
        for s in $(installed_slugs); do
            rm -f "$APPS_DIR/$PREFIX$s.desktop" "$ICON_DIR/$s.svg"
            n=$((n + 1))
        done
        rm -f "$ICON_DIR"/marcas/*.svg "$LAUNCHER"
        rmdir "$ICON_DIR/marcas" "$ICON_DIR" 2>/dev/null || true
        if [[ $MODE == purge && -d "$WEB_DIR" ]]; then
            if pgrep -f -- "--user-data-dir=$WEB_DIR/" >/dev/null 2>&1; then
                die "há apps web abertos; feche-os e rode de novo com --purge"
            fi
            rm -rf -- "${WEB_DIR:?}"
            ok "pastas de dados apagadas (logins removidos)"
        fi
        have update-desktop-database && update-desktop-database -q "$APPS_DIR" 2>/dev/null || true
        ok "$n app(s) web removido(s)$([[ $MODE == remove ]] && echo '; logins mantidos em '"$WEB_DIR")"
        exit 0 ;;
esac

b1n_log_start webapps "${B1N_ARGS[@]}"
step "Apps web (moldura do sistema)"

BROWSER=""
for b in google-chrome-stable google-chrome chromium chromium-browser; do
    have "$b" && { BROWSER="$(command -v "$b")"; break; }
done
if [[ -z "$BROWSER" ]]; then
    warn "Chrome/Chromium não encontrado: instale o Chrome (sudo scripts/setup-apps.sh --only chrome) e rode de novo"
    exit 1
fi
have python3 || die "python3 é necessário para os apps web."
PT=(python3 "$B1N_PROJECT_ROOT/scripts/lib/profile_tools.py")

# Ícone do tema de ícones, o primeiro nome que existir.
theme_icon() {
    local name base size
    for name in "$@"; do
        for base in "$HOME/.local/share/icons" /usr/share/icons; do
            for size in Papirus/64x64/apps Papirus/scalable/apps hicolor/scalable/apps; do
                [[ -f "$base/$size/$name.svg" ]] && { readlink -f "$base/$size/$name.svg"; return 0; }
            done
        done
    done
    echo "-"
}

# Ícone de marca para apps que o tema de ícones não desenha (ChatGPT e
# Claude): arquivo do MoreWaita (github.com/somepaulo/MoreWaita, GPL-3.0)
# numa versão fixa, conferido pelo SHA-256 e guardado em icons/marcas.
# Sem internet ou com o arquivo diferente, fica o monograma.
MOREWAITA_REV=4cc08e84c77a3ebc5c20026282df93f67b5b44df
brand_icon() { # nome-do-arquivo sha256 → caminho ou "-"
    local name="$1" sum="$2" dst="$ICON_DIR/marcas/$1.svg" tmp
    if [[ -f "$dst" ]] && echo "$sum  $dst" | sha256sum -c --status 2>/dev/null; then
        echo "$dst"; return 0
    fi
    have curl || { echo "-"; return 0; }
    mkdir -p "$ICON_DIR/marcas"
    tmp="$(mktemp "$ICON_DIR/marcas/.baixando.XXXXXX")"
    if curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp" \
            "https://raw.githubusercontent.com/somepaulo/MoreWaita/$MOREWAITA_REV/scalable/apps/$name.svg" 2>/dev/null \
       && echo "$sum  $tmp" | sha256sum -c --status 2>/dev/null; then
        mv -f "$tmp" "$dst"; chmod 0644 "$dst"; echo "$dst"
    else
        rm -f "$tmp"; echo "-"
    fi
}

# Pasta de dados nova já nasce com a moldura do sistema, tema GTK e sem a
# tela de boas-vindas. Numa pasta existente só reaplica as preferências do
# b1n (se o app não estiver aberto).
seed_profile() { # pasta nome
    local dir="$1" name="$2" pf="$1/Default/Preferences"
    mkdir -p "$dir/Default"
    [[ -f "$dir/First Run" ]] || : > "$dir/First Run"
    if [[ -L "$dir/SingletonLock" ]]; then
        log "  $name está aberto; preferências mantidas"; return 0
    fi
    [[ -s "$pf" ]] || printf '{}\n' > "$pf"
    "${PT[@]}" json-set "$pf" browser.custom_chrome_frame false
    "${PT[@]}" json-set "$pf" extensions.theme.system_theme 1
    "${PT[@]}" json-set "$pf" browser.theme.color_scheme2 0
    "${PT[@]}" json-set "$pf" profile.name "\"$name\""
    "${PT[@]}" json-set "$pf" browser.check_default_browser false
    # corretor e páginas em português do Brasil (o dicionário vem na 1ª vez)
    "${PT[@]}" json-set "$pf" spellcheck.dictionaries '["pt-BR"]'
    "${PT[@]}" json-set "$pf" spellcheck.use_spelling_service false
    "${PT[@]}" json-set "$pf" browser.enable_spellchecking true
    "${PT[@]}" json-set "$pf" intl.accept_languages '"pt-BR,pt,en-US,en"'
    "${PT[@]}" json-set "$pf" intl.selected_languages '"pt-BR,pt,en-US,en"'
}

# Regras do lançador (scripts/lib/webapp_launcher.py), definidas antes de
# cada webapp: hosts que ficam no app (o resto abre no navegador padrão) e
# permissões liberadas sem perguntar.
P_BASE="notifications,clipboardReadWrite,clipboardSanitizedWrite"
P_VOZ="$P_BASE,audioCapture,videoCapture"
# EXTRA: opções a mais para o próximo webapp (--sem-login, --rota …)
regras() { # "hosts,..." "permissões" origem...
    MANTER="$1" PERMS="$2"; shift 2; ORIGENS=("$@"); EXTRA=()
}

# webapp slug "Nome" url "Categorias;" monograma selo ícone-do-tema...
webapp() {
    local slug="$1" name="$2" url="$3" cats="$4" mono="$5" badge="$6"; shift 6
    local dir="$WEB_DIR/$slug" icon="$ICON_DIR/$slug.svg" cls="$PREFIX$slug"
    local desk="$APPS_DIR/$PREFIX$slug.desktop" src o lanca=""
    seed_profile "$dir" "$name"
    src="$(theme_icon "$@")"
    local extra=() b
    if [[ "$src" == - && -n "${BRAND[$slug]:-}" ]]; then
        read -r -a b <<<"${BRAND[$slug]}"
        src="$(brand_icon "${b[0]}" "${b[1]}")"
        [[ "$src" == - ]] || extra=("--glifo=$(b1n_color "${b[2]}")")
    fi
    python3 "$B1N_PROJECT_ROOT/scripts/lib/webapp_icon.py" "$icon" "$src" "$mono" "$badge" "${extra[@]}"
    # --class dá à janela (X11) uma classe só deste app, que o painel liga ao
    # StartupWMClass; --ozone-platform=x11 garante isso também no GNOME
    # (Wayland), onde o Mutter desenha a mesma moldura do tema.
    if [[ " ${EXTRA[*]} " == *" --direto "* ]]; then
        # Sites atrás do Cloudflare (Claude, ChatGPT) recusam um Chrome com o
        # canal de automação ligado (navigator.webdriver fica true e a
        # verificação "Confirme que é humano" não sai nunca). Esses abrem o
        # Chrome direto; as permissões vão gravadas no perfil.
        lanca=""
        if [[ ! -L "$dir/SingletonLock" ]]; then
            for o in "${ORIGENS[@]}"; do "${PT[@]}" chrome-perms "$dir/Default/Preferences" "$o" "$PERMS"; done
        fi
    else
        # o lançador passa as regras ao Chrome pelo canal privado (pipe)
        lanca="\"python3\" \"$LAUNCHER\""
        [[ -n "$MANTER" ]] && lanca+=" --manter $MANTER"
        for o in "${EXTRA[@]}"; do lanca+=" \"$o\""; done
        for o in "${ORIGENS[@]}"; do lanca+=" --origem $o --permitir $PERMS"; done
        lanca+=" --"
    fi
    cat > "$desk" <<DESK
[Desktop Entry]
Type=Application
Version=1.0
Name=$name
Comment=$url (app web do b1n dark)
Exec=${lanca:+$lanca }"$BROWSER" "--user-data-dir=$dir" --class=$cls --ozone-platform=x11 --no-first-run --no-default-browser-check "--app=$url"
Icon=$icon
StartupWMClass=$cls
StartupNotify=true
Terminal=false
Categories=$cats
X-B1n-WebApp=true
DESK
    chmod 0644 "$desk"
    ok "$name$([[ "$src" == - ]] && echo ' (ícone com monograma)')"
}

mkdir -p "$APPS_DIR" "$ICON_DIR"
install -m 0755 "$B1N_PROJECT_ROOT/scripts/lib/webapp_launcher.py" "$LAUNCHER"
declare -A BRAND=(
    # arquivo do MoreWaita · SHA-256 · cor do logotipo (sem o quadro de fundo)
    [chatgpt]="chatgpt 88fe91fc8f8dffc6b9fe52f8fc0f4d157cb87da4aa7f1cea2ba0b1aab598321a #e1ebf7"
    [claude]="claude-desktop e4baa879bb616d9db631f36d7c8b477cb7886c8b180a21ca4813a85569371908 #da7453"
)
n=0
if [[ $IA -eq 1 ]]; then
    # direto: o Cloudflare do ChatGPT e do Claude barra o canal de automação
    regras chatgpt.com,openai.com "$P_VOZ" https://chatgpt.com
    EXTRA=(--direto)
    webapp chatgpt "ChatGPT" "https://chatgpt.com/" "Network;Utility;" Gp "" chatgpt openai
    regras claude.ai "$P_VOZ" https://claude.ai
    EXTRA=(--direto)
    webapp claude  "Claude"  "https://claude.ai/"   "Network;Utility;" Cl "" claude claude-desktop anthropic
    n=$((n + 2))
fi
if [[ $DISCORD -eq 1 ]]; then
    # o site oficial, sem o cliente Electron: notificações, chamadas e
    # compartilhamento de tela funcionam pelo Chrome
    regras discord.com,discordapp.com "$P_VOZ" https://discord.com
    webapp discord "Discord" "https://discord.com/app" "Network;Chat;InstantMessaging;" Dc "" \
        discord com.discordapp.Discord
    n=$((n + 1))
fi
# nome → identificador (sem acento, minúsculas, hífens)
slugify() { python3 -c 'import re, sys, unicodedata as u
t = u.normalize("NFKD", sys.argv[1]).encode("ascii", "ignore").decode().lower()
print(re.sub(r"[^a-z0-9]+", "-", t).strip("-"))' "$1"; }
# WhatsApp: um app por número, cada um com o próprio login (QR code) e a
# inicial do nome no canto do ícone
IFS=',' read -r -a LISTA_W <<<"$WHATS"
for nome in "${LISTA_W[@]}"; do
    nome="$(echo "$nome" | xargs)"; [[ -n "$nome" ]] || continue
    # todo link aberto no WhatsApp vai para o navegador normal
    regras "" "$P_VOZ" https://web.whatsapp.com
    EXTRA=(--sem-login)
    webapp "whatsapp-$(slugify "$nome")" "WhatsApp $nome" "https://web.whatsapp.com/" \
        "Network;Chat;InstantMessaging;" Wa "${nome:0:1}" whatsapp whatsapp-desktop com.ktechpit.whatsie
    n=$((n + 1))
done
if [[ $M365 -eq 1 ]]; then
    IFS=',' read -r -a LISTA <<<"$CONTAS"
    for conta in "${LISTA[@]}"; do
        conta="$(echo "$conta" | xargs)"; [[ -n "$conta" ]] || continue
        s="$(slugify "$conta")"
        regras outlook.office.com,outlook.office365.com,outlook.cloud.microsoft,outlook.live.com \
            "$P_BASE" https://outlook.office.com https://outlook.cloud.microsoft
        # link do Teams no e-mail desta empresa abre no Teams desta empresa
        EXTRA=(--rota teams.cloud.microsoft,teams.microsoft.com,teams.live.com "$APPS_DIR/${PREFIX}teams-$s.desktop")
        webapp "outlook-$s" "Outlook $conta" "https://outlook.office.com/mail/" \
            "Network;Office;Email;" Ol "${conta:0:1}" ms-outlook outlook solstice-microsoft-outlook
        regras teams.cloud.microsoft,teams.microsoft.com,teams.live.com \
            "$P_VOZ" https://teams.cloud.microsoft https://teams.microsoft.com
        webapp "teams-$s" "Teams $conta" "https://teams.cloud.microsoft/" \
            "Network;Chat;InstantMessaging;VideoConference;" Tm "${conta:0:1}" teams teams-for-linux solstice-microsoft-365-teams
        n=$((n + 2))
    done
fi
have update-desktop-database && update-desktop-database -q "$APPS_DIR" 2>/dev/null || true
# lista dos apps em segundo plano: só é criada (ou trocada, com a opção)
# para não desfazer o que você editou à mão
if [[ -n "$BG" || ! -f "$BG_FILE" ]]; then
    mkdir -p "${BG_FILE%/*}"
    {
        echo "# b1n dark — apps web que ficam abertos em segundo plano na barra do GNOME."
        echo "# Um por linha (nome do app web, aceita *; veja: scripts/webapps.sh --list)."
        echo "# Vale na próxima vez que você entrar na sessão."
        [[ "$BG" == - ]] || tr ',' '\n' <<<"${BG:-$BG_PADRAO}" | sed 's/^ *//; s/ *$//' | grep -v '^$'
    } > "$BG_FILE"
fi
if grep -qv '^#' "$BG_FILE" 2>/dev/null; then
    ok "em segundo plano na barra (GNOME): $(grep -v '^#' "$BG_FILE" | paste -sd, | sed 's/,/, /g')"
fi
ok "$n app(s) web no menu · na primeira vez, entre com a conta de cada um"
log "  dados: $WEB_DIR (um login por app; apague com: scripts/webapps.sh --purge)"
