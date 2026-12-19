#!/usr/bin/env bash
# shellcheck shell=bash
# ==========================================================================
# b1n dark — funções compartilhadas pelos scripts de instalação.
# Uso: source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# ==========================================================================

[[ -n "${B1N_COMMON_LOADED:-}" ]] && return 0
B1N_COMMON_LOADED=1

B1N_THEME_NAME="b1n-dark"
# shellcheck disable=SC2034  # usado pelos scripts que fazem source
B1N_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
B1N_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/b1n-dark"
B1N_MARK_BEGIN="/* >>> b1n-dark (gerenciado por debian-cinnamon-b1n-dark) >>> */"
B1N_MARK_END="/* <<< b1n-dark <<< */"
B1N_SH_MARK_BEGIN="# >>> b1n-dark (gerenciado por debian-cinnamon-b1n-dark) >>>"
B1N_SH_MARK_END="# <<< b1n-dark <<<"

# ---------------------------------------------------------------- saída ---
# B1N_COLOR=1: scripts chamados por outro script (com a saída indo para o log)
# continuam coloridos no terminal; o arquivo de log recebe o texto sem cores.
if [[ -t 1 || "${B1N_COLOR:-}" == 1 ]]; then
    export B1N_COLOR=1
    _c_dim=$'\e[2m'; _c_cyan=$'\e[36m'; _c_amber=$'\e[33m'; _c_red=$'\e[31m'
    _c_green=$'\e[32m'; _c_bold=$'\e[1m'; _c_off=$'\e[0m'
else
    _c_dim=""; _c_cyan=""; _c_amber=""; _c_red=""; _c_green=""; _c_bold=""; _c_off=""
fi

log()   { printf '%s[b1n]%s %s\n' "$_c_dim" "$_c_off" "$*"; }
step()  { printf '\n%s%s::%s %s%s\n' "$_c_bold" "$_c_cyan" "$_c_off$_c_bold" "$*" "$_c_off"; }
ok()    { printf '%s  ✓%s %s\n' "$_c_green" "$_c_off" "$*"; }
warn()  { printf '%s  !%s %s\n' "$_c_amber" "$_c_off" "$*" >&2; }
die()   { printf '%s  ✗%s %s\n' "$_c_red" "$_c_off" "$*" >&2; exit 1; }

have()  { command -v "$1" >/dev/null 2>&1; }

# -------------------------------------------------------------- desktop ---
# gnome ou cinnamon. B1N_DESKTOP força; senão vale a sessão em curso; fora de
# uma sessão (Central via pkexec, TTY), o desktop instalado.
b1n_desktop() {
    case "${B1N_DESKTOP:-}" in gnome|cinnamon) printf '%s' "$B1N_DESKTOP"; return 0 ;; esac
    case "${XDG_CURRENT_DESKTOP:-}" in
        *Cinnamon*) printf cinnamon; return 0 ;;
        *GNOME*)    printf gnome; return 0 ;;
    esac
    if command -v cinnamon >/dev/null 2>&1 && ! command -v gnome-shell >/dev/null 2>&1; then
        printf cinnamon
    else
        printf gnome
    fi
}

# Distribuição (ID do /etc/os-release): debian, zorin, ubuntu…
# B1N_OS_RELEASE troca o arquivo (testes).
b1n_distro() { ( . "${B1N_OS_RELEASE:-/etc/os-release}" 2>/dev/null; printf '%s' "${ID:-}" ); }
b1n_is_zorin() { [[ "$(b1n_distro)" == zorin ]]; }
b1n_is_mint()  { [[ "$(b1n_distro)" == linuxmint ]]; }
# Base Ubuntu (Linux Mint, Zorin, Ubuntu) ou Debian puro (Debian, LMDE).
b1n_ubuntu_based() { ( . "${B1N_OS_RELEASE:-/etc/os-release}" 2>/dev/null; [[ "${ID:-}" == ubuntu || "${ID_LIKE:-}" == *ubuntu* ]] ); }

# Botões das janelas: no Cinnamon o Muffin não tem "appmenu"; sem nada à
# esquerda, a barra do Muffin e a dos apps GTK ficam idênticas.
b1n_button_layout() {
    if [[ "$(b1n_desktop)" == cinnamon ]]; then printf ':minimize,maximize,close'
    else printf 'appmenu:minimize,maximize,close'; fi
}

# --------------------------------------------------------------- estilo ---
# Estilo geral (define os padrões de cores, fontes e painel):
#   b1n      (padrão) paleta Equilux, Iosevka, painel único embaixo
#   omarchy  (padrão no Linux Mint) o visual do Omarchy: paleta Europa,
#            JetBrainsMono Nerd Font em tudo e, no Cinnamon, barra fina no
#            topo (como a Waybar) com a dock embaixo
# Escolha: install.sh --estilo b1n|omarchy (ou B1N_ESTILO=...). Fica guardada.
# --cores, --mono, --ui-font e --layout explícitos continuam valendo.
b1n_estilo() {
    local c="${B1N_ESTILO:-}"
    [[ -n "$c" || ! -r "$B1N_STATE_DIR/estilo" ]] || c="$(head -n1 "$B1N_STATE_DIR/estilo")"
    case "$c" in b1n|omarchy) ;; *) if b1n_is_mint; then c=omarchy; else c=b1n; fi ;; esac
    printf '%s' "$c"
}
b1n_estilo_save() { mkdir -p "$B1N_STATE_DIR" && printf '%s\n' "$(b1n_estilo)" > "$B1N_STATE_DIR/estilo"; }

# --------------------------------------------------------------- fontes ---
# Fontes do próprio sistema (modo "sistema", padrão no Zorin OS): a fonte da
# interface e a monoespaçada que a distribuição configurou no GSettings. Vale
# o valor atual; se for uma fonte do b1n (de uma escolha anterior), volta ao
# padrão da distribuição. "Família Tamanho", ex.: "Inter 10".
b1n_sys_font_default() { # font-name|monospace-font-name
    local v="" p
    v="$(python3 -I -c 'import sys
from gi.repository import Gio
s = Gio.Settings.new("org.gnome.desktop.interface")
print(s.get_default_value(sys.argv[1]).get_string())' "$1" 2>/dev/null)" || v=""
    if [[ -z "$v" ]] && have gsettings; then
        # perfil do dconf vazio: o gsettings devolve o padrão da distribuição
        p="$(mktemp)"; v="$(DCONF_PROFILE="$p" gsettings get org.gnome.desktop.interface "$1" 2>/dev/null | tr -d "'")" || v=""
        rm -f "$p"
    fi
    printf '%s' "$v"
}
b1n_sys_font() { # font-name|monospace-font-name
    local v=""
    have gsettings && v="$(gsettings get org.gnome.desktop.interface "$1" 2>/dev/null | tr -d "'")" || v=""
    if [[ -z "$v" || "$v" =~ (Iosevka|Nerd\ Font|IBM\ Plex|JetBrains) ]]; then
        v="$(b1n_sys_font_default "$1")"
    fi
    if [[ -z "$v" ]]; then
        if [[ "$1" == font-name ]]; then v="Sans 10"; else v="Monospace 10"; fi
    fi
    printf '%s' "$v"
}
b1n_font_family() { local v="$1"; [[ "${v##* }" =~ ^[0-9.]+$ ]] && v="${v% *}"; printf '%s' "$v"; }
b1n_font_size()   { local s="${1##* }"; [[ "$s" =~ ^[0-9.]+$ ]] || s=10; printf '%s' "$s"; }

# Fonte monoespaçada da interface (painel, menus, títulos, terminal, código):
#   iosevka   (padrão) Iosevka Nerd Font: estreita, letras mais juntas
#   jetbrains          JetBrainsMono Nerd Font: a do Omarchy, mais larga
#   sistema            a monoespaçada da distribuição (padrão no Zorin OS); a
#                      barra, os menus e os títulos ficam na fonte da interface
# Escolha: install.sh --mono iosevka|jetbrains|sistema (ou B1N_MONO=...). Fica guardada
# em $B1N_STATE_DIR/mono-font e vale para as próximas execuções.
# Dentro dos apps continua a Adwaita Sans (padrão do GNOME).
B1N_MONO_JETBRAINS="JetBrainsMono Nerd Font"   # nome usado nos arquivos do repositório
b1n_mono_choice() {
    local c="${B1N_MONO:-}"
    [[ -n "$c" || ! -r "$B1N_STATE_DIR/mono-font" ]] || c="$(head -n1 "$B1N_STATE_DIR/mono-font")"
    case "$c" in jetbrains|iosevka|sistema) ;; *)
        if [[ "$(b1n_estilo)" == omarchy ]]; then c=jetbrains
        elif b1n_is_zorin; then c=sistema; else c=iosevka; fi ;;
    esac
    printf '%s' "$c"
}
# O Debian não empacota as Nerd Fonts: vêm da release oficial no GitHub,
# conferidas pelo SHA-256 publicado na mesma release.
B1N_NERD_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download"
B1N_FONTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
b1n_mono_setup() { # [iosevka|jetbrains] — sem argumento, a escolha guardada
    [[ -z "${1:-}" ]] || B1N_MONO="$1"
    B1N_MONO="$(b1n_mono_choice)"
    B1N_MONO_SIZE=10
    if [[ "$B1N_MONO" == sistema ]]; then
        local v; v="$(b1n_sys_font monospace-font-name)"
        B1N_MONO_FONT="$(b1n_font_family "$v")"
        B1N_MONO_SIZE="$(b1n_font_size "$v")"
        B1N_NERD_PKG=""; B1N_NERD_DIR=""; B1N_NERD_FILES=()
    elif [[ "$B1N_MONO" == jetbrains ]]; then
        B1N_MONO_FONT="JetBrainsMono Nerd Font"
        B1N_NERD_PKG="JetBrainsMono.tar.xz"
        B1N_NERD_DIR="$B1N_FONTS_DIR/JetBrainsMonoNerdFont"
        B1N_NERD_FILES=(--wildcards 'JetBrainsMonoNerdFont-*.ttf' 'OFL.txt')
        # o tamanho do terminal do Omarchy (Ghostty: font-size = 9, os 12 px dele)
        [[ "$(b1n_estilo)" != omarchy ]] || B1N_MONO_SIZE=9
    else
        B1N_MONO_FONT="Iosevka Nerd Font"
        B1N_NERD_PKG="Iosevka.tar.xz"
        B1N_NERD_DIR="$B1N_FONTS_DIR/IosevkaNerdFont"
        # só os pesos usados (o pacote completo tem ~80 arquivos)
        B1N_NERD_FILES=(IosevkaNerdFont-Regular.ttf IosevkaNerdFont-Italic.ttf IosevkaNerdFont-Medium.ttf
                        IosevkaNerdFont-SemiBold.ttf IosevkaNerdFont-Bold.ttf IosevkaNerdFont-BoldItalic.ttf LICENSE.md)
    fi
}
b1n_mono_setup
# Guarda a escolha para as próximas execuções (install, perfis, verificação).
b1n_mono_save() { mkdir -p "$B1N_STATE_DIR" && printf '%s\n' "$B1N_MONO" > "$B1N_STATE_DIR/mono-font"; }

# ---------------------------------------------------------------- cores ---
# Paleta: os arquivos do repositório trazem a base "azul" (grafite médio,
# destaque azul). A variação "equilux" (padrão) troca, nas cópias instaladas,
# para o cinza neutro do tema Equilux, com contraste baixo e seleção em cinza.
# A variação "europa" (padrão no estilo omarchy) usa as superfícies quase
# pretas e o destaque branco-gelo do tema Europa do Omarchy.
# Escolha: install.sh --cores equilux|azul|europa (ou B1N_CORES=...). Fica guardada.
b1n_cores_setup() { # [equilux|azul|europa]
    [[ -z "${1:-}" ]] || B1N_CORES="$1"
    local c="${B1N_CORES:-}"
    [[ -n "$c" || ! -r "$B1N_STATE_DIR/cores" ]] || c="$(head -n1 "$B1N_STATE_DIR/cores")"
    case "$c" in equilux|azul|europa) ;; *) if [[ "$(b1n_estilo)" == omarchy ]]; then c=europa; else c=equilux; fi ;; esac
    B1N_CORES="$c"
    B1N_PALETTE_SED="$B1N_PROJECT_ROOT/configs/palettes/$c.sed"
    [[ -f "$B1N_PALETTE_SED" ]] || B1N_PALETTE_SED=""
}
b1n_cores_setup
b1n_cores_save() { mkdir -p "$B1N_STATE_DIR" && printf '%s\n' "$B1N_CORES" > "$B1N_STATE_DIR/cores"; }

# Aplica a paleta escolhida em arquivos/diretórios já instalados.
b1n_palette_sed() { # arquivo|diretório...
    [[ -n "$B1N_PALETTE_SED" ]] || return 0
    local p
    for p in "$@"; do
        if [[ -d "$p" ]]; then
            find "$p" -type f \( -name '*.css' -o -name '*.qss' -o -name '*.svg' -o -name '*.conf' \
                -o -name '*.json' -o -name '*.js' \) -exec sed -i -f "$B1N_PALETTE_SED" {} + || true
        elif [[ -f "$p" ]]; then
            sed -i -f "$B1N_PALETTE_SED" "$p"
        fi
    done
}
# Uma cor da paleta base convertida para a escolhida (para o dconf).
b1n_color() { if [[ -n "$B1N_PALETTE_SED" ]]; then sed -f "$B1N_PALETTE_SED" <<<"$1"; else printf '%s\n' "$1"; fi; }

# Troca a fonte mono nos arquivos instalados (CSS, fontconfig, QSS, user.js…):
# o repositório traz JetBrainsMono Nerd Font; com --mono iosevka vira Iosevka.
# Com --mono sistema, a barra, os menus e os títulos (marcados com
# "ui-monospace" nos CSS) passam para a fonte da interface; com --ui-font
# sistema, a Adwaita Sans dos arquivos vira a fonte da interface.
_b1n_sed_esc() { local v="${1//\\/\\\\}"; v="${v//&/\\&}"; printf '%s' "${v//\//\\/}"; }
b1n_font_sed_args() {
    local ui; ui="$(_b1n_sed_esc "$(b1n_ui_font)")"
    if [[ "$B1N_MONO" == sistema ]]; then
        # GTK aceita a lista toda entre aspas; o St (Shell) só a primeira
        printf '%s\n' -e "s/\"$B1N_MONO_JETBRAINS\", \"\{0,1\}JetBrains Mono\"\{0,1\}, ui-monospace/\"$ui\", system-ui/g"
    fi
    if [[ "$(b1n_ui_choice)" == sistema ]]; then
        printf '%s\n' -e "s/Adwaita Sans/$ui/g"
    fi
    if [[ "$B1N_MONO_FONT" != "$B1N_MONO_JETBRAINS" ]]; then
        printf '%s\n' -e "s/$B1N_MONO_JETBRAINS/$(_b1n_sed_esc "$B1N_MONO_FONT")/g"
    fi
}
b1n_mono_sed() { # arquivo|diretório...
    local p args=()
    mapfile -t args < <(b1n_font_sed_args)
    [[ ${#args[@]} -gt 0 ]] || return 0
    for p in "$@"; do
        if [[ -d "$p" ]]; then
            grep -rlE --include='*.css' --include='*.qss' --include='*.conf' "$B1N_MONO_JETBRAINS|Adwaita Sans" "$p" 2>/dev/null \
                | while IFS= read -r f; do sed -i "${args[@]}" "$f"; done || true
        elif [[ -f "$p" ]]; then
            sed -i "${args[@]}" "$p"
        fi
    done
}

# Captura a lista antes do grep: com pipefail, "fc-list | grep -q" falha por
# SIGPIPE quando a fonte aparece cedo na lista (e a fonte parecia ausente).
b1n_has_font() { local l; l="$(fc-list : family 2>/dev/null)"; grep -qiF -- "$1" <<<"$l"; }

# Fonte da interface dos apps (menus, botões, listas, diálogos, Arquivos/Nemo):
#   aile (padrão) Iosevka Aile: a versão proporcional da Iosevka, 10 pt
#   plex          IBM Plex Sans (pacote fonts-ibm-plex), 10 pt
#   mono          a mesma monoespaçada do painel e do terminal (--mono), 10 pt
#   sans          Adwaita Sans (GNOME 48), 11 pt; sem ela, Inter ou Cantarell
#   sistema       a fonte da interface da distribuição, no tamanho dela
#                 (padrão no Zorin OS: Inter)
# Escolha: install.sh --ui-font aile|plex|mono|sans|sistema (ou B1N_UI=...). Fica
# guardada. Se a fonte escolhida não estiver instalada (ex.: tela de login,
# que roda como outro usuário), cai na sans.
B1N_AILE_FONT="Iosevka Aile"
B1N_AILE_DIR="$B1N_FONTS_DIR/IosevkaAile"
B1N_AILE_URL="https://github.com/be5invis/Iosevka/releases/latest/download"
B1N_PLEX_FONT="IBM Plex Sans"
b1n_ui_choice() {
    local c="${B1N_UI:-}"
    [[ -n "$c" || ! -r "$B1N_STATE_DIR/ui-font" ]] || c="$(head -n1 "$B1N_STATE_DIR/ui-font")"
    case "$c" in aile|plex|mono|sans|sistema) ;; *)
        # o Omarchy deixa os apps GTK na fonte padrão do GNOME (Adwaita Sans 11);
        # a JetBrains Mono fica no terminal, na barra e nos títulos
        if [[ "$(b1n_estilo)" == omarchy ]]; then c=sans
        elif b1n_is_zorin; then c=sistema; else c=aile; fi ;;
    esac
    printf '%s' "$c"
}
b1n_ui_save() { mkdir -p "$B1N_STATE_DIR" && printf '%s\n' "$(b1n_ui_choice)" > "$B1N_STATE_DIR/ui-font"; }
# família desejada pela escolha (instalada ou não)
b1n_ui_wanted() {
    case "$(b1n_ui_choice)" in
        aile) printf '%s' "$B1N_AILE_FONT" ;;
        plex) printf '%s' "$B1N_PLEX_FONT" ;;
        mono) printf '%s' "$B1N_MONO_FONT" ;;
        sistema) b1n_font_family "$(b1n_sys_font font-name)" ;;
        *)    printf '' ;;
    esac
}
b1n_ui_font() {
    local f; f="$(b1n_ui_wanted)"
    if [[ -n "$f" ]] && b1n_has_font "$f"; then printf '%s' "$f"; return 0; fi
    # mono sem a Nerd Font (download falhou): a JetBrains Mono do apt
    if [[ "$(b1n_ui_choice)" == mono ]] && b1n_has_font "JetBrains Mono"; then printf 'JetBrains Mono'; return 0; fi
    for f in "Adwaita Sans" "Inter" "Cantarell" "DejaVu Sans"; do
        b1n_has_font "$f" && { printf '%s' "$f"; return 0; }
    done
    printf 'Sans'
}
b1n_ui_size() {
    if [[ "$(b1n_ui_choice)" == sistema ]]; then b1n_font_size "$(b1n_sys_font font-name)"; return 0; fi
    case "$(b1n_ui_font)" in "Adwaita Sans"|Inter|Cantarell|"DejaVu Sans"|Sans) printf '11' ;; *) printf '10' ;; esac
}

# Baixa a Iosevka Aile (release oficial da Iosevka, SHA-256 conferido) só com
# os pesos usados. Retorna 1 sem mexer em nada se algo falhar.
b1n_install_aile() {
    local dest="$B1N_AILE_DIR" tmp name
    have curl && have sha256sum && have python3 || return 1
    tmp="$(mktemp -d)"
    if ! curl -fsSL --retry 2 --max-time 60 -o "$tmp/sha.txt" "$B1N_AILE_URL/SHA-256.txt"; then
        rm -rf "$tmp"; return 1
    fi
    name="$(awk '$2 ~ /^PkgTTF-IosevkaAile-[0-9.]+\.zip$/ { print $2; exit }' "$tmp/sha.txt")"
    if [[ -z "$name" ]] || ! curl -fsSL --retry 2 --max-time 600 -o "$tmp/$name" "$B1N_AILE_URL/$name" \
        || ! (cd "$tmp" && grep " $name\$" sha.txt | sha256sum -c --status); then
        rm -rf "$tmp"; return 1
    fi
    mkdir -p "$dest"
    if ! python3 -I -c '
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
for w in ("Regular", "Italic", "Medium", "SemiBold", "Bold", "BoldItalic"):
    z.extract("IosevkaAile-%s.ttf" % w, sys.argv[2])
' "$tmp/$name" "$dest"; then
        rm -rf "$tmp"; return 1
    fi
    : > "$dest/.b1n-dark"
    rm -rf "$tmp"
    fc-cache -f "$dest" >/dev/null 2>&1 || true
}

# Baixa a Nerd Font escolhida para a pasta do usuário (vale também para
# os apps Flatpak). Retorna 1 sem mexer em nada se o download ou o SHA-256 falhar.
b1n_install_nerd_font() {
    local dest="${1:-$B1N_NERD_DIR}" tmp sum
    have curl && have tar && have sha256sum || return 1
    tmp="$(mktemp -d)"
    if ! curl -fsSL --retry 2 --max-time 600 -o "$tmp/f.tar.xz" "$B1N_NERD_URL/$B1N_NERD_PKG" \
        || ! curl -fsSL --retry 2 --max-time 60 -o "$tmp/sha.txt" "$B1N_NERD_URL/SHA-256.txt"; then
        rm -rf "$tmp"; return 1
    fi
    sum="$(awk -v p="$B1N_NERD_PKG" '$2 == p { print $1 }' "$tmp/sha.txt")"
    if [[ -z "$sum" || "$(sha256sum "$tmp/f.tar.xz" | cut -d' ' -f1)" != "$sum" ]]; then
        rm -rf "$tmp"; return 1
    fi
    mkdir -p "$dest"
    if ! tar -xJf "$tmp/f.tar.xz" -C "$dest" "${B1N_NERD_FILES[@]}"; then
        rm -rf "$tmp"; return 1
    fi
    : > "$dest/.b1n-dark"   # marca: o uninstall.sh só remove a pasta que ele mesmo criou
    rm -rf "$tmp"
    fc-cache -f "$dest" >/dev/null 2>&1 || true
}

# ------------------------------------------------------------------ log ---
# Cada execução grava um log completo (com a saída de apt, flatpak, curl…):
#   usuário: ~/.local/state/b1n-dark/logs/AAAAMMDD-HHMMSS-NOME.log
#   root sem log herdado (Central via pkexec): /var/log/b1n-dark/
# O link "ultimo.log" aponta para o mais recente. Um script chamado por outro
# (B1N_LOG_FILE já definido) escreve no mesmo arquivo, só com um cabeçalho.
B1N_EXIT_HOOKS=()
B1N_LOG_PID=""

b1n_on_exit() { B1N_EXIT_HOOKS+=("$1"); trap '_b1n_exit $?' EXIT; }

_b1n_exit() {
    local rc="$1" h
    for h in "${B1N_EXIT_HOOKS[@]}"; do eval "$h" || true; done
    if [[ -n "$B1N_LOG_PID" ]]; then
        printf '\n[%s] fim de %s · código de saída %s\n' "$(date '+%F %T')" "${B1N_LOG_NAME:-}" "$rc"
        printf 'log: %s\n' "$B1N_LOG_FILE"
        exec 1>&- 2>&-
        local _   # espera o tee gravar o fim, sem travar se algo segurar a saída
        for _ in $(seq 1 50); do kill -0 "$B1N_LOG_PID" 2>/dev/null || break; sleep 0.1; done
    fi
    return "$rc"
}

# Informações do sistema para o cabeçalho do log e para o relatório.
# Texto com largura fixa contando caracteres (o printf %-Ns conta bytes e
# desalinha rótulos com acento).
b1n_pad() { printf '%s%*s' "$1" $(( $2 > ${#1} ? $2 - ${#1} : 0 )) ''; }

_b1n_kv() { # rótulo formato args… (alinha rótulos com acento)
    local l="$1"; shift
    # shellcheck disable=SC2059
    printf '%s%*s ' "$l" $((14 - ${#l})) ''; printf "$@"
}
b1n_sysinfo() {
    local t v
    printf 'b1n dark %s' "$(cat "$B1N_PROJECT_ROOT/VERSION" 2>/dev/null || echo '?')"
    v="$(git -C "$B1N_PROJECT_ROOT" rev-parse --short HEAD 2>/dev/null || true)"
    [[ -n "$v" ]] && printf ' (git %s)' "$v"
    printf '\n'
    _b1n_kv "data" '%s\n' "$(date '+%F %T %z')"
    if [[ -r /etc/os-release ]]; then
        _b1n_kv "sistema" '%s (debian_version %s)\n' \
            "$(. /etc/os-release; echo "${PRETTY_NAME:-?}")" "$(cat /etc/debian_version 2>/dev/null || echo -)"
    fi
    _b1n_kv "kernel/arq" '%s · %s\n' "$(uname -r)" "$(dpkg --print-architecture 2>/dev/null || uname -m)"
    _b1n_kv "usuário" '%s (uid %s)\n' "$(id -un)" "$EUID"
    _b1n_kv "sessão" 'tipo=%s desktop=%s wayland=%s display=%s\n' "${XDG_SESSION_TYPE:--}" \
        "${XDG_CURRENT_DESKTOP:--}" "${WAYLAND_DISPLAY:--}" "${DISPLAY:--}"
    _b1n_kv "idioma" '%s\n' "${LANG:--}"
    v="$(timeout 5 gnome-shell --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | head -1 || true)"
    _b1n_kv "gnome-shell" '%s\n' "${v:-ausente}"
    v="$( (timeout 5 qtpaths6 --qt-version || timeout 5 /usr/lib/qt6/bin/qtpaths6 --qt-version || timeout 5 qtpaths --qt-version) 2>/dev/null | head -1 || true)"
    _b1n_kv "qt" '%s\n' "${v:-?}"
    for t in firefox-esr firefox google-chrome-stable; do
        if have "$t"; then _b1n_kv "$t" '%s\n' "$(timeout 10 "$t" --version 2>/dev/null | head -1 || echo '?')"; fi
    done
    local miss=()
    for t in gnome-shell gnome-extensions dconf dbus-send gsettings flatpak \
             python3 curl fc-cache qt5ct qt6ct; do
        have "$t" || miss+=("$t")
    done
    _b1n_kv "ferramentas" '%s\n' "${miss[*]:+ausentes: }${miss[*]:-todas presentes}"
    _b1n_kv "disco" '%s livres no HOME · %s livres em /\n' \
        "$(df -h --output=avail "$HOME" 2>/dev/null | tail -1 | tr -d ' ')" \
        "$(df -h --output=avail / 2>/dev/null | tail -1 | tr -d ' ')"
}

# b1n_log_start NOME [args do script] — passa a gravar toda a saída no log.
b1n_log_start() {
    B1N_LOG_NAME="$1"; shift
    # registra no log qual comando derrubou o script, e em que linha
    trap 'printf "%s  ✗ falhou: %s (código %s, %s linha %s)%s\n" "$_c_red" "$BASH_COMMAND" "$?" "${BASH_SOURCE[0]##*/}" "$LINENO" "$_c_off" >&2' ERR
    if [[ -n "${B1N_LOG_FILE:-}" && -w "${B1N_LOG_FILE}" ]]; then
        printf '\n========== %s · %s ==========\n' "$B1N_LOG_NAME" "$(date '+%F %T')"
        printf 'comando: %s %s\n' "$0" "$*"
        return 0
    fi
    local dir
    if [[ $EUID -eq 0 ]]; then dir=/var/log/b1n-dark; else dir="$B1N_STATE_DIR/logs"; fi
    mkdir -p "$dir" 2>/dev/null || return 0
    B1N_LOG_FILE="$dir/$(date +%Y%m%d-%H%M%S)-$B1N_LOG_NAME.log"
    export B1N_LOG_FILE
    {
        printf '========== %s ==========\n' "$B1N_LOG_NAME"
        printf 'comando: %s %s\n' "$0" "$*"
        b1n_sysinfo
        printf '==========================================\n'
    } > "$B1N_LOG_FILE" 2>&1
    ln -sfn "$(basename "$B1N_LOG_FILE")" "$dir/ultimo.log"
    # mantém os 40 logs mais recentes
    find "$dir" -maxdepth 1 -name '*.log' -type f -printf '%T@ %p\n' 2>/dev/null \
        | sort -rn | tail -n +41 | cut -d' ' -f2- | xargs -r rm -f
    # terminal: saída normal · arquivo: sem códigos de cor e sem barras de progresso
    exec > >(tee >(sed -u -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/.*\r\(.\)/\1/' -e 's/\r$//' >> "$B1N_LOG_FILE")) 2>&1
    B1N_LOG_PID=$!
    trap '_b1n_exit $?' EXIT
    log "log desta execução: $B1N_LOG_FILE"
}

# Executa como root (direto se já for root, senão via sudo).
as_root() {
    if [[ $EUID -eq 0 ]]; then "$@"; else sudo "$@"; fi
}

# ------------------------------------------------- blocos gerenciados ---
# Remove o bloco b1n-dark de um arquivo (se existir). Apaga o arquivo se
# ele ficar vazio. Marcadores opcionais em $2/$3 (padrão: comentários CSS).
strip_block() {
    local file="$1" b="${2:-$B1N_MARK_BEGIN}" e="${3:-$B1N_MARK_END}"
    [[ -f "$file" ]] || return 0
    local tmp
    tmp="$(mktemp)"
    awk -v b="$b" -v e="$e" '
        $0 == b { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip   { print }
    ' "$file" > "$tmp"
    # remove linhas em branco no fim
    sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$tmp"
    if [[ -s "$tmp" ]] && grep -q '[^[:space:]]' "$tmp"; then
        cat "$tmp" > "$file"
    else
        rm -f "$file"
    fi
    rm -f "$tmp"
}

# Substitui (idempotente) o bloco b1n-dark de um arquivo pelo conteúdo dos
# arquivos-fonte informados.
write_block() {
    local file="$1"; shift
    _write_block "$file" "$B1N_MARK_BEGIN" "$B1N_MARK_END" "$@"
}

# Idem, com marcadores de shell (# ...), para arquivos de shell.
write_shell_block() {
    local file="$1"; shift
    _write_block "$file" "$B1N_SH_MARK_BEGIN" "$B1N_SH_MARK_END" "$@"
}
strip_shell_block() { strip_block "$1" "$B1N_SH_MARK_BEGIN" "$B1N_SH_MARK_END"; }

_write_block() {
    local file="$1" b="$2" e="$3"; shift 3
    mkdir -p "$(dirname "$file")"
    strip_block "$file" "$b" "$e"
    local sep=""
    [[ -s "$file" ]] && sep=$'\n'
    {
        printf '%s' "$sep"
        printf '%s\n' "$b"
        cat "$@"
        printf '%s\n' "$e"
    } >> "$file"
}

# ------------------------------------------------------------- backups ---
# Guarda o estado original de um arquivo UMA vez (primeira instalação).
# Se o arquivo não existia, registra um marcador ".absent".
backup_once() {
    local src="$1" name="$2" root="${3:-}"
    mkdir -p "$B1N_STATE_DIR/backup"
    local dst="$B1N_STATE_DIR/backup/$name"
    [[ -e "$dst" || -e "$dst.absent" ]] && return 0
    if [[ -n "$root" ]]; then
        if as_root test -f "$src"; then as_root cat "$src" > "$dst"; else : > "$dst.absent"; fi
    else
        if [[ -f "$src" ]]; then cp -a "$src" "$dst"; else : > "$dst.absent"; fi
    fi
}

# Restaura o que backup_once guardou.
restore_backup() {
    local dst="$1" name="$2" root="${3:-}"
    local bk="$B1N_STATE_DIR/backup/$name"
    if [[ -e "$bk" ]]; then
        if [[ -n "$root" ]]; then as_root install -D -m 0644 "$bk" "$dst"; else install -D -m 0644 "$bk" "$dst"; fi
        rm -f "$bk"; return 0
    elif [[ -e "$bk.absent" ]]; then
        if [[ -n "$root" ]]; then as_root rm -f "$dst"; else rm -f "$dst"; fi
        rm -f "$bk.absent"; return 0
    fi
    return 1
}

# ------------------------------------------------------------- Flatpak ---
# Permissões e variáveis que fazem apps Flatpak seguirem o b1n dark.
# Observação: caminhos sob /usr são reservados pelo Flatpak e não podem ser
# expostos ao sandbox; por isso o tema também é copiado para ~/.themes.
b1n_flatpak_override_args() {
    local -a args=(
        --filesystem="~/.themes:ro"
        --filesystem="~/.icons:ro"
        --filesystem="xdg-data/themes:ro"
        --filesystem="xdg-data/icons:ro"
        --filesystem="xdg-config/gtk-3.0:ro"
        --filesystem="xdg-config/gtk-4.0:ro"
        --filesystem="xdg-config/fontconfig:ro"
        # Qt em sandbox (OBS, Telegram…) segue a escala do GNOME, como no host
        --env=QT_ENABLE_HIGHDPI_SCALING=1
        --env=QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
        --env=QT_AUTO_SCREEN_SCALE_FACTOR=0
    )
    if [[ "${B1N_FLATPAK_GTK_THEME_ENV:-1}" == "1" ]]; then
        args+=(--env=GTK_THEME="$B1N_THEME_NAME")
    fi
    printf '%s\n' "${args[@]}"
}

# Apps Flatpak que rodam em X11 (XWayland) para o GNOME desenhar a moldura
# reta do b1n: no Wayland eles mesmos desenham uma moldura arredondada.
# Ficam de fora os que desenham a própria barra também em X11 (Discord,
# Telegram) e o OBS, que perde a captura de tela do PipeWire em X11.
# Formato: ID|variável=valor (diz ao toolkit do app para usar X11)
# shellcheck disable=SC2034  # usado por install.sh e uninstall.sh
B1N_FLATPAK_X11_APPS=(
    "com.github.IsmaelMartinez.teams_for_linux|XDG_SESSION_TYPE=x11"
)

# Verifica sistema Debian (ou derivado); só avisa se não for.
check_debian() {
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        if [[ "${ID:-}" != "debian" && "${ID_LIKE:-}" != *debian* ]]; then
            warn "Sistema '${PRETTY_NAME:-desconhecido}' não é Debian; prosseguindo mesmo assim."
        fi
    fi
}
