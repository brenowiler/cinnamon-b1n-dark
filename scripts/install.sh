#!/usr/bin/env bash
# ==========================================================================
# b1n dark — instalador do tema para GNOME ou Cinnamon (Debian 13, Linux Mint
# 22+ Cinnamon ou Zorin OS 18). Idempotente.
#
# Uso: scripts/install.sh [opções]
#
#   --with-apps     antes do tema, roda scripts/setup-apps.sh (atualização do
#                   sistema, Flatpak + Flathub, aplicativos e tela de login)
#   --estilo E      b1n (padrão) ou omarchy (padrão no Linux Mint: paleta
#                   Europa, JetBrainsMono Nerd Font em tudo, barra reta no
#                   topo como a Waybar + dock sólida embaixo, no GNOME e no
#                   Cinnamon).
#                   Define os padrões de --cores, --mono, --ui-font e
#                   --layout. Fica guardada.
#   --layout MODO   mac (padrão: barra fina no topo + dock embaixo)
#                   ou keep (mantém a dock e os favoritos como estão);
#                   no Cinnamon também omarchy (topo + dock)
#   --no-layout     o mesmo que --layout keep
#   --mono FONTE    fonte monoespaçada do painel, menus, títulos e terminal:
#                   iosevka (padrão: Iosevka Nerd Font, estreita), jetbrains
#                   (JetBrainsMono Nerd Font, a do Omarchy) ou sistema (a do
#                   Zorin/distribuição; painel e títulos na fonte da
#                   interface). Fica guardada.
#   --cores PALETA  equilux (padrão: cinza neutro do tema Equilux, contraste
#                   baixo, seleção em cinza), azul (grafite médio, destaque
#                   azul) ou europa (o tema Europa do Omarchy: quase preto,
#                   destaque branco-gelo). Cantos retos e botões — □ × nas duas. Fica guardada.
#   --ui-font MODO  fonte dos apps: aile (padrão: Iosevka Aile, a Iosevka
#                   proporcional), plex (IBM Plex Sans), mono (a mesma do
#                   terminal), sans (Adwaita Sans) ou sistema (a da
#                   distribuição, ex.: Inter no Zorin). Fica guardada.
#   --fontes sistema  atalho para --ui-font sistema --mono sistema (padrão
#                   no Zorin OS: mantém as fontes do próprio Zorin)
#   --icons TEMA    papirus-grey (padrão: Papirus com pastas cinza, visual
#                   plano, neutro e corporativo; pacote do Debian),
#                   elementary-grey (elementary, documentos com cara de
#                   Office, pastas cinza), colloid-grey (Colloid escuro,
#                   apps em quadrados arredondados, pastas cinza; baixado
#                   do GitHub), papirus (pastas petróleo), kora
#                   (Kora, pastas azuis), kora-grey (Kora com pastas cinza),
#                   nordzy-teal (Nordzy escuro, pastas petróleo) ou nordzy
#                   (pastas azul Nord)
#   --no-gnome      não aplica Shell, dock, terminal e fundo do GNOME
#                   (no Cinnamon: painel, Muffin, terminal e fundo)
#   --desktop D     gnome ou cinnamon (padrão: o da sessão em curso)
#   --no-wallpaper  mantém o papel de parede atual
#   --keep-power    não mexe na energia (suspensão, tela)
#   --no-sefaz      GNOME: não instala o Monitor SEFAZ (bandeira na barra)
#   --no-flatpak    não aplica overrides do Flatpak
#   --no-gtk-env    não define GTK_THEME=b1n-dark nos apps Flatpak
#   --no-profiles   não aplica perfis visuais dos apps (VS Code, Chrome…)
#   --no-root       nunca pede privilégios (usado pela Central de Instalação,
#                   que executa a parte de sistema via pkexec)
#   -h, --help      mostra esta ajuda
#
# Rode como seu usuário, dentro da sessão GNOME ou Cinnamon (o sudo é pedido só quando
# necessário). Pode ser executado várias vezes: sempre converge para o mesmo
# estado. Reverter: scripts/uninstall.sh
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

WITH_APPS=0
DO_GNOME=1
DO_FLATPAK=1
DO_PROFILES=1
NO_ROOT=0
LAYOUT="${LAYOUT:-mac}"
ICONS="${ICONS:-papirus-grey}"
GNOME_ARGS=()
SEFAZ_ARGS=()
B1N_ARGS=("$@")

usage() { sed -n '3,59p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --with-apps)    WITH_APPS=1 ;;
        --layout)       LAYOUT="${2:?informe mac, omarchy ou keep}"; shift ;;
        --estilo)       ESTILO_OPT="${2:?informe b1n ou omarchy}"; shift ;;
        --no-layout)    LAYOUT=keep ;;
        --icons)        ICONS="${2:?informe o tema}"; shift ;;
        --ui-font)      export B1N_UI="${2:?informe aile, plex, mono, sans ou sistema}"; shift ;;
        --fontes)       [[ "${2:-}" == sistema ]] || die "--fontes aceita sistema."
                        export B1N_UI=sistema; MONO_OPT=sistema; shift ;;
        --cores)        CORES_OPT="${2:?informe equilux, azul ou europa}"; shift ;;
        --mono)         MONO_OPT="${2:?informe iosevka, jetbrains ou sistema}"; shift ;;
        --desktop)      export B1N_DESKTOP="${2:?informe gnome ou cinnamon}"; shift ;;
        --no-gnome|--no-xfce|--no-plasma) DO_GNOME=0 ;;
        --no-wallpaper) GNOME_ARGS+=(--no-wallpaper) ;;
        --keep-power)   GNOME_ARGS+=(--keep-power) ;;
        --no-sefaz)     SEFAZ_ARGS+=(--no-sefaz) ;;
        --no-flatpak)   DO_FLATPAK=0 ;;
        --no-gtk-env)   export B1N_FLATPAK_GTK_THEME_ENV=0 ;;
        --no-profiles)  DO_PROFILES=0 ;;
        --no-root)      NO_ROOT=1 ;;
        -h|--help)      usage; exit 0 ;;
        *) usage; die "Opção desconhecida: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "Não rode como root. Execute como seu usuário: o sudo será pedido quando preciso."
[[ $LAYOUT == mac || $LAYOUT == keep || $LAYOUT == omarchy ]] || die "--layout aceita mac, omarchy ou keep."
# --estilo troca os padrões: as escolhas guardadas de cores e fontes saem
# (as dadas nesta mesma linha de comando continuam valendo)
if [[ -n "${ESTILO_OPT:-}" ]]; then
    [[ $ESTILO_OPT == b1n || $ESTILO_OPT == omarchy ]] || die "--estilo aceita b1n ou omarchy."
    export B1N_ESTILO="$ESTILO_OPT"
    rm -f "$B1N_STATE_DIR/cores" "$B1N_STATE_DIR/mono-font" "$B1N_STATE_DIR/ui-font"
    # common.sh já calculou cores e fonte com o estilo anterior: refaz
    unset B1N_MONO B1N_CORES
fi
b1n_estilo_save
[[ -z "${MONO_OPT:-}" || $MONO_OPT == iosevka || $MONO_OPT == jetbrains || $MONO_OPT == sistema ]] \
    || die "--mono aceita iosevka, jetbrains ou sistema."
b1n_mono_setup "${MONO_OPT:-}"
b1n_mono_save
[[ -z "${CORES_OPT:-}" || $CORES_OPT == equilux || $CORES_OPT == azul || $CORES_OPT == europa ]] \
    || die "--cores aceita equilux, azul ou europa."
b1n_cores_setup "${CORES_OPT:-}"
b1n_cores_save
case "${B1N_UI:-}" in ""|aile|plex|mono|sans|sistema) ;; *) die "--ui-font aceita aile, plex, mono, sans ou sistema." ;; esac
b1n_ui_save
b1n_log_start install "${B1N_ARGS[@]}"

# Partes que podem falhar sem impedir as seguintes (resumo no final).
declare -A PART=()
PART_ORDER=()
run_part() { # nome comando...
    local name="$1"; shift
    PART_ORDER+=("$name")
    if "$@"; then PART[$name]=ok; else PART[$name]="FALHOU ($?)"; warn "$name falhou; seguindo com o resto"; fi
}
check_debian
DESKTOP="$(b1n_desktop)"
export B1N_DESKTOP="$DESKTOP"
case "$DESKTOP" in
    cinnamon) [[ "${XDG_CURRENT_DESKTOP:-}" == *Cinnamon* ]] \
                  || warn "Sessão atual não é Cinnamon (${XDG_CURRENT_DESKTOP:-desconhecida}): o painel e a moldura valem quando você entrar nele." ;;
    *)        [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]] \
                  || warn "Sessão atual não é GNOME (${XDG_CURRENT_DESKTOP:-desconhecida}): barra e dock do GNOME valem quando você entrar nele." ;;
esac
log "desktop: $DESKTOP"

ROOT="$B1N_PROJECT_ROOT"
SRC_THEME="$ROOT/themes/$B1N_THEME_NAME"
[[ -f "$SRC_THEME/index.theme" ]] || die "Tema GTK não encontrado em $SRC_THEME"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "$B1N_STATE_DIR"

# ------------------------------------------------------------ 1. apps ---
if [[ $WITH_APPS -eq 1 ]]; then
    step "Provisionando sistema e aplicativos (setup-apps.sh)"
    run_part "sistema e aplicativos" as_root env B1N_DESKTOP="$DESKTOP" B1N_LOG_FILE="${B1N_LOG_FILE:-}" B1N_COLOR="${B1N_COLOR:-}" \
        bash "$ROOT/scripts/setup-apps.sh" --target-user "${USER:-$(id -un)}"
fi

# ---------------------------------------------------------- 2. fontes ---
step "Verificando fontes"
missing_fonts=()
# captura antes do grep: com pipefail, "fc-list | grep -q" falha por SIGPIPE
font_list="$(fc-list : family 2>/dev/null || true)"
grep -qi "JetBrains Mono" <<<"$font_list" || missing_fonts+=(fonts-jetbrains-mono)
# JetBrainsMono Nerd Font (a do Omarchy): o Debian não empacota; vem da
# release oficial das Nerd Fonts, conferida por SHA-256, para a pasta do usuário
if [[ "$B1N_MONO" == sistema ]]; then
    ok "mono do sistema: $B1N_MONO_FONT $B1N_MONO_SIZE"
elif grep -qiF "$B1N_MONO_FONT" <<<"$font_list"; then
    ok "$B1N_MONO_FONT presente"
elif b1n_install_nerd_font; then
    ok "$B1N_MONO_FONT instalada em ${B1N_NERD_DIR/#$HOME/\~}"
else
    warn "não consegui baixar a $B1N_MONO_FONT (sem internet?); por enquanto fica a JetBrains Mono. Rode o install.sh de novo depois."
fi
# fonte dos apps (--ui-font)
case "$(b1n_ui_choice)" in
    aile)
        if grep -qiF "$B1N_AILE_FONT" <<<"$font_list"; then ok "$B1N_AILE_FONT presente"
        elif b1n_install_aile; then ok "$B1N_AILE_FONT instalada em ${B1N_AILE_DIR/#$HOME/\~}"
        else warn "não consegui baixar a $B1N_AILE_FONT (sem internet?); por enquanto os apps ficam na Adwaita Sans."; fi ;;
    plex)
        grep -qiF "$B1N_PLEX_FONT" <<<"$font_list" || missing_fonts+=(fonts-ibm-plex) ;;
    sistema)
        ok "interface do sistema: $(b1n_ui_font) $(b1n_ui_size)" ;;
esac
if [[ ${#missing_fonts[@]} -gt 0 ]]; then
    if [[ $NO_ROOT -eq 1 ]]; then
        warn "Fontes ausentes (${missing_fonts[*]}); instale a etapa 'base' na Central."
    elif have apt-get; then
        log "Instalando: ${missing_fonts[*]}"
        if [[ -t 0 ]]; then
            as_root apt-get install -y "${missing_fonts[@]}" || warn "Falha ao instalar fontes; usando as do sistema."
        else   # sem terminal: não fica esperando senha
            sudo -n apt-get install -y "${missing_fonts[@]}" 2>/dev/null \
                || warn "Sem terminal para o sudo; instale: sudo apt install ${missing_fonts[*]}"
        fi
    fi
else
    ok "JetBrains Mono e $(b1n_ui_font) presentes"
fi

# ------------------------------------------------------- 3. tema GTK ---
# Apps GTK (Firefox, Chrome, GIMP, apps GNOME e Flatpak) com o mesmo visual.
step "Tema GTK 3/4, GNOME Shell, Cinnamon e Muffin"
mkdir -p "$HOME/.themes"
tmp="$(mktemp -d "$HOME/.themes/.b1n-XXXXXX")"
cp -a "$SRC_THEME/." "$tmp/"
chmod -R u=rwX,go=rX "$tmp"
rm -rf "${HOME:?}/.themes/${B1N_THEME_NAME:?}"
mv "$tmp" "$HOME/.themes/$B1N_THEME_NAME"
b1n_mono_sed "$HOME/.themes/$B1N_THEME_NAME"
b1n_palette_sed "$HOME/.themes/$B1N_THEME_NAME"
ok "$HOME/.themes/$B1N_THEME_NAME"

# ----------------------------------------------------- 4. fontconfig ---
step "Tipografia (fontconfig)"
install -D -m 0644 "$ROOT/configs/fontconfig/99-b1n-typography.conf" "$CFG/fontconfig/conf.d/99-b1n-typography.conf"
b1n_mono_sed "$CFG/fontconfig/conf.d/99-b1n-typography.conf"
# Estilo Omarchy: sans-serif e serif como no Omarchy (Liberation Sans/Serif,
# as métricas de Arial e Times), para sites e documentos saírem iguais
if [[ "$(b1n_estilo)" == omarchy ]]; then
    python3 - "$CFG/fontconfig/conf.d/99-b1n-typography.conf" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
sans = "<family>sans-serif</family>\n    <prefer>\n"
if sans + "      <family>Liberation Sans</family>" not in s:
    s = s.replace(sans, sans + "      <family>Liberation Sans</family>\n", 1)
serif = ('  <alias binding="strong">\n    <family>serif</family>\n    <prefer>\n'
         '      <family>Liberation Serif</family>\n      <family>DejaVu Serif</family>\n'
         '    </prefer>\n  </alias>\n')
if "<family>serif</family>" not in s:
    s = s.replace("  <alias binding=\"strong\">\n    <family>system-ui</family>", serif + "  <alias binding=\"strong\">\n    <family>system-ui</family>", 1)
open(p, "w", encoding="utf-8").write(s)
PY
fi
ok "$CFG/fontconfig/conf.d/99-b1n-typography.conf"
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi

# --------------------------------------------- 5. CSS de usuário GTK ---
step "CSS de usuário GTK 3/4 (cantos retos + paleta)"
write_block "$CFG/gtk-3.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css"
write_block "$CFG/gtk-4.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css" "$ROOT/configs/gtk/libadwaita-vars.css"
b1n_mono_sed "$CFG/gtk-3.0/gtk.css" "$CFG/gtk-4.0/gtk.css"
for v in gtk-3.0 gtk-4.0; do
    rm -rf "${CFG:?}/${v:?}/b1n-assets"
    cp -r "$ROOT/configs/gtk/b1n-assets" "$CFG/$v/b1n-assets"
    b1n_palette_sed "$CFG/$v/b1n-assets"
done
b1n_palette_sed "$CFG/gtk-3.0/gtk.css" "$CFG/gtk-4.0/gtk.css"
ok "$CFG/gtk-3.0/gtk.css · $CFG/gtk-4.0/gtk.css · cores: $B1N_CORES"

# -------------------------------------------- 5b. apps Qt 5 e Qt 6 ---
# qt5ct/qt6ct com a paleta b1n (21 papéis), fontes explícitas e QSS reto.
# Uma só variável serve aos dois: o qt6ct também responde pela chave "qt5ct".
step "Apps Qt (qBittorrent, Wireshark, Flameshot…)"
install_qtct() { # $1 qt5ct|qt6ct  $2 fonte geral  $3 fonte fixa
    local d="$CFG/$1"
    backup_once "$d/$1.conf" "$1-conf"
    mkdir -p "$d/colors" "$d/qss" "$d/assets"
    install -m 0644 "$ROOT/configs/qt/b1n-dark.conf" "$d/colors/b1n-dark.conf"
    install -m 0644 "$ROOT"/configs/qt/assets/*.svg "$d/assets/"
    sed "s|@ASSETS@|$d/assets|g" "$ROOT/configs/qt/b1n-dark.qss" > "$d/qss/b1n-dark.qss"
    b1n_mono_sed "$d/qss/b1n-dark.qss"
    b1n_palette_sed "$d/qss/b1n-dark.qss" "$d/colors/b1n-dark.conf" "$d/assets"
    sed -e "s|@CONFDIR@|$d|g" -e "s|@ICONS@|Papirus-Dark|" \
        -e "s|@GENERAL@|$2|" -e "s|@FIXED@|$3|" "$ROOT/configs/qt/qtct.conf.in" > "$d/$1.conf"
    ok "$d/$1.conf"
}
# formatos de QFont::toString(): Qt 5 (peso 50) e Qt 6 (peso 400)
UI_FONT="$(b1n_ui_font)"; UI_SIZE="$(b1n_ui_size)"
install_qtct qt5ct "$UI_FONT,$UI_SIZE,-1,5,50,0,0,0,0,0" "$B1N_MONO_FONT,$B1N_MONO_SIZE,-1,5,50,0,0,0,0,0"
install_qtct qt6ct "$UI_FONT,$UI_SIZE,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "$B1N_MONO_FONT,$B1N_MONO_SIZE,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
have qt5ct || have qt6ct || warn "qt5ct/qt6ct não instalados: rode a etapa 'base' (setup-apps.sh) para os apps Qt seguirem o tema."
install -Dm0644 "$ROOT/configs/session/environment.conf" "$CFG/environment.d/90-b1n-dark.conf"
# instalações antigas (Xfce) usavam o ~/.xsessionrc
if [[ -f "$HOME/.xsessionrc" ]]; then strip_shell_block "$HOME/.xsessionrc"; fi
ok "QT_QPA_PLATFORMTHEME=qt5ct a partir do próximo login (~/.config/environment.d)"

# ------------------------------------------------------ 6. ícones ---
# Papirus-Dark derivado no HOME (alternativa ao Nordzy): só aponta os nomes
# genéricos de pasta para a cor escolhida, sem alterar /usr/share/icons.
B1N_ICON_THEME=b1n-Papirus-Dark
build_icon_theme() { # $1 cor do Papirus (darkcyan, grey...)  $2 rótulo em português
    local color="$1" label="${2:-$1}" src="" d
    for d in "$HOME/.local/share/icons/Papirus-Dark" "$HOME/.icons/Papirus-Dark" /usr/share/icons/Papirus-Dark; do
        [[ -f "$d/index.theme" ]] && { src="$d"; break; }
    done
    if [[ -z "$src" ]]; then
        warn "Papirus-Dark não instalado (etapa 'base'); ícones do sistema mantidos"; return 1
    fi
    local base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" dst tmp
    dst="$base/$B1N_ICON_THEME"
    mkdir -p "$base"
    tmp="$(mktemp -d "$base/.b1n-icons.XXXXXX")"
    sed -e "s/^Name=.*/Name=b1n Papirus Dark ($label)/" \
        -e "s/^Comment=.*/Comment=Papirus-Dark com pastas $label (b1n dark)/" \
        -e "s/^Inherits=.*/Inherits=Papirus-Dark,Adwaita,hicolor/" "$src/index.theme" > "$tmp/index.theme"
    local places link final new n=0
    for places in "$src"/*/places; do
        [[ -d "$places" ]] || continue
        for link in "$places"/folder*.svg "$places"/user-*.svg; do
            [[ -L "$link" ]] || continue
            final="$(basename "$(readlink -f "$link")")"
            [[ "$final" =~ ^(folder|user)-blue(-.*)?\.svg$ ]] || continue
            new="${final/-blue/-$color}"
            [[ -e "$places/$new" ]] || continue
            mkdir -p "$tmp/${places#"$src"/}"
            ln -s "$places/$new" "$tmp/${places#"$src"/}/$(basename "$link")"
            n=$((n + 1))
        done
    done
    # — □ × finos (1px), iguais aos botões do tema: o Firefox e apps sem o CSS
    # do b1n desenham os botões da janela com estes ícones do tema de ícones
    mkdir -p "$tmp/symbolic/actions"
    install -m 0644 "$ROOT"/configs/icons/window/window-*-symbolic.svg "$tmp/symbolic/actions/"
    rm -rf "${dst:?}"
    mv "$tmp" "$dst"
    chmod 0755 "$dst"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$dst" 2>/dev/null || true
    ok "ícones: $B1N_ICON_THEME (Papirus-Dark, pastas $label, $n ícones)"
}

# Nordzy (github.com/alvatip/Nordzy-icon, GPL-3.0): traço limpo e paleta Nord
# dessaturada, inclusive nos ícones de apps. Versão fixa por commit; o tema é
# montado no HOME como faz o install.sh do projeto (variante escura + cor das
# pastas), sem executar código baixado.
NORDZY_COMMIT="${NORDZY_COMMIT:-53d70e632bad6fbbfba4b70f690be1cf1391359c}"
B1N_NORDZY=b1n-Nordzy
build_nordzy() { # $1 cor das pastas: turquoise (petróleo) | default (azul Nord)
    local folders="$1" base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" src="" tmp dst d stamp
    dst="$base/$B1N_NORDZY"
    # o selo muda quando a montagem muda (xfce1: Inherits sem breeze-dark),
    # forçando refazer um Nordzy montado por uma versão anterior
    stamp="$NORDZY_COMMIT $folders preenchido xfce1"
    if [[ -f "$dst/.b1n-installed" && "$(cat "$dst/.b1n-installed")" == "$stamp" ]]; then
        ok "Nordzy já instalado (${NORDZY_COMMIT:0:7}, pastas $folders)"; return 0
    fi
    mkdir -p "$base"
    tmp="$(mktemp -d "$base/.b1n-nordzy.XXXXXX")"
    if [[ -f "$HOME/Nordzy-icon/src/index.theme" ]]; then
        src="$HOME/Nordzy-icon"; log "usando o clone do Nordzy em ~/Nordzy-icon"
    elif have curl && curl -fsSL --retry 3 -o "$tmp/nordzy.tgz" \
            "https://github.com/alvatip/Nordzy-icon/archive/$NORDZY_COMMIT.tar.gz" \
         && tar -xzf "$tmp/nordzy.tgz" -C "$tmp"; then
        src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'Nordzy-icon-*' | head -1)"
    fi
    if [[ -z "$src" || ! -f "$src/src/index.theme" ]]; then
        rm -rf "${tmp:?}"; warn "não foi possível obter o Nordzy (${NORDZY_COMMIT:0:7})"; return 1
    fi
    local t="$tmp/theme"
    mkdir -p "$t/status"
    cp -a "$src"/src/{actions,animations,apps,categories,devices,emblems,mimes,places} "$t/"
    for d in 16 22 24 32 scalable symbolic; do
        [[ -d "$src/src/status/$d" ]] && cp -a "$src/src/status/$d" "$t/status/"
    done
    cp -a "$src"/links/. "$t/"
    cp -a "$src"/COPYING "$src"/AUTHORS "$t/" 2>/dev/null || true
    # variante escura: glifos #2e3440 viram #d8dee9 nos tamanhos de painel/menu
    {
        for d in actions devices places status; do
            for z in 16 22 24; do [[ -d "$t/$d/$z" ]] && echo "$t/$d/$z"; done
        done
        [[ -d "$t/actions/32" ]] && echo "$t/actions/32"
        for d in actions apps categories emblems devices mimes places status; do
            [[ -d "$t/$d/symbolic" ]] && echo "$t/$d/symbolic"
        done
    } | while read -r d; do
        find "$d" -maxdepth 1 -type f -name '*.svg' -exec sed -i 's/#2e3440/#d8dee9/g' {} +
    done
    # pastas e arquivos preenchidos também em 16–24 px (lista do Dolphin,
    # seletores de arquivo): sem as versões de contorno, usa-se a vetorial
    rm -rf "${t:?}"/places/{16,22,24} "${t:?}"/mimes/{16,22}
    if [[ "$folders" != default && -d "$src/colors/color-$folders" ]]; then
        cp -a "$src/colors/color-$folders"/*.svg "$t/places/scalable/"
    fi
    # apelidos para IDs de Flatpak que o Nordzy desenha com outro nome
    local a
    for a in whatsie:whatsapp com.ktechpit.whatsie:whatsapp \
             com.github.IsmaelMartinez.teams_for_linux:teams-for-linux; do
        if [[ -e "$t/apps/scalable/${a#*:}.svg" && ! -e "$t/apps/scalable/${a%%:*}.svg" ]]; then
            ln -s "${a#*:}.svg" "$t/apps/scalable/${a%%:*}.svg"
        fi
    done
    # Inherits: o que o Nordzy não desenha (ícones da bandeja e do painel) vem do Papirus
    sed -e "s/^Name=.*/Name=b1n Nordzy/" -e "s/^Inherits=.*/Inherits=Papirus-Dark,Adwaita,hicolor/" \
        -e "s/^Comment=.*/Comment=Nordzy escuro, pastas $folders (b1n dark)/" "$src/src/index.theme" > "$t/index.theme"
    echo "$stamp" > "$t/.b1n-installed"
    chmod 0755 "$t"
    rm -rf "${dst:?}"
    mv "$t" "$dst"
    rm -rf "${tmp:?}"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$dst" 2>/dev/null || true
    ok "ícones: $B1N_NORDZY (Nordzy ${NORDZY_COMMIT:0:7}, escuro, pastas $folders)"
}

# Kora (github.com/bikass/kora, GPL-3.0): versão fixa, baixada do GitHub e
# montada no HOME como b1n-Kora (e b1n-Kora-Grey, pastas cinza), sem root e
# sem executar código baixado. O que o Kora não desenha vem do Papirus-Dark.
KORA_VERSION="${KORA_VERSION:-v2.0.6}"
B1N_KORA=b1n-Kora
B1N_KORA_GREY=b1n-Kora-Grey
# baixa o Kora por curl, wget, Python ou git (o que houver), com o erro no log
kora_fetch() { # $1 pasta temporária → imprime a pasta extraída
    local tmp="$1" url="https://github.com/bikass/kora/archive/refs/tags/$KORA_VERSION.tar.gz" d
    if have curl && curl -fSL --retry 3 --connect-timeout 20 -o "$tmp/kora.tgz" "$url" 2>"$tmp/err"; then :
    elif have wget && wget -q --tries=3 -O "$tmp/kora.tgz" "$url" 2>>"$tmp/err"; then :
    elif have python3 && python3 -I -c $'import sys,urllib.request\ntry: urllib.request.urlretrieve(sys.argv[1], sys.argv[2])\nexcept Exception as e: sys.exit("python: %s" % e)' \
            "$url" "$tmp/kora.tgz" 2>>"$tmp/err"; then :
    elif have git && git clone -q --depth 1 --branch "$KORA_VERSION" https://github.com/bikass/kora.git "$tmp/kora-git" 2>>"$tmp/err"; then
        printf '%s' "$tmp/kora-git"; return 0
    else
        sed 's/^/    /' "$tmp/err" | tail -5 >&2; return 1
    fi
    tar -xzf "$tmp/kora.tgz" -C "$tmp" 2>>"$tmp/err" || { sed 's/^/    /' "$tmp/err" | tail -5 >&2; return 1; }
    d="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'kora-*' | head -1)"
    [[ -n "$d" ]] && printf '%s' "$d"
}
build_kora() { # $1 kora | kora-grey
    local variant="$1" base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" src="" tmp stamp a
    stamp="$KORA_VERSION b1n1"
    if [[ -f "$base/$B1N_KORA/.b1n-installed" && "$(cat "$base/$B1N_KORA/.b1n-installed")" == "$stamp" ]] \
       && { [[ "$variant" == kora ]] || [[ -f "$base/$B1N_KORA_GREY/.b1n-installed" ]]; }; then
        ok "Kora já instalado ($KORA_VERSION)"; return 0
    fi
    mkdir -p "$base"
    tmp="$(mktemp -d "$base/.b1n-kora.XXXXXX")"
    if [[ -f "$HOME/kora/kora/index.theme" ]]; then
        src="$HOME/kora"; log "usando o clone do Kora em ~/kora"
    else
        log "baixando o Kora $KORA_VERSION de github.com/bikass/kora (~6 MB)"
        src="$(kora_fetch "$tmp")" || src=""
    fi
    if [[ -z "$src" || ! -f "$src/kora/index.theme" ]]; then
        rm -rf "${tmp:?}"
        warn "não foi possível baixar o Kora $KORA_VERSION de github.com (sem internet ou bloqueado?)"
        ICON_PROBLEM="Kora não baixou de github.com; rode de novo: scripts/install.sh --icons $variant"
        return 1
    fi
    # b1n-Kora: o Kora com nome próprio (não briga com um pacote kora do sistema)
    cp -a "$src/kora" "$tmp/b1n-Kora"
    rm -f "$tmp/b1n-Kora/icon-theme.cache" "$tmp/b1n-Kora/create-new-icon-theme.cache.sh"
    sed -i -e "s/^Name=.*/Name=b1n Kora/" -e "s/^Inherits=.*/Inherits=Papirus-Dark,Adwaita,hicolor/" \
        -e "s/^Comment=.*/Comment=Kora $KORA_VERSION (b1n dark)/" "$tmp/b1n-Kora/index.theme"
    # apelidos para nomes de ícone que os pacotes do Debian usam
    for a in dbeaver-ce:dbeaver gnome-terminal:org.gnome.Terminal; do
        if [[ -e "$tmp/b1n-Kora/apps/scalable/${a#*:}.svg" && ! -e "$tmp/b1n-Kora/apps/scalable/${a%%:*}.svg" ]]; then
            ln -s "${a#*:}.svg" "$tmp/b1n-Kora/apps/scalable/${a%%:*}.svg"
        fi
    done
    if [[ -d "$src/kora-pgrey" ]]; then
        cp -a "$src/kora-pgrey" "$tmp/b1n-Kora-Grey"
        rm -f "$tmp/b1n-Kora-Grey/icon-theme.cache" "$tmp/b1n-Kora-Grey/create-new-icon-theme.cache.sh"
        sed -i -e "s/^Name=.*/Name=b1n Kora Grey/" -e "s/^Inherits=.*/Inherits=$B1N_KORA,Papirus-Dark,Adwaita,hicolor/" \
            "$tmp/b1n-Kora-Grey/index.theme"
        echo "$stamp" > "$tmp/b1n-Kora-Grey/.b1n-installed"
    fi
    echo "$stamp" > "$tmp/b1n-Kora/.b1n-installed"
    for a in "$B1N_KORA" "$B1N_KORA_GREY"; do
        [[ -d "$tmp/$a" ]] || continue
        chmod 0755 "$tmp/$a"
        rm -rf "${base:?}/$a"
        mv "$tmp/$a" "$base/$a"
        have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$base/$a" 2>/dev/null || true
    done
    rm -rf "${tmp:?}"
    ok "ícones: Kora $KORA_VERSION em ${base/#$HOME/\~} ($B1N_KORA, $B1N_KORA_GREY)"
}

# Colloid (github.com/vinceliuice/Colloid-icon-theme, GPL-3.0): versão fixa,
# baixada do GitHub e montada no HOME como b1n-Colloid-Grey (escuro, pastas
# cinza), copiando os arquivos e trocando as cores com sed, como o install.sh
# dele faz para "-t grey" escuro, mas sem executar código baixado. O que o
# Colloid não desenha vem do Papirus-Dark.
COLLOID_VERSION="${COLLOID_VERSION:-2026-08-10}"
B1N_COLLOID=b1n-Colloid-Grey
colloid_fetch() { # $1 pasta temporária → imprime a pasta extraída
    local tmp="$1" url="https://github.com/vinceliuice/Colloid-icon-theme/archive/refs/tags/$COLLOID_VERSION.tar.gz" d
    if have curl && curl -fSL --retry 3 --connect-timeout 20 -o "$tmp/colloid.tgz" "$url" 2>"$tmp/err"; then :
    elif have wget && wget -q --tries=3 -O "$tmp/colloid.tgz" "$url" 2>>"$tmp/err"; then :
    elif have python3 && python3 -I -c $'import sys,urllib.request\ntry: urllib.request.urlretrieve(sys.argv[1], sys.argv[2])\nexcept Exception as e: sys.exit("python: %s" % e)' \
            "$url" "$tmp/colloid.tgz" 2>>"$tmp/err"; then :
    elif have git && git clone -q --depth 1 --branch "$COLLOID_VERSION" https://github.com/vinceliuice/Colloid-icon-theme.git "$tmp/colloid-git" 2>>"$tmp/err"; then
        printf '%s' "$tmp/colloid-git"; return 0
    else
        sed 's/^/    /' "$tmp/err" | tail -5 >&2; return 1
    fi
    tar -xzf "$tmp/colloid.tgz" -C "$tmp" 2>>"$tmp/err" || { sed 's/^/    /' "$tmp/err" | tail -5 >&2; return 1; }
    d="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'Colloid-icon-theme-*' | head -1)"
    [[ -n "$d" ]] && printf '%s' "$d"
}
build_colloid() {
    local base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" src="" tmp t stamp d
    stamp="$COLLOID_VERSION b1n1"
    if [[ -f "$base/$B1N_COLLOID/.b1n-installed" && "$(cat "$base/$B1N_COLLOID/.b1n-installed")" == "$stamp" ]]; then
        ok "Colloid já instalado ($COLLOID_VERSION)"; return 0
    fi
    mkdir -p "$base"
    tmp="$(mktemp -d "$base/.b1n-colloid.XXXXXX")"
    if [[ -f "$HOME/Colloid-icon-theme/src/index.theme" ]]; then
        src="$HOME/Colloid-icon-theme"; log "usando o clone do Colloid em ~/Colloid-icon-theme"
    else
        log "baixando o Colloid $COLLOID_VERSION de github.com/vinceliuice (~40 MB)"
        src="$(colloid_fetch "$tmp")" || src=""
    fi
    if [[ -z "$src" || ! -f "$src/src/index.theme" || ! -d "$src/links" ]]; then
        rm -rf "${tmp:?}"
        warn "não foi possível baixar o Colloid $COLLOID_VERSION de github.com (sem internet ou bloqueado?)"
        ICON_PROBLEM="Colloid não baixou de github.com; rode de novo: scripts/install.sh --icons colloid-grey"
        return 1
    fi
    t="$tmp/$B1N_COLLOID"
    mkdir -p "$t"
    sed -e "s/^Name=.*/Name=b1n Colloid Grey/" -e "s/^Comment=.*/Comment=Colloid $COLLOID_VERSION escuro, pastas cinza (b1n dark)/" \
        -e "s/^Inherits=.*/Inherits=Papirus-Dark,Adwaita,hicolor/" "$src/src/index.theme" > "$t/index.theme"
    cp -r "$src"/src/{actions,apps,categories,devices,emblems,mimetypes,places,status} "$t/"
    # variante escura: lixeira e rede escuras; pastas e apps na cor cinza do Colloid
    cp "$src"/dark/*.svg "$t/places/scalable/" 2>/dev/null || true
    cp "$src"/notint/*.svg "$t/places/scalable/" 2>/dev/null || true
    find "$t/places/scalable" "$t/apps/scalable" -maxdepth 1 -type f -name '*.svg' \
        -exec sed -i 's/#60c0f0/#888888/gI' {} +
    # glifos pequenos e simbólicos claros, para fundo escuro
    for d in {actions,devices,places,status}/{16,22,24} {actions,devices,status}/32 apps/22 categories/22 \
             {actions,apps,categories,devices,emblems,mimetypes,places,status}/symbolic; do
        [[ -d "$t/$d" ]] || continue
        find "$t/$d" -maxdepth 1 -type f -name '*.svg' -exec sed -i 's/#363636/#dedede/gI' {} +
    done
    cp -a "$src"/links/. "$t/"
    for d in actions apps categories devices emblems mimetypes places status; do
        ln -sfn "$d" "$t/$d@2x"; ln -sfn "$d" "$t/$d@3x"
    done
    # — □ × finos (1px), iguais aos botões do tema (Firefox e apps sem o CSS do b1n)
    install -m 0644 "$ROOT"/configs/icons/window/window-*-symbolic.svg "$t/actions/symbolic/"
    echo "$stamp" > "$t/.b1n-installed"
    chmod 0755 "$t"
    rm -rf "${base:?}/$B1N_COLLOID"
    mv "$t" "$base/$B1N_COLLOID"
    rm -rf "${tmp:?}"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$base/$B1N_COLLOID" 2>/dev/null || true
    ok "ícones: Colloid $COLLOID_VERSION escuro, pastas cinza, em ${base/#$HOME/\~} ($B1N_COLLOID)"
}

# elementary (pacote elementary-xfce-icon-theme do Debian, GPL-3.0): ícones
# de formato livre, documentos com cara de Office. Por cima dele, o tema
# b1n-elementary-Grey só troca as pastas (PNG) por versões cinza, geradas
# por tools/png-grey.py, e traz os — □ × finos. O resto vem do
# elementary-xfce-dark (glifos claros para painel escuro) e do Papirus-Dark.
B1N_ELEMENTARY=b1n-elementary-Grey
ELEMENTARY_PKG=elementary-xfce-icon-theme
ELEMENTARY_GREY_SCALE=0.7
elementary_src() {
    local d
    for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
        [[ -f "$d/elementary-xfce/index.theme" && -f "$d/elementary-xfce-dark/index.theme" ]] \
            && { printf '%s' "$d/elementary-xfce"; return 0; }
    done
    return 1
}
build_elementary() {
    local base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" src ver stamp tmp t dir sz f n l args
    if ! src="$(elementary_src)"; then
        if [[ $NO_ROOT -eq 1 ]] || ! have apt-get; then
            warn "elementary não instalado; instale: sudo apt install $ELEMENTARY_PKG"
            ICON_PROBLEM="elementary ausente: sudo apt install $ELEMENTARY_PKG e rode scripts/install.sh --icons elementary-grey"
            return 1
        fi
        log "Instalando: $ELEMENTARY_PKG"
        if [[ -t 0 ]]; then as_root apt-get install -y "$ELEMENTARY_PKG" || true
        else sudo -n apt-get install -y "$ELEMENTARY_PKG" 2>/dev/null || true; fi
        if ! src="$(elementary_src)"; then
            warn "não consegui instalar o $ELEMENTARY_PKG; instale: sudo apt install $ELEMENTARY_PKG"
            ICON_PROBLEM="elementary ausente: sudo apt install $ELEMENTARY_PKG e rode scripts/install.sh --icons elementary-grey"
            return 1
        fi
    fi
    have python3 || { warn "python3 ausente (etapa 'base'): não dá para gerar as pastas cinza"; return 1; }
    ver="$(dpkg-query -W -f='${Version}' "$ELEMENTARY_PKG" 2>/dev/null || true)"; [[ -n "$ver" ]] || ver=local
    stamp="$ver $ELEMENTARY_GREY_SCALE b1n2"
    if [[ -f "$base/$B1N_ELEMENTARY/.b1n-installed" && "$(cat "$base/$B1N_ELEMENTARY/.b1n-installed")" == "$stamp" ]]; then
        ok "elementary cinza já montado ($ver)"; return 0
    fi
    mkdir -p "$base"
    tmp="$(mktemp -d "$base/.b1n-elementary.XXXXXX")"
    t="$tmp/$B1N_ELEMENTARY"
    mkdir -p "$t/actions/symbolic"
    local dirs=() sections=""
    for dir in "$src"/places/*/; do
        dir="${dir%/}"; sz="${dir##*/}"
        [[ "$sz" =~ ^[0-9]+$ ]] || continue
        mkdir -p "$t/places/$sz"
        args=()
        # Pastas, pasta pessoal e área de trabalho viram cinza; atalhos
        # (inode-directory, library-music, network…) que apontam para uma
        # pasta vêm junto, senão o elementary original os resolve em azul.
        for f in "$dir"/*.png; do
            [[ -e "$f" ]] || continue
            n="${f##*/}"
            if [[ -L "$f" ]]; then
                l="$(readlink "$f")"
                [[ "$l" != */* && "$l" =~ ^(folder|user-home|user-desktop) ]] || continue
                ln -s "$l" "$t/places/$sz/$n"
            elif [[ "$n" =~ ^(folder|user-home|user-desktop) ]]; then
                args+=("$f" "$t/places/$sz/$n")
            fi
        done
        if [[ ${#args[@]} -gt 0 ]]; then
            python3 -I "$ROOT/tools/png-grey.py" "$ELEMENTARY_GREY_SCALE" "${args[@]}" 2>/dev/null \
                || { rm -rf "${tmp:?}"; warn "falha ao gerar as pastas cinza do elementary"; return 1; }
        fi
        dirs+=("places/$sz")
        sections+=$'\n'"$(awk -v h="[places/$sz]" '$0==h{p=1} p&&/^$/{exit} p' "$src/index.theme")"$'\n'
    done
    install -m 0644 "$ROOT"/configs/icons/window/window-*-symbolic.svg "$t/actions/symbolic/"
    {
        echo "[Icon Theme]"
        echo "Name=b1n elementary Grey"
        echo "Comment=elementary Xfce dark com pastas cinza (b1n dark)"
        echo "Inherits=elementary-xfce-dark,Papirus-Dark,Adwaita,hicolor"
        echo "Example=folder"
        echo "Directories=$(IFS=,; echo "${dirs[*]}"),actions/symbolic"
        printf '%s' "$sections"
        printf '\n[actions/symbolic]\nSize=16\nContext=Actions\nMinSize=8\nMaxSize=512\nType=Scalable\n'
    } > "$t/index.theme"
    echo "$stamp" > "$t/.b1n-installed"
    chmod 0755 "$t"
    rm -rf "${base:?}/$B1N_ELEMENTARY"
    mv "$t" "$base/$B1N_ELEMENTARY"
    rm -rf "${tmp:?}"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$base/$B1N_ELEMENTARY" 2>/dev/null || true
    ok "ícones: elementary $ver com pastas cinza ($B1N_ELEMENTARY)"
}

ICON_PROBLEM=""
case "$ICONS" in
    kora|kora-grey)
        step "Ícones (Kora · pastas $([[ $ICONS == kora ]] && echo azuis || echo cinza))"
        if build_kora "$ICONS"; then
            if [[ "$ICONS" == kora ]]; then export ICON_THEME="$B1N_KORA"; else export ICON_THEME="$B1N_KORA_GREY"; fi
        elif build_icon_theme darkcyan petróleo; then
            warn "usando Papirus-Dark com pastas azul-petróleo no lugar do Kora"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    nordzy-teal|nordzy)
        if [[ "$ICONS" == nordzy ]]; then f=default; else f=turquoise; fi
        step "Ícones (Nordzy · pastas $([[ $f == default ]] && echo 'azul Nord' || echo 'petróleo'))"
        if build_nordzy "$f"; then
            export ICON_THEME="$B1N_NORDZY"
        elif build_icon_theme darkcyan petróleo; then
            warn "usando Papirus-Dark com pastas azul-petróleo no lugar do Nordzy"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    papirus)
        step "Ícones (Papirus-Dark · pastas azul-petróleo)"
        if build_icon_theme darkcyan petróleo; then export ICON_THEME="$B1N_ICON_THEME"; fi ;;
    papirus-grey)
        step "Ícones (Papirus-Dark · pastas cinza)"
        if build_icon_theme grey cinza; then export ICON_THEME="$B1N_ICON_THEME"; fi ;;
    colloid-grey)
        step "Ícones (Colloid · escuro, pastas cinza)"
        if build_colloid; then
            export ICON_THEME="$B1N_COLLOID"
        elif build_icon_theme grey cinza; then
            warn "usando Papirus-Dark com pastas cinza no lugar do Colloid"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    elementary-grey)
        step "Ícones (elementary · pastas cinza)"
        if build_elementary; then
            export ICON_THEME="$B1N_ELEMENTARY"
        elif build_icon_theme grey cinza; then
            warn "usando Papirus-Dark com pastas cinza no lugar do elementary"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    *) warn "tema de ícones desconhecido: $ICONS (use papirus-grey, elementary-grey, colloid-grey, papirus, kora, kora-grey, nordzy-teal ou nordzy)" ;;
esac
# apps Qt usam o mesmo tema de ícones (o qtct foi escrito antes desta etapa)
if [[ -n "${ICON_THEME:-}" ]]; then
    for f in "$CFG/qt5ct/qt5ct.conf" "$CFG/qt6ct/qt6ct.conf"; do
        if [[ -f "$f" ]]; then sed -i "s|^icon_theme=.*|icon_theme=$ICON_THEME|" "$f"; fi
    done
fi

# ------------------------------------------ 7. padrão GTK (settings) ---
# No GNOME os apps GTK seguem o GSettings (apply-gnome.sh); settings.ini
# cobre apps abertos fora da sessão e alguns Flatpak.
step "Padrão GTK (settings.ini e GSettings)"
PT=(python3 "$ROOT/scripts/lib/profile_tools.py")
for v in gtk-3.0 gtk-4.0; do
    ini="$CFG/$v/settings.ini"
    backup_once "$ini" "${v/./}-settings"
    "${PT[@]}" ini-set "$ini" Settings gtk-theme-name "$B1N_THEME_NAME"
    "${PT[@]}" ini-set "$ini" Settings gtk-icon-theme-name "${ICON_THEME:-Papirus-Dark}"
    "${PT[@]}" ini-set "$ini" Settings gtk-font-name "$(b1n_ui_font) $(b1n_ui_size)"
    "${PT[@]}" ini-set "$ini" Settings gtk-decoration-layout "$(b1n_button_layout)"
    "${PT[@]}" ini-set "$ini" Settings gtk-application-prefer-dark-theme 1
    ok "$ini"
done
# GSettings: GTK 4/libadwaita e o portal de configurações leem daqui.
# O valor anterior fica salvo (ou "@padrao", restaurado com reset).
GS_BACKUP="$B1N_STATE_DIR/gsettings.backup"
gs_set() { # chave valor   (schema org.gnome.desktop.interface)
    local key="$1" val="$2" sch=org.gnome.desktop.interface cur
    have gsettings && gsettings list-keys "$sch" 2>/dev/null | grep -qx "$key" || return 0
    if ! grep -qs "^$key"$'\t' "$GS_BACKUP"; then
        if have dconf && [[ -z "$(dconf read "/org/gnome/desktop/interface/$key" 2>/dev/null)" ]]; then
            cur="@padrao"
        else
            cur="$(gsettings get "$sch" "$key")"
        fi
        printf '%s\t%s\n' "$key" "$cur" >> "$GS_BACKUP"
    fi
    gsettings set "$sch" "$key" "$val"
}
gs_set gtk-theme "'$B1N_THEME_NAME'"
gs_set icon-theme "'${ICON_THEME:-Papirus-Dark}'"
gs_set font-name "'$(b1n_ui_font) $(b1n_ui_size)'"
gs_set monospace-font-name "'$B1N_MONO_FONT $B1N_MONO_SIZE'"
gs_set color-scheme "'prefer-dark'"
ok "GSettings: tema, ícones, fontes e modo escuro"

# Esquema b1n-dark para editores GtkSourceView (Text Editor, gedit…)
for v in gtksourceview-3.0 gtksourceview-4 gtksourceview-5; do
    install -Dm0644 "$ROOT/configs/gtksourceview/b1n-dark.xml" "$DATA/$v/styles/b1n-dark.xml"
    b1n_palette_sed "$DATA/$v/styles/b1n-dark.xml"
done

# ------------------------------------------------------- 8. Flatpak ---
if [[ $DO_FLATPAK -eq 1 ]] && have flatpak; then
    step "Overrides do Flatpak"
    mapfile -t FP_ARGS < <(b1n_flatpak_override_args)
    backup_once "$DATA/flatpak/overrides/global" flatpak-user-global
    flatpak override --user "${FP_ARGS[@]}"
    ok "override --user aplicado"
    # moldura reta: apps que arredondam a própria moldura no Wayland vão para
    # o X11, onde o GNOME desenha a do b1n (só se o app aceitar X11)
    for spec in "${B1N_FLATPAK_X11_APPS[@]}"; do
        app="${spec%%|*}"
        flatpak info --user "$app" >/dev/null 2>&1 || flatpak info --system "$app" >/dev/null 2>&1 || continue
        socks="$(flatpak info --show-permissions "$app" 2>/dev/null | sed -n 's/^sockets=//p')"
        [[ ";$socks" == *";x11;"* || ";$socks" == *";fallback-x11;"* ]] || { log "$app não aceita X11; mantido em Wayland"; continue; }
        backup_once "$DATA/flatpak/overrides/$app" "flatpak-user-$app"
        flatpak override --user --nosocket=wayland --env="${spec#*|}" "$app"
        ok "$app em X11: moldura reta do b1n"
    done
elif [[ $DO_FLATPAK -eq 1 ]]; then
    log "Flatpak não instalado; overrides ignorados (use --with-apps para instalar)."
fi

# ------------------------------------------------ 9. GNOME / Cinnamon ---
if [[ $DO_GNOME -eq 1 && $DESKTOP == cinnamon ]]; then
    run_part "Cinnamon (Muffin, painel, terminal, fundo)" \
        env ICON_THEME="${ICON_THEME:-}" bash "$ROOT/scripts/apply-cinnamon.sh" --layout "$LAYOUT" "${GNOME_ARGS[@]}"
elif [[ $DO_GNOME -eq 1 ]]; then
    run_part "GNOME (Shell, dock, terminal, fundo)" \
        env ICON_THEME="${ICON_THEME:-}" bash "$ROOT/scripts/apply-gnome.sh" --layout "${LAYOUT/omarchy/mac}" "${GNOME_ARGS[@]}" "${SEFAZ_ARGS[@]}"
fi

# ------------------------------------------------ 10. perfis de apps ---
if [[ $DO_PROFILES -eq 1 ]]; then
    run_part "perfis dos apps (Firefox, Chrome, VS Code…)" bash "$ROOT/scripts/apply-app-profiles.sh"
fi

# ------------------------------------------------------- 11. estado ---
cat > "$B1N_STATE_DIR/install.env" <<STATE
B1N_INSTALLED_AT=$(date -Iseconds)
B1N_SOURCE=$ROOT
B1N_LAYOUT=$LAYOUT
B1N_DESKTOP=$DESKTOP
B1N_ICONS=$ICONS
B1N_ICON_THEME=${ICON_THEME:-Papirus-Dark}
STATE

step "Resumo"
FAILED_PARTS=()
printf '  %s %s\n' "$(b1n_pad "tema GTK, fontes, Qt e Flatpak" 46)" ok
if [[ -n "$ICON_PROBLEM" ]]; then
    printf '  %s %s\n' "$(b1n_pad "ícones ($ICONS)" 46)" "falhou → ${ICON_THEME:-Papirus-Dark}"
    warn "$ICON_PROBLEM"
else
    printf '  %s %s\n' "$(b1n_pad "ícones ($ICONS)" 46)" "ok · ${ICON_THEME:-Papirus-Dark}"
fi
for n in "${PART_ORDER[@]}"; do
    printf '  %s %s\n' "$(b1n_pad "$n" 46)" "${PART[$n]}"
    [[ "${PART[$n]}" == ok ]] || FAILED_PARTS+=("$n")
done
echo
if [[ ${#FAILED_PARTS[@]} -eq 0 && $DESKTOP == cinnamon ]]; then
    cat <<MSG
  Tema b1n dark instalado no Cinnamon.
  • Janelas: moldura reta de 1 px igual no Muffin e nos apps GTK; Chrome e Firefox na moldura do sistema.
  • Saia e entre de novo na sessão (painel, apps abertos, grupo wireshark e Flatpak).
  • Conferir tudo: ./b1n-dark-installer --check
  • Reverter tudo: scripts/uninstall.sh
MSG
elif [[ ${#FAILED_PARTS[@]} -eq 0 ]]; then
    cat <<MSG
  Tema b1n dark instalado no GNOME.
  • Saia e entre de novo na sessão (extensões do Shell, apps abertos, grupo wireshark e Flatpak).
  • Layout: $( [[ $LAYOUT == mac ]] && printf 'barra suspensa no topo + dock embaixo' || printf 'dock mantida' ) · mudar: scripts/apply-gnome.sh --layout mac|keep
  • Conferir tudo: ./b1n-dark-installer --check
  • Reverter tudo: scripts/uninstall.sh
MSG
else
    warn "terminou com falhas em: ${FAILED_PARTS[*]}"
    warn "detalhes no log (procure por '✗ falhou'): ${B1N_LOG_FILE:-saída acima}"
    echo "  Gere o relatório para enviar: ./b1n-dark-installer --report"
    exit 1
fi
