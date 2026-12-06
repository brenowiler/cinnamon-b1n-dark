#!/usr/bin/env bash
# ==========================================================================
# b1n dark — instalador idempotente do tema para Cinnamon (Debian).
#
# Uso: scripts/install.sh [opções]
#
#   --user          instala o tema em ~/.themes (padrão)
#   --system        instala em /usr/share/themes e fontconfig em /etc/fonts
#                   (pede sudo; o tema também é espelhado em ~/.themes para
#                   que apps Flatpak o enxerguem)
#   --with-apps     antes do tema, roda scripts/setup-apps.sh (atualização do
#                   sistema, Flatpak + Flathub e os aplicativos do catálogo)
#   --no-settings   não aplica gsettings (tema, fontes, botões, fundo)
#   --no-flatpak    não aplica overrides do Flatpak
#   --no-gtk-env    não define GTK_THEME=b1n-dark nos overrides do Flatpak
#   --no-wallpaper  repassado ao apply-settings.sh
#   --solid-wallpaper  fundo sólido grafite em vez do mapa tático
#   --no-profiles   não aplica perfis visuais dos apps (VS Code, Chrome…)
#   --layout MODO   mac (padrão: barra superior + dock Plank Reloaded)
#                   ou classic (mantém o painel do Cinnamon como está)
#   --no-layout     o mesmo que --layout classic
#   --icons TEMA    nordzy-teal (padrão: Nordzy escuro, pastas petróleo),
#                   nordzy (pastas azul Nord), kora-teal, kora-pgrey, kora
#                   ou papirus (Papirus-Dark, ver --icon-folders)
#   --icon-folders COR  com --icons papirus: grey (padrão), darkcyan,
#                   paleorange, bluegrey ou blue (Papirus original)
#   --no-root       nunca pede privilégios (usado pela Central de Instalação,
#                   que executa a parte de sistema via pkexec)
#   -h, --help      mostra esta ajuda
#
# Rode como seu usuário normal (o sudo é pedido só quando necessário).
# Pode ser executado várias vezes: sempre converge para o mesmo estado.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

MODE=user
WITH_APPS=0
DO_SETTINGS=1
DO_FLATPAK=1
DO_PROFILES=1
LAYOUT="${LAYOUT:-mac}"
NO_ROOT=0
SETTINGS_ARGS=()
ICON_FOLDERS="${ICON_FOLDERS:-grey}"
ICONS="${ICONS:-nordzy-teal}"

usage() { sed -n '3,28p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)         MODE=user ;;
        --system)       MODE=system ;;
        --with-apps)    WITH_APPS=1 ;;
        --no-settings)  DO_SETTINGS=0 ;;
        --no-flatpak)   DO_FLATPAK=0 ;;
        --no-gtk-env)   export B1N_FLATPAK_GTK_THEME_ENV=0 ;;
        --no-wallpaper) SETTINGS_ARGS+=(--no-wallpaper) ;;
        --solid-wallpaper) SETTINGS_ARGS+=(--solid-wallpaper) ;;
        --no-profiles)  DO_PROFILES=0 ;;
        --icon-folders) ICON_FOLDERS="${2:?informe a cor}"; ICONS=papirus; shift ;;
        --icons)        ICONS="${2:?informe o tema}"; shift ;;
        --layout)       LAYOUT="${2:?informe mac ou classic}"; shift ;;
        --no-layout)    LAYOUT=classic ;;
        --no-root)      NO_ROOT=1 ;;
        -h|--help)      usage; exit 0 ;;
        *) usage; die "Opção desconhecida: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "Não rode como root. Execute como seu usuário: o sudo será pedido quando preciso."
check_debian
[[ $LAYOUT == mac || $LAYOUT == classic ]] || die "--layout aceita mac ou classic."
[[ $MODE == system && $NO_ROOT -eq 1 ]] && die "--system exige privilégios; não combine com --no-root."

ROOT="$B1N_PROJECT_ROOT"
SRC_THEME="$ROOT/themes/$B1N_THEME_NAME"
[[ -f "$SRC_THEME/index.theme" ]] || die "Tema não encontrado em $SRC_THEME"

mkdir -p "$B1N_STATE_DIR"

# ------------------------------------------------------------ 1. apps ---
if [[ $WITH_APPS -eq 1 ]]; then
    step "Provisionando sistema e aplicativos (setup-apps.sh)"
    as_root bash "$ROOT/scripts/setup-apps.sh" --target-user "$USER"
fi

# ---------------------------------------------------------- 2. fontes ---
step "Verificando fontes"
missing_fonts=()
# captura antes do grep: com pipefail, "fc-list | grep -q" falha por SIGPIPE
font_list="$(fc-list : family 2>/dev/null || true)"
grep -qi "JetBrains Mono" <<<"$font_list" || missing_fonts+=(fonts-jetbrains-mono)
grep -qi "IBM Plex Sans"  <<<"$font_list" || missing_fonts+=(fonts-ibm-plex)
if [[ ${#missing_fonts[@]} -gt 0 ]]; then
    if [[ $NO_ROOT -eq 1 ]]; then
        warn "Fontes ausentes (${missing_fonts[*]}); instale a etapa 'base' na Central."
    elif have apt-get; then
        log "Instalando: ${missing_fonts[*]}"
        if [[ -t 0 ]]; then
            as_root apt-get install -y "${missing_fonts[@]}" || warn "Falha ao instalar fontes; usando fallbacks (Inter/DejaVu)."
        else   # sem terminal: não fica esperando senha
            sudo -n apt-get install -y "${missing_fonts[@]}" 2>/dev/null \
                || warn "Sem terminal para o sudo; instale: sudo apt install ${missing_fonts[*]}"
        fi
    else
        warn "Fontes ausentes: ${missing_fonts[*]}"
    fi
else
    ok "JetBrains Mono e IBM Plex Sans presentes"
fi

# ----------------------------------------------------------- 3. tema ---
install_theme_dir() {
    # $1 destino-base; $2 "root" para usar sudo
    local base="$1" root="${2:-}" dest tmp
    dest="$base/$B1N_THEME_NAME"
    if [[ -n "$root" ]]; then
        as_root mkdir -p "$base"
        tmp="$(as_root mktemp -d "$base/.b1n-XXXXXX")"
        as_root cp -a "$SRC_THEME/." "$tmp/"
        as_root chmod -R u=rwX,go=rX "$tmp"
        as_root rm -rf "$dest"
        as_root mv "$tmp" "$dest"
    else
        mkdir -p "$base"
        tmp="$(mktemp -d "$base/.b1n-XXXXXX")"
        cp -a "$SRC_THEME/." "$tmp/"
        chmod -R u=rwX,go=rX "$tmp"
        rm -rf "$dest"
        mv "$tmp" "$dest"
    fi
    ok "tema em $dest"
}

step "Instalando tema ($MODE)"
if [[ $MODE == system ]]; then
    install_theme_dir /usr/share/themes root
    # espelho para o sandbox Flatpak (não enxerga /usr/share/themes)
    if have flatpak && [[ $DO_FLATPAK -eq 1 ]]; then
        install_theme_dir "$HOME/.themes"
    fi
else
    install_theme_dir "$HOME/.themes"
fi

# ----------------------------------------------------- 4. fontconfig ---
step "Tipografia (fontconfig)"
FC_SRC="$ROOT/configs/fontconfig/99-b1n-typography.conf"
if [[ $MODE == system ]]; then
    as_root install -D -m 0644 "$FC_SRC" /etc/fonts/conf.d/99-b1n-typography.conf
    ok "/etc/fonts/conf.d/99-b1n-typography.conf"
fi
# Cópia de usuário sempre: é a única que apps Flatpak enxergam
# (override xdg-config/fontconfig:ro), também no modo --system.
install -D -m 0644 "$FC_SRC" "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-b1n-typography.conf"
ok "$HOME/.config/fontconfig/conf.d/99-b1n-typography.conf"
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi

# --------------------------------------------- 5. CSS de usuário GTK ---
step "CSS de usuário GTK 3/4 (cantos retos + paleta)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
write_block "$CFG/gtk-3.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css"
write_block "$CFG/gtk-4.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css" "$ROOT/configs/gtk/libadwaita-vars.css"
# glifos — □ × usados pelo CSS de usuário (url relativa "b1n-assets/")
for v in gtk-3.0 gtk-4.0; do
    rm -rf "$CFG/$v/b1n-assets"
    cp -r "$ROOT/configs/gtk/b1n-assets" "$CFG/$v/b1n-assets"
done
ok "$CFG/gtk-3.0/gtk.css"
ok "$CFG/gtk-4.0/gtk.css"

# ---------------------------------------------- 5b. apps Qt 5 e Qt 6 ---
# qt5ct/qt6ct com a paleta b1n (21 papéis), fontes explícitas e QSS reto.
# Uma só variável serve aos dois: o qt6ct também responde pela chave "qt5ct".
step "Apps Qt (qBittorrent, Wireshark, Flameshot…)"
QT_ICONS="Adwaita"
for cand in Papirus-Dark Adwaita; do
    if [[ -d "/usr/share/icons/$cand" || -d "$HOME/.icons/$cand" || -d "$HOME/.local/share/icons/$cand" ]]; then
        QT_ICONS="$cand"; break
    fi
done
install_qtct() { # $1 qt5ct|qt6ct  $2 fonte geral  $3 fonte fixa
    local d="$CFG/$1"
    backup_once "$d/$1.conf" "$1-conf"
    mkdir -p "$d/colors" "$d/qss" "$d/assets"
    install -m 0644 "$ROOT/configs/qt/b1n-dark.conf" "$d/colors/b1n-dark.conf"
    install -m 0644 "$ROOT"/configs/qt/assets/*.svg "$d/assets/"
    sed "s|@ASSETS@|$d/assets|g" "$ROOT/configs/qt/b1n-dark.qss" > "$d/qss/b1n-dark.qss"
    sed -e "s|@CONFDIR@|$d|g" -e "s|@ICONS@|$QT_ICONS|" \
        -e "s|@GENERAL@|$2|" -e "s|@FIXED@|$3|" "$ROOT/configs/qt/qtct.conf.in" > "$d/$1.conf"
    ok "$d/$1.conf"
}
# formatos de QFont::toString(): Qt 5 (peso 50) e Qt 6 (peso 400)
install_qtct qt5ct "IBM Plex Sans,10,-1,5,50,0,0,0,0,0" "JetBrains Mono,10,-1,5,50,0,0,0,0,0"
install_qtct qt6ct "IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
have qt5ct || have qt6ct || warn "qt5ct/qt6ct não instalados: rode a etapa 'base' (setup-apps.sh) para os apps Qt seguirem o tema."
write_shell_block "$HOME/.xsessionrc" "$ROOT/configs/session/xsessionrc.sh"
ok "QT_QPA_PLATFORMTHEME=qt5ct a partir do próximo login"

# ------------------------------------------------------- 6. Flatpak ---
if [[ $DO_FLATPAK -eq 1 ]] && have flatpak; then
    step "Overrides do Flatpak"
    mapfile -t FP_ARGS < <(b1n_flatpak_override_args)
    backup_once "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/overrides/global" flatpak-user-global
    flatpak override --user "${FP_ARGS[@]}"
    ok "override --user aplicado"
    if [[ $MODE == system ]]; then
        backup_once /var/lib/flatpak/overrides/global flatpak-system-global root
        as_root flatpak override --system "${FP_ARGS[@]}"
        ok "override --system aplicado"
    fi
elif [[ $DO_FLATPAK -eq 1 ]]; then
    log "Flatpak não instalado; overrides ignorados (use --with-apps para instalar)."
fi

# ------------------------------------------------------ 7. ícones ---
# Tema de ícones derivado do Papirus-Dark no HOME (sem root): herda tudo e só
# aponta os nomes genéricos de pasta (folder.svg → folder-blue.svg) para a cor
# escolhida. É o que o papirus-folders faz, sem alterar /usr/share/icons.
B1N_ICON_THEME=b1n-Papirus-Dark
build_icon_theme() {
    local color="$1" src="" d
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
    sed -e "s/^Name=.*/Name=b1n Papirus Dark ($color)/" \
        -e "s/^Comment=.*/Comment=Papirus-Dark com pastas $color (b1n dark)/" \
        -e "s/^Inherits=.*/Inherits=Papirus-Dark,breeze-dark,hicolor/" "$src/index.theme" > "$tmp/index.theme"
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
    rm -rf "$dst"
    mv "$tmp" "$dst"
    chmod 0755 "$dst"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$dst" 2>/dev/null || true
    ok "ícones: $B1N_ICON_THEME (Papirus-Dark, pastas $color, $n ícones)"
}
# Kora (github.com/bikass/kora, GPL-3.0): versão fixa, baixada para o HOME.
KORA_VERSION="${KORA_VERSION:-v2.0.6}"
install_kora() {
    local base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" d v src=""
    # já presente (pacote, outra instalação ou um clone em ~/kora)?
    for d in /usr/share/icons "$HOME/.icons" "$base"; do
        [[ -f "$d/kora/index.theme" && -f "$d/kora-pgrey/index.theme" ]] || continue
        if [[ "$d" != "$base" || ! -f "$base/kora/.b1n-installed" ]]; then
            ok "Kora já instalado em $d"; return 0
        fi
        v="$(cat "$base/kora/.b1n-installed")"
        [[ "$v" == "$KORA_VERSION" ]] && { ok "Kora $v já instalado"; return 0; }
    done
    mkdir -p "$base"
    local tmp; tmp="$(mktemp -d "$base/.b1n-kora.XXXXXX")"
    if [[ -f "$HOME/kora/kora/index.theme" && -f "$HOME/kora/kora-pgrey/index.theme" ]]; then
        src="$HOME/kora"; log "usando o clone do Kora em ~/kora"
    elif have curl && curl -fsSL --retry 3 -o "$tmp/kora.tgz" \
            "https://github.com/bikass/kora/archive/refs/tags/$KORA_VERSION.tar.gz" \
         && tar -xzf "$tmp/kora.tgz" -C "$tmp"; then
        src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'kora-*' | head -1)"
    fi
    if [[ -z "$src" || ! -f "$src/kora/index.theme" ]]; then
        rm -rf "$tmp"; warn "não foi possível obter o Kora $KORA_VERSION"; return 1
    fi
    for v in kora kora-pgrey; do
        [[ -d "$src/$v" ]] || continue
        rm -rf "${base:?}/$v.new"
        cp -a "$src/$v" "$base/$v.new"
        echo "$KORA_VERSION" > "$base/$v.new/.b1n-installed"
        rm -rf "${base:?}/$v"
        mv "$base/$v.new" "$base/$v"
        have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$base/$v" 2>/dev/null || true
    done
    rm -rf "$tmp"
    ok "Kora $KORA_VERSION em ${base/#$HOME/\~} (kora, kora-pgrey)"
}

# b1n-Kora: Kora Grey com as pastas em azul-petróleo (como nas referências).
# Só as pastas são recoloridas; o resto é herdado do kora-pgrey.
B1N_KORA=b1n-Kora
build_kora_teal() {
    local base="${XDG_DATA_HOME:-$HOME/.local/share}/icons" d src="" tmp n
    for d in "$base" "$HOME/.icons" /usr/share/icons; do
        [[ -f "$d/kora-pgrey/index.theme" ]] && { src="$d/kora-pgrey"; break; }
    done
    [[ -n "$src" ]] || return 1
    have python3 || { warn "python3 ausente: sem recolorir as pastas"; return 1; }
    tmp="$(mktemp -d "$base/.b1n-kora-teal.XXXXXX")"
    if ! n="$(python3 -I "$ROOT/scripts/lib/recolor_icons.py" "$src" "$tmp" "b1n Kora")"; then
        rm -rf "$tmp"; return 1
    fi
    echo "$KORA_VERSION" > "$tmp/.b1n-installed"
    chmod 0755 "$tmp"
    rm -rf "${base:?}/$B1N_KORA"
    mv "$tmp" "$base/$B1N_KORA"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$base/$B1N_KORA" 2>/dev/null || true
    ok "ícones: $B1N_KORA (Kora, pastas azul-petróleo, $n ícones)"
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
    stamp="$NORDZY_COMMIT $folders preenchido"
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
        rm -rf "$tmp"; warn "não foi possível obter o Nordzy (${NORDZY_COMMIT:0:7})"; return 1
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
    # pastas e arquivos preenchidos também em 16–24 px (lista e árvore do Nemo,
    # seletores de arquivo): sem as versões de contorno, o GTK usa a vetorial
    rm -rf "$t"/places/{16,22,24} "$t"/mimes/{16,22}
    if [[ "$folders" != default && -d "$src/colors/color-$folders" ]]; then
        cp -a "$src/colors/color-$folders"/*.svg "$t/places/scalable/"
    fi
    # apelidos para apps do Mint e IDs de Flatpak que o Nordzy desenha com outro nome
    local a
    for a in xed:accessories-text-editor cinnamon-settings:preferences-system \
             whatsie:whatsapp com.ktechpit.whatsie:whatsapp \
             com.github.IsmaelMartinez.teams_for_linux:teams-for-linux; do
        if [[ -e "$t/apps/scalable/${a#*:}.svg" && ! -e "$t/apps/scalable/${a%%:*}.svg" ]]; then
            ln -s "${a#*:}.svg" "$t/apps/scalable/${a%%:*}.svg"
        fi
    done
    sed -e "s/^Name=.*/Name=b1n Nordzy/" \
        -e "s/^Comment=.*/Comment=Nordzy escuro, pastas $folders (b1n dark)/" "$src/src/index.theme" > "$t/index.theme"
    echo "$stamp" > "$t/.b1n-installed"
    chmod 0755 "$t"
    rm -rf "$dst"
    mv "$t" "$dst"
    rm -rf "$tmp"
    have gtk-update-icon-cache && gtk-update-icon-cache -q -f -t "$dst" 2>/dev/null || true
    ok "ícones: $B1N_NORDZY (Nordzy ${NORDZY_COMMIT:0:7}, escuro, pastas $folders)"
}

case "$ICONS" in
    nordzy-teal|nordzy)
        if [[ "$ICONS" == nordzy ]]; then f=default; else f=turquoise; fi
        step "Ícones (Nordzy · pastas $([[ $f == default ]] && echo 'azul Nord' || echo 'petróleo'))"
        if build_nordzy "$f"; then
            export ICON_THEME="$B1N_NORDZY"
        elif build_icon_theme darkcyan; then
            warn "usando Papirus-Dark com pastas azul-petróleo no lugar do Nordzy"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    kora-teal)
        step "Ícones (Kora · pastas azul-petróleo)"
        if install_kora && build_kora_teal; then
            export ICON_THEME="$B1N_KORA"
        elif build_icon_theme darkcyan; then
            warn "usando Papirus-Dark com pastas azul-petróleo no lugar do Kora"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    kora|kora-pgrey)
        step "Ícones (Kora · $ICONS)"
        if install_kora; then
            export ICON_THEME="$ICONS"
        elif build_icon_theme grey; then
            warn "usando Papirus-Dark com pastas grafite no lugar do Kora"
            export ICON_THEME="$B1N_ICON_THEME"
        fi ;;
    papirus)
        case "$ICON_FOLDERS" in
            grey|darkcyan|paleorange|bluegrey|teal|black)
                step "Ícones (Papirus-Dark · pastas $ICON_FOLDERS)"
                if build_icon_theme "$ICON_FOLDERS"; then export ICON_THEME="$B1N_ICON_THEME"; fi ;;
            blue) rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/icons/$B1N_ICON_THEME"; export ICON_THEME=Papirus-Dark ;;
            *) warn "cor de pastas desconhecida: $ICON_FOLDERS (use grey, darkcyan, paleorange, bluegrey ou blue)" ;;
        esac ;;
    *) warn "tema de ícones desconhecido: $ICONS (use nordzy-teal, nordzy, kora-teal, kora-pgrey, kora ou papirus)" ;;
esac
# apps Qt usam o mesmo tema de ícones (o qtct foi escrito antes desta etapa)
if [[ -n "${ICON_THEME:-}" ]]; then
    for f in "$CFG/qt5ct/qt5ct.conf" "$CFG/qt6ct/qt6ct.conf"; do
        if [[ -f "$f" ]]; then sed -i "s|^icon_theme=.*|icon_theme=$ICON_THEME|" "$f"; fi
    done
    ok "apps Qt com ícones $ICON_THEME"
fi

# ------------------------------- 7b. padrão GTK fora das xsettings ---
# settings.ini é lido por apps GTK 3/4 quando não há XSETTINGS do Cinnamon:
# apps Flatpak sem portal, sessões Wayland, sudo/pkexec e outros desktops.
# Mantém iguais os botões (— □ × à direita), a fonte e a renderização.
step "Padrão GTK para Flatpak e apps fora do Cinnamon (settings.ini)"
PT=(python3 "$ROOT/scripts/lib/profile_tools.py")
for v in gtk-3.0 gtk-4.0; do
    ini="$CFG/$v/settings.ini"
    backup_once "$ini" "${v/./}-settings"
    "${PT[@]}" ini-set "$ini" Settings gtk-theme-name "$B1N_THEME_NAME"
    "${PT[@]}" ini-set "$ini" Settings gtk-icon-theme-name "${ICON_THEME:-Papirus-Dark}"
    "${PT[@]}" ini-set "$ini" Settings gtk-font-name "IBM Plex Sans 10"
    "${PT[@]}" ini-set "$ini" Settings gtk-decoration-layout "menu:minimize,maximize,close"
    "${PT[@]}" ini-set "$ini" Settings gtk-application-prefer-dark-theme 1
    "${PT[@]}" ini-set "$ini" Settings gtk-xft-antialias 1
    "${PT[@]}" ini-set "$ini" Settings gtk-xft-hinting 1
    "${PT[@]}" ini-set "$ini" Settings gtk-xft-hintstyle hintslight
    "${PT[@]}" ini-set "$ini" Settings gtk-xft-rgba rgb
    ok "$ini"
done

# Esquema b1n-dark para editores GtkSourceView (xed, gedit, Text Editor…)
for v in gtksourceview-3.0 gtksourceview-4 gtksourceview-5; do
    install -Dm0644 "$ROOT/configs/gtksourceview/b1n-dark.xml" \
        "${XDG_DATA_HOME:-$HOME/.local/share}/$v/styles/b1n-dark.xml"
done
ok "esquema b1n-dark para xed, gedit e Text Editor"

# ----------------------------------------------------- 8. gsettings ---
if [[ $DO_SETTINGS -eq 1 ]]; then
    bash "$ROOT/configs/cinnamon/apply-settings.sh" "${SETTINGS_ARGS[@]}"
fi

# ------------------------------------------------ 9. perfis de apps ---
if [[ $DO_PROFILES -eq 1 ]]; then
    bash "$ROOT/scripts/apply-app-profiles.sh"
fi

# ------------------------------------------- 9b. layout (barra + dock) ---
if [[ $LAYOUT == mac && $DO_SETTINGS -eq 1 ]]; then
    if ! have plank && [[ $NO_ROOT -eq 0 ]] && have apt-get; then
        step "Instalando o dock (Plank Reloaded)"
        dock_cmd=(bash "$ROOT/scripts/setup-apps.sh" --target-user "$USER" --only dock --no-upgrade)
        if [[ -t 0 ]]; then
            as_root "${dock_cmd[@]}" || warn "Falha ao instalar o dock."
        else
            sudo -n "${dock_cmd[@]}" 2>/dev/null \
                || warn "Sem terminal para o sudo; instale: sudo ./scripts/setup-apps.sh --only dock --no-upgrade"
        fi
    fi
    if gsettings list-schemas 2>/dev/null | grep -qx org.cinnamon; then
        bash "$ROOT/scripts/apply-layout.sh" --mac || warn "Layout macOS não aplicado; tente: scripts/apply-layout.sh --mac"
    else
        warn "Fora do Cinnamon: layout macOS não aplicado (rode scripts/apply-layout.sh --mac na sessão)."
    fi
fi

# ------------------------------------------------------- 9. estado ---
cat > "$B1N_STATE_DIR/install.env" <<STATE
B1N_MODE=$MODE
B1N_INSTALLED_AT=$(date -Iseconds)
B1N_SOURCE=$ROOT
STATE

step "Concluído"
cat <<MSG
  Tema b1n dark instalado (modo: $MODE).
  • Recarregue o Cinnamon: Ctrl+Alt+Esc (ou encerre a sessão e entre de novo).
  • Apps abertos precisam ser reiniciados para ler o novo CSS.
  • Ajustes por aplicativo: docs/app-overrides.md
  • Layout: $( [[ $LAYOUT == mac ]] && printf 'barra superior + dock (voltar ao painel clássico: scripts/apply-layout.sh --restore)' || printf 'painel clássico (macOS: scripts/apply-layout.sh --mac)' )
  • Reverter: scripts/uninstall.sh$( [[ $MODE == system ]] && printf ' --system' )
MSG
