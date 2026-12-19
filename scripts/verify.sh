#!/usr/bin/env bash
# ==========================================================================
# b1n dark — confere a instalação, item por item.
#
# Uso: scripts/verify.sh        (ou: ./b1n-dark-installer --check)
#
#   OK     aplicado como esperado
#   AVISO  funciona, mas algo pode ficar diferente (veja a dica)
#   FALHA  não aplicado: a dica diz o que rodar
#   --     não se aplica (app não instalado, opção desligada)
#
# Sai com código 1 se houver alguma FALHA. Não altera nada.
# ==========================================================================
set -uo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."

ROOT="$B1N_PROJECT_ROOT"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
N_OK=0 N_WARN=0 N_FAIL=0

r_ok()   { printf '  %sOK%s     %s %s\n' "$_c_green" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_OK=$((N_OK + 1)); }
r_warn() { printf '  %sAVISO%s  %s %s\n' "$_c_amber" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_WARN=$((N_WARN + 1)); }
r_fail() { printf '  %sFALHA%s  %s %s\n' "$_c_red" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_FAIL=$((N_FAIL + 1)); }
r_na()   { printf '  %s--%s     %s %s\n' "$_c_dim" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; }
section(){ printf '\n%s%s%s\n' "$_c_bold" "$1" "$_c_off"; }

dr() { dconf read "$1" 2>/dev/null | sed "s/^'\(.*\)'$/\1/"; }
installed_env() { grep -s "^$1=" "$B1N_STATE_DIR/install.env" | cut -d= -f2-; }
ext_on() { dconf read /org/gnome/shell/enabled-extensions 2>/dev/null | grep -q "'$1'"; }
ext_installed() {
    local d
    for d in "$DATA/gnome-shell/extensions" /usr/share/gnome-shell/extensions; do
        [[ -f "$d/$1/metadata.json" ]] && return 0
    done
    return 1
}
ext_active() { # ACTIVE na sessão em curso (só com gnome-extensions e sessão)
    have gnome-extensions || return 2
    local st; st="$(gnome-extensions info "$1" 2>/dev/null | sed -n 's/^ *\(State\|Estado\): *//p' | head -1)"
    [[ -n "$st" ]] || return 2
    [[ "$st" == ACTIVE || "$st" == ENABLED ]]
}
fix_theme="rode: scripts/install.sh"
fix_gnome="rode: scripts/apply-gnome.sh"

# ---------------------------------------------------------------- sessão ---
DESKTOP="$(b1n_desktop)"
if [[ $DESKTOP == cinnamon ]]; then
section "Sessão"
cv="$(timeout 5 cinnamon --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)?' | head -1)"
if [[ -z "$cv" ]]; then r_fail "Cinnamon" "não encontrado (sudo apt install task-cinnamon-desktop)"
elif [[ "${cv%%.*}" -ge 6 ]]; then r_ok "Cinnamon" "$cv"
else r_warn "Cinnamon" "$cv (o tema foi feito para o Cinnamon 6)"; fi
if [[ "${XDG_CURRENT_DESKTOP:-}" == *Cinnamon* ]]; then r_ok "sessão" "${XDG_SESSION_TYPE:-?} · ${XDG_CURRENT_DESKTOP}"
else r_warn "sessão" "fora do Cinnamon (${XDG_CURRENT_DESKTOP:-?}): rode o --check dentro dele"; fi
DCONF_OK=0
if have dconf && dconf read /org/cinnamon/desktop/interface/gtk-theme >/dev/null 2>&1; then r_ok "dconf" "respondendo"; DCONF_OK=1
else r_fail "dconf" "não respondeu (rode dentro da sessão Cinnamon; pacote dconf-cli)"; fi
if [[ -f "$B1N_STATE_DIR/install.env" ]]; then r_ok "instalação registrada" "$(installed_env B1N_INSTALLED_AT)"
    case "$(installed_env B1N_ICONS)" in
        kora*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-Kora* ]] \
                   || r_fail "ícones Kora" "não baixaram (ficou $(installed_env B1N_ICON_THEME)) · rode: scripts/install.sh --icons kora" ;;
        colloid*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-Colloid* ]] \
                   || r_fail "ícones Colloid" "não baixaram (ficou $(installed_env B1N_ICON_THEME)) · rode: scripts/install.sh --icons colloid-grey" ;;
        elementary*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-elementary* ]] \
                   || r_fail "ícones elementary" "não instalados (ficou $(installed_env B1N_ICON_THEME)) · sudo apt install elementary-xfce-icon-theme e rode: scripts/install.sh --icons elementary-grey" ;;
    esac
else r_fail "instalação registrada" "install.env ausente: a instalação não chegou ao fim ($fix_theme)"; fi

section "Janelas e tema do Cinnamon"
fix_cinn="rode: scripts/apply-cinnamon.sh"
if [[ $DCONF_OK -eq 1 ]]; then
    w=/org/cinnamon/desktop/wm/preferences
    # no Cinnamon 6 o Muffin desenha a moldura com o tema GTK
    [[ "$(dr /org/cinnamon/desktop/interface/gtk-theme)" == b1n-dark ]] && r_ok "tema GTK e moldura (Muffin)" "b1n-dark: reta, contorno de 1 px, barra de 28 px" \
        || r_fail "tema GTK e moldura (Muffin)" "atual: $(dr /org/cinnamon/desktop/interface/gtk-theme) · $fix_cinn"
    grep -qsF "$B1N_MARK_BEGIN" "$CFG/gtk-3.0/gtk.css" && r_ok "apps GTK 3 e moldura" "cantos retos (~/.config/gtk-3.0/gtk.css)" \
        || r_fail "apps GTK 3 e moldura" "sem o CSS do b1n · $fix_theme"
    [[ "$(dr /org/cinnamon/theme/name)" == b1n-dark ]] && r_ok "painel e menus" "b1n-dark, cantos retos" \
        || r_fail "painel e menus" "atual: $(dr /org/cinnamon/theme/name) · $fix_cinn"
    v="$(dr $w/button-layout)"
    [[ "$v" == ":minimize,maximize,close" ]] && r_ok "botões das janelas" "— □ × à direita (Muffin e GTK iguais)" \
        || r_warn "botões das janelas" "atual: ${v:-padrão} · $fix_cinn"
    v="$(sed -n 's/^gtk-decoration-layout *= *//p' "$CFG/gtk-3.0/settings.ini" 2>/dev/null)"
    [[ "$v" == ":minimize,maximize,close" ]] && r_ok "botões dos apps GTK" "$v" \
        || r_warn "botões dos apps GTK" "atual: ${v:-padrão} · $fix_theme"
    v="$(dr $w/titlebar-font)"
    [[ "$v" == "$B1N_MONO_FONT"* ]] && r_ok "fonte dos títulos" "$v" || r_warn "fonte dos títulos" "atual: ${v:-padrão} · $fix_cinn"
    if have flameshot; then
        [[ "$(dconf read /org/cinnamon/desktop/keybindings/custom-keybindings/b1n-flameshot-area/binding 2>/dev/null)" == "['Print']" \
           && "$(dconf read /org/cinnamon/desktop/keybindings/custom-list 2>/dev/null)" == *b1n-flameshot-area* ]] \
            && r_ok "Print Screen" "Flameshot (seleção) · Shift+Print tela inteira" \
            || r_warn "Print Screen" "captura do Cinnamon · scripts/apply-app-profiles.sh --only flameshot"
        grep -qs '^X-B1n-Dark=true' "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/Flameshot.desktop" \
            && r_ok "Flameshot ao iniciar" "abre com a sessão$(pgrep -u "$USER" -x flameshot >/dev/null 2>&1 && echo ' · rodando agora')" \
            || r_warn "Flameshot ao iniciar" "não abre sozinho · scripts/apply-app-profiles.sh --only flameshot"
    fi
    v="$(dr /org/cinnamon/desktop/interface/font-name)"
    [[ "$v" == "$(b1n_ui_font)"* || "$v" == "Adwaita Sans"* || "$v" == "Inter"* || "$v" == "Cantarell"* ]] && r_ok "fonte dos apps" "$v" || r_fail "fonte dos apps" "atual: ${v:-padrão} · $fix_cinn"
    grep -qsF "$B1N_MARK_BEGIN" "$CFG/gtk-4.0/gtk.css" && r_ok "apps GTK 4/libadwaita" "cantos retos (~/.config/gtk-4.0/gtk.css)" \
        || r_fail "apps GTK 4/libadwaita" "cantos arredondados · $fix_theme"
    if [[ "$(dconf read /org/cinnamon/muffin/dynamic-workspaces 2>/dev/null)" == false \
          && "$(dr /org/cinnamon/desktop/keybindings/wm/switch-to-workspace-1)" == "['<Super>1']" ]]; then
        r_ok "áreas de trabalho" "$(dconf read /org/cinnamon/desktop/wm/preferences/num-workspaces) fixas · Super+N"
    else r_warn "áreas de trabalho" "padrão do Cinnamon, sem Super+N · $fix_cinn"; fi
    v="$(dconf read /org/gnome/terminal/legacy/profiles:/default 2>/dev/null | tr -d "'")"
    v="$(dr "/org/gnome/terminal/legacy/profiles:/:$v/font")"
    [[ "$v" == "$B1N_MONO_FONT"* ]] && r_ok "terminal" "$v · paleta b1n" || r_warn "terminal" "fonte atual: ${v:-padrão} · $fix_cinn"
    dconf read /org/cinnamon/desktop/background/picture-uri 2>/dev/null | grep -q 'backgrounds/b1n-dark/' \
        && r_ok "papel de parede" "Europa" || r_warn "papel de parede" "outro · $fix_cinn"
    [[ "$(dconf read /org/cinnamon/desktop/peripherals/touchpad/tap-to-click 2>/dev/null)" == true ]] \
        && r_ok "touchpad" "tocar clica" || r_warn "touchpad" "toque desligado · $fix_cinn"
else
    r_na "tema do Cinnamon" "dconf indisponível nesta sessão"
fi
if grep -qs 'b1n dark' /etc/lightdm/slick-greeter.conf; then r_ok "tela de login (slick-greeter)" "escura, fundo Europa"
elif [[ -x /usr/sbin/slick-greeter ]]; then r_warn "tela de login (slick-greeter)" "padrão · sudo scripts/setup-apps.sh --only login --no-upgrade"
elif [[ -f /etc/lightdm/lightdm-gtk-greeter.conf.d/90-b1n-dark.conf ]]; then r_ok "tela de login (LightDM)" "escura, fundo Europa"
elif [[ -x /usr/sbin/lightdm-gtk-greeter ]]; then r_warn "tela de login (LightDM)" "padrão · sudo scripts/setup-apps.sh --only login --no-upgrade"; fi
else
section "Sessão"
gv="$(timeout 5 gnome-shell --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)?' | head -1)"
if [[ -z "$gv" ]]; then r_fail "GNOME Shell" "não encontrado (sudo apt install task-gnome-desktop)"
elif [[ "${gv%%.*}" -ge 46 ]]; then r_ok "GNOME Shell" "$gv"
else r_warn "GNOME Shell" "$gv (o tema foi feito para o GNOME 46–48)"; fi
if [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]]; then r_ok "sessão" "${XDG_SESSION_TYPE:-?} · ${XDG_CURRENT_DESKTOP}"
else r_warn "sessão" "fora do GNOME (${XDG_CURRENT_DESKTOP:-?}): rode o --check dentro dele"; fi
DCONF_OK=0
if have dconf && dconf read /org/gnome/desktop/interface/gtk-theme >/dev/null 2>&1; then r_ok "dconf" "respondendo"; DCONF_OK=1
else r_fail "dconf" "não respondeu (rode dentro da sessão GNOME; pacote dconf-cli)"; fi
if [[ -f "$B1N_STATE_DIR/install.env" ]]; then r_ok "instalação registrada" "$(installed_env B1N_INSTALLED_AT)"
    case "$(installed_env B1N_ICONS)" in
        kora*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-Kora* ]] \
                   || r_fail "ícones Kora" "não baixaram (ficou $(installed_env B1N_ICON_THEME)) · rode: scripts/install.sh --icons kora" ;;
        colloid*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-Colloid* ]] \
                   || r_fail "ícones Colloid" "não baixaram (ficou $(installed_env B1N_ICON_THEME)) · rode: scripts/install.sh --icons colloid-grey" ;;
        elementary*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-elementary* ]] \
                   || r_fail "ícones elementary" "não instalados (ficou $(installed_env B1N_ICON_THEME)) · sudo apt install elementary-xfce-icon-theme e rode: scripts/install.sh --icons elementary-grey" ;;
    esac
else r_fail "instalação registrada" "install.env ausente: a instalação não chegou ao fim ($fix_theme)"; fi

# ----------------------------------------------------------- tema GNOME ---
section "Tema do GNOME"
if [[ $DCONF_OK -eq 1 ]]; then
    i=/org/gnome/desktop/interface
    v="$(dr $i/gtk-theme)"
    [[ "$v" == b1n-dark ]] && r_ok "tema GTK" "$v" || r_fail "tema GTK" "atual: ${v:-Adwaita} · $fix_gnome"
    v="$(dr $i/color-scheme)"
    [[ "$v" == prefer-dark ]] && r_ok "modo escuro" "$v" || r_fail "modo escuro" "atual: ${v:-padrão} · $fix_gnome"
    v="$(dr $i/font-name)"
    [[ "$v" == "$(b1n_ui_font)"* || "$v" == "Adwaita Sans"* || "$v" == "Inter"* || "$v" == "Cantarell"* ]] && r_ok "fonte dos apps" "$v" || r_fail "fonte dos apps" "atual: ${v:-padrão} · $fix_gnome"
    v="$(dr /org/gnome/desktop/wm/preferences/titlebar-font)"
    [[ "$v" == "$B1N_MONO_FONT"* ]] && r_ok "fonte dos títulos" "$v" || r_warn "fonte dos títulos" "atual: ${v:-padrão} · $fix_gnome"
    v="$(dr $i/icon-theme)"
    want="$(installed_env B1N_ICON_THEME)"
    case "$v" in
        "") r_fail "ícones" "padrão do sistema · $fix_theme" ;;
        "$want") r_ok "ícones" "$v" ;;
        b1n-*|Papirus*|kora*) if [[ -n "$want" ]]; then r_fail "ícones" "atual: $v, instalado: $want · $fix_gnome"
                              else r_ok "ícones" "$v"; fi ;;
        *) r_warn "ícones" "$v (não é um tema b1n)" ;;
    esac
    [[ -n "$v" && ! -f "$DATA/icons/$v/index.theme" && ! -f "/usr/share/icons/$v/index.theme" ]] \
        && r_fail "tema de ícones instalado" "$v não encontrado"

    ut=user-theme@gnome-shell-extensions.gcampax.github.com
    [[ -f "$HOME/.themes/b1n-dark/gnome-shell/gnome-shell.css" ]] && r_ok "arquivos do tema do Shell" "" \
        || r_fail "arquivos do tema do Shell" "ausentes · $fix_theme"
    if ! ext_installed "$ut"; then r_fail "User Themes" "ausente · sudo apt install gnome-shell-extensions"
    elif ext_on "$ut" && [[ "$(dr /org/gnome/shell/extensions/user-theme/name)" == b1n-dark ]]; then
        ext_active "$ut"; rc=$?
        if [[ $rc -eq 1 ]]; then r_warn "barra superior suspensa" "ligada, mas carrega só depois de sair e entrar"
        else r_ok "barra superior suspensa" "tema do Shell b1n-dark"; fi
    else r_fail "barra superior suspensa" "tema do Shell não ligado · $fix_gnome"; fi
    ext_installed b1n-dark@b1n-dark && ext_on b1n-dark@b1n-dark && r_ok "extensão b1n-dark (áreas na barra e dock)" "" \
        || r_fail "extensão b1n-dark (áreas na barra e dock)" "não ligada · $fix_gnome"
    if ext_installed monitor-sefaz@b1n; then
        ext_on monitor-sefaz@b1n && r_ok "Monitor SEFAZ" "bandeira de $(dr /org/gnome/shell/extensions/monitor-sefaz/estado-principal | grep . || echo SP) na barra" \
            || r_warn "Monitor SEFAZ" "instalado, mas desligado (app Extensões) ou esperando sair e entrar"
    else
        r_na "Monitor SEFAZ" "não instalado (--no-sefaz) · para instalar: scripts/apply-gnome.sh --layout keep"
    fi
    v="$(dconf read /org/gnome/desktop/wm/preferences/num-workspaces 2>/dev/null)"
    if [[ "$(dconf read /org/gnome/mutter/dynamic-workspaces 2>/dev/null)" == false \
          && "$(dr /org/gnome/desktop/wm/keybindings/switch-to-workspace-1)" == "['<Super>1']" ]]; then
        r_ok "áreas de trabalho" "${v:-4} fixas · Super+1…${v:-4}"
    else r_warn "áreas de trabalho" "dinâmicas do GNOME, sem Super+N · $fix_gnome"; fi

    layout="$(installed_env B1N_LAYOUT)"
    if [[ "$layout" == mac || -f "$B1N_STATE_DIR/gnome-layout/applied" ]]; then
        dock=""
        for u in dash-to-dock@micxgx.gmail.com ubuntu-dock@ubuntu.com; do ext_installed "$u" && { dock="$u"; break; }; done
        if [[ -z "$dock" ]]; then r_fail "dock" "Dash to Dock ausente · sudo apt install gnome-shell-extension-dashtodock; depois $fix_gnome"
        elif ext_on "$dock" && [[ "$(dr /org/gnome/shell/extensions/dash-to-dock/dock-position)" == BOTTOM ]]; then
            r_ok "dock" "embaixo, translúcida, some perto das janelas ($dock)"
        else r_fail "dock" "não aplicada · $fix_gnome"; fi
        tray=""
        for u in appindicatorsupport@rgcjonas.gmail.com ubuntu-appindicators@ubuntu.com; do ext_installed "$u" && { tray="$u"; break; }; done
        if [[ -n "$tray" ]] && ext_on "$tray"; then r_ok "ícones de bandeja" "AppIndicator"
        else r_warn "ícones de bandeja" "AppIndicator ausente ou desligado · sudo apt install gnome-shell-extension-appindicator"; fi
    else
        r_na "dock" "mantida (--layout keep)"
    fi
    [[ "$(dconf read /org/gnome/shell/disable-user-extensions 2>/dev/null)" == true ]] \
        && r_fail "extensões" "desligadas no app Extensões · ligue a chave geral"
    v="$(dconf read /org/gnome/terminal/legacy/profiles:/default 2>/dev/null | tr -d "'")"
    v="$(dr "/org/gnome/terminal/legacy/profiles:/:$v/font")"
    [[ "$v" == "$B1N_MONO_FONT"* ]] && r_ok "terminal" "$v · paleta b1n" || r_warn "terminal" "fonte atual: ${v:-padrão} · $fix_gnome"
    if have flameshot; then
        k=/org/gnome/settings-daemon/plugins/media-keys
        [[ "$(dconf read $k/custom-keybindings/b1n-flameshot-area/binding 2>/dev/null)" == "'Print'" \
           && "$(dconf read $k/custom-keybindings 2>/dev/null)" == *b1n-flameshot-area* \
           && "$(dconf read /org/gnome/shell/keybindings/show-screenshot-ui 2>/dev/null)" != *"'Print'"* ]] \
            && r_ok "Print Screen" "Flameshot (seleção) · Shift+Print tela inteira" \
            || r_warn "Print Screen" "captura do GNOME · scripts/apply-app-profiles.sh --only flameshot"
        grep -qs '^X-B1n-Dark=true' "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/Flameshot.desktop" \
            && r_ok "Flameshot ao iniciar" "abre com a sessão$(pgrep -u "$USER" -x flameshot >/dev/null 2>&1 && echo ' · rodando agora')" \
            || r_warn "Flameshot ao iniciar" "não abre sozinho · scripts/apply-app-profiles.sh --only flameshot"
    fi
    if dconf read /org/gnome/desktop/background/picture-uri-dark 2>/dev/null | grep -q 'backgrounds/b1n-dark/'; then r_ok "papel de parede" "Europa"
    else r_warn "papel de parede" "não é o Europa (opção --no-wallpaper ou alterado depois)"; fi
    pw=/org/gnome/settings-daemon/plugins/power
    if [[ "$(dr $pw/sleep-inactive-ac-type)" == nothing && "$(dr $pw/sleep-inactive-battery-type)" == nothing \
          && "$(dconf read /org/gnome/desktop/session/idle-delay 2>/dev/null)" == "uint32 0" ]]; then
        r_ok "energia (sessão)" "sem suspensão por inatividade, tela sempre acesa"
    else
        r_warn "energia (sessão)" "suspensão/tela no padrão do GNOME · $fix_gnome"
    fi
    [[ "$(dconf read /org/gnome/desktop/peripherals/touchpad/tap-to-click 2>/dev/null)" == true ]] \
        && r_ok "touchpad" "tocar clica" || r_warn "touchpad" "toque desligado · $fix_gnome"
else
    r_na "tema do GNOME" "dconf indisponível nesta sessão"
fi
fi
if grep -qs '^HandleLidSwitch=lock' /etc/systemd/logind.conf.d/90-b1n-lid.conf; then
    r_ok "tampa do notebook" "fechar bloqueia a tela, sem suspender (logind)"
elif grep -qs '^HandleLidSwitch=ignore' /etc/systemd/logind.conf.d/90-b1n-lid.conf; then
    r_warn "tampa do notebook" "versão antiga (não bloqueia) · sudo scripts/setup-apps.sh --only power --no-upgrade"
else
    r_warn "tampa do notebook" "padrão do sistema (suspende) · sudo scripts/setup-apps.sh --only power --no-upgrade"
fi
if [[ $DESKTOP == cinnamon ]]; then :
elif [[ -f /etc/dconf/db/gdm.d/90-b1n-dark ]]; then r_ok "tela de login (GDM)" "escura, Adwaita Sans, toque para clicar"
elif have gdm3 || [[ -x /usr/sbin/gdm3 ]]; then r_warn "tela de login (GDM)" "padrão · sudo scripts/setup-apps.sh --only login --no-upgrade"; fi
grep -qs 'QT_QPA_PLATFORMTHEME=qt5ct' "$CFG/environment.d/90-b1n-dark.conf" && r_ok "apps Qt" "qt5ct/qt6ct pelo ~/.config/environment.d" \
    || r_fail "apps Qt" "$CFG/environment.d/90-b1n-dark.conf ausente · $fix_theme"
if have qt6ct || have qt5ct; then
    [[ "${QT_QPA_PLATFORMTHEME:-}" == qt5ct || "${QT_QPA_PLATFORMTHEME:-}" == qt6ct ]] \
        && r_ok "apps Qt nesta sessão" "QT_QPA_PLATFORMTHEME=$QT_QPA_PLATFORMTHEME" \
        || r_warn "apps Qt nesta sessão" "vale depois de sair e entrar de novo"
else
    r_warn "qt5ct/qt6ct" "não instalados · sudo scripts/setup-apps.sh --only base --no-upgrade"
fi

# --------------------------------------------------------- fontes e GTK ---
section "Fontes e GTK"
fonts="$(fc-list : family 2>/dev/null || true)"
if [[ "$B1N_MONO" == sistema ]]; then
    r_ok "fonte mono" "a do sistema: $B1N_MONO_FONT $B1N_MONO_SIZE (--mono sistema)"
else
    grep -qiF "$B1N_MONO_FONT" <<<"$fonts" && r_ok "$B1N_MONO_FONT" "fonte mono escolhida ($B1N_MONO)" \
        || r_fail "$B1N_MONO_FONT" "$fix_theme (baixa da release oficial das Nerd Fonts)"
fi
uiw="$(b1n_ui_wanted)"
if [[ -n "$uiw" ]]; then
    grep -qiF "$uiw" <<<"$fonts" && r_ok "fonte dos apps" "$uiw (--ui-font $(b1n_ui_choice))" \
        || r_fail "fonte dos apps" "$uiw ausente · $fix_theme"
fi
if [[ "$(b1n_ui_choice)" == sistema ]]; then r_ok "fonte da tela de login" "$(b1n_ui_font) (a do sistema)"
elif grep -qi "Adwaita Sans" <<<"$fonts"; then r_ok "fonte da tela de login" "Adwaita Sans"
elif grep -qiE "^Inter|,Inter" <<<"$fonts"; then r_ok "fonte da tela de login" "Inter (sem a Adwaita Sans no repositório)"
elif grep -qi "Cantarell" <<<"$fonts"; then r_warn "fonte da tela de login" "Cantarell · sudo apt install fonts-adwaita-sans"
else r_fail "fonte da tela de login" "sudo apt install fonts-adwaita-sans"; fi
if [[ "$B1N_MONO" != sistema ]]; then
    grep -qi "JetBrains Mono" <<<"$fonts" && r_ok "JetBrains Mono" "" || r_fail "JetBrains Mono" "sudo apt install fonts-jetbrains-mono"
fi
[[ -f "$CFG/fontconfig/conf.d/99-b1n-typography.conf" ]] && r_ok "fontconfig b1n" "" || r_fail "fontconfig b1n" "$fix_theme"
[[ -f "$HOME/.themes/b1n-dark/index.theme" ]] && r_ok "tema GTK" "$HOME/.themes/b1n-dark" || r_fail "tema GTK" "$fix_theme"
v="$(sed -n 's/^gtk-theme-name *= *//p' "$CFG/gtk-3.0/settings.ini" 2>/dev/null)"
[[ "$v" == b1n-dark ]] && r_ok "GTK 3 settings.ini" "$v" || r_fail "GTK 3 settings.ini" "atual: ${v:-padrão} · $fix_theme"
if have gsettings; then
    v="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
    [[ "$v" == "'b1n-dark'" ]] && r_ok "GSettings (GTK 4, portal)" "$v" \
        || r_warn "GSettings (GTK 4, portal)" "atual: ${v:-?} ($fix_theme)"
    v="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"
    [[ "$v" == "'prefer-dark'" ]] && r_ok "modo escuro (portal)" "$v" || r_warn "modo escuro (portal)" "atual: ${v:-?}"
fi
if have flatpak; then
    flatpak override --user --show 2>/dev/null | grep -q 'GTK_THEME=b1n-dark\|\.themes' \
        && r_ok "Flatpak (override do usuário)" "" || r_warn "Flatpak (override do usuário)" "não aplicado · $fix_theme"
else
    r_na "Flatpak" "não instalado"
fi

# ---------------------------------------------------------- navegadores ---
section "Navegadores"
ff_bin=""
for b in firefox-esr firefox; do have "$b" && { ff_bin="$b"; break; }; done
if [[ -n "$ff_bin" ]]; then
    pol=""
    for f in /etc/firefox-esr/policies/policies.json /etc/firefox/policies/policies.json; do
        grep -qs 'toolkit.legacyUserProfileCustomizations.stylesheets' "$f" && pol="$f"
    done
    [[ -n "$pol" ]] && r_ok "Firefox: política do sistema" "$pol" \
        || r_warn "Firefox: política do sistema" "ausente · sudo scripts/setup-apps.sh --only browsers --no-upgrade"
    n=0 m=0 bad=""
    for root in "$HOME/.mozilla/firefox" "$CFG/mozilla/firefox"; do
        for d in "$root"/*/; do
            [[ -f "$d/prefs.js" ]] || continue
            n=$((n + 1))
            grep -qs 'b1n-dark' "$d/user.js" && m=$((m + 1))
            t="$(sed -n 's/^user_pref("extensions.activeThemeID", "\(.*\)");/\1/p' "$d/prefs.js")"
            [[ -n "$t" && "$t" != default-theme@mozilla.org ]] && bad="$t"
        done
    done
    if [[ $n -eq 0 ]]; then r_warn "Firefox: perfis" "nenhum perfil ainda; rode scripts/apply-app-profiles.sh --only firefox"
    elif [[ $m -eq $n ]]; then r_ok "Firefox: perfis" "$m de $n com o perfil b1n"
    else r_warn "Firefox: perfis" "$m de $n com o perfil b1n · scripts/apply-app-profiles.sh --only firefox"; fi
    [[ -n "$bad" ]] && r_warn "Firefox: tema" "usando '$bad': escolha 'Sistema' em Extensões e temas → Temas"
else
    r_na "Firefox" "não instalado"
fi
if have google-chrome-stable; then
    grep -qs '"system_theme"' /opt/google/chrome/initial_preferences \
        && r_ok "Chrome: perfis novos" "tema GTK + $([[ "$DESKTOP" == cinnamon ]] && echo 'barra do sistema' || echo 'abas na barra de título')" \
        || r_warn "Chrome: perfis novos" "sem initial_preferences · sudo scripts/setup-apps.sh --only browsers --no-upgrade"
    n=0 m=0 frame=true frame_txt="abas na barra de título"
    # no Cinnamon o Chrome usa a barra do sistema (moldura reta do Muffin)
    [[ "$DESKTOP" == cinnamon ]] && frame=false frame_txt="barra do sistema"
    for f in "$CFG"/google-chrome/*/Preferences; do
        [[ -f "$f" ]] || continue
        n=$((n + 1))
        grep -q '"system_theme":1' "$f" && grep -q "\"custom_chrome_frame\":$frame" "$f" && m=$((m + 1))
    done
    if [[ $n -eq 0 ]]; then r_na "Chrome: perfis" "nunca aberto (o perfil novo já nasce com o tema)"
    elif [[ $m -eq $n ]]; then r_ok "Chrome: perfis" "$m de $n com tema GTK e $frame_txt"
    else r_warn "Chrome: perfis" "$m de $n · feche o Chrome e rode scripts/apply-app-profiles.sh --only chrome"; fi
else
    r_na "Google Chrome" "não instalado"
fi
web=() bad=0
for f in "${XDG_DATA_HOME:-$HOME/.local/share}"/applications/b1n-webapp-*.desktop; do
    [[ -f "$f" ]] || continue
    web+=("$(sed -n 's/^Name=//p' "$f" | head -1)")
    # Exec="python3" "lançador" regras -- "navegador" … (ou só o navegador)
    ex="$(sed -n 's/^Exec=.* -- "\([^"]*\)".*/\1/p' "$f")"
    [[ -n "$ex" ]] || ex="$(sed -n 's/^Exec="\([^"]*\)".*/\1/p' "$f")"
    [[ -x "$ex" ]] || bad=1
    la="$(sed -n 's/^Exec="python3" "\([^"]*\)".*/\1/p' "$f")"
    [[ -z "$la" || -f "$la" ]] || bad=1
done
if [[ ${#web[@]} -eq 0 ]]; then
    r_warn "Apps web" "nenhum · scripts/webapps.sh (ChatGPT, Claude, Discord, WhatsApp, Outlook e Teams)"
elif [[ $bad -eq 1 ]]; then
    r_warn "Apps web" "o navegador dos atalhos sumiu · rode scripts/webapps.sh de novo"
else
    r_ok "Apps web" "$(IFS=,; echo "${web[*]}" | sed 's/,/, /g')"
fi

# ----------------------------------------------------------- aplicativos ---
section "Aplicativos do catálogo"
if have python3; then
    python3 - "$ROOT/installer/catalog.json" <<'PY'
import json, shutil, subprocess, sys
cat = json.load(open(sys.argv[1], encoding="utf-8"))
def deb(p):
    r = subprocess.run(["dpkg-query", "-W", "-f=${Status}", p], capture_output=True, text=True)
    return r.stdout.strip() == "install ok installed"
def fp(a):
    return bool(shutil.which("flatpak")) and subprocess.run(
        ["flatpak", "info", a], capture_output=True).returncode == 0
def ok(c):
    if "deb" in c: return deb(c["deb"])
    if "flatpak" in c: return fp(c["flatpak"])
    if "deb_all" in c: return all(deb(p) for p in c["deb_all"])
    if "any" in c:
        rs = [ok(x) for x in c["any"]]
        return None if None in rs else any(rs)
    return None
have, miss = [], []
for it in cat["items"]:
    r = ok(it.get("check", {}))
    if r is None: continue
    (have if r else miss).append(it["name"])
print(f"  instalados ({len(have)}): " + ", ".join(have))
if miss:
    print(f"  ausentes  ({len(miss)}): " + ", ".join(miss))
PY
fi

echo
printf '  %s%d OK%s · %s%d aviso(s)%s · %s%d falha(s)%s\n' "$_c_green" "$N_OK" "$_c_off" \
    "$_c_amber" "$N_WARN" "$_c_off" "$_c_red" "$N_FAIL" "$_c_off"
if [[ $N_FAIL -gt 0 ]]; then
    echo "  Para enviar o diagnóstico: ./b1n-dark-installer --report"
    exit 1
fi
exit 0
