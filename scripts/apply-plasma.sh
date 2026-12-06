#!/usr/bin/env bash
# ==========================================================================
# b1n dark — aplica o visual no KDE Plasma 6 (Debian 13, Wayland ou X11).
#
#   apply-plasma.sh                 tema + layout macOS (padrão)
#   apply-plasma.sh --layout keep   só o tema; painéis ficam como estão
#   apply-plasma.sh --restore       volta tudo ao estado anterior
#
# Tema: esquema de cores B1nDark, Plasma Style b1n-dark (painéis e popups
# retos, borda de 1px), decoração de janelas b1n-dark (Aurorae: barra de 26 px,
# — □ × à direita), fontes IBM Plex Sans / JetBrains Mono, ícones, Konsole,
# Dolphin em detalhes com pastas expansíveis, papel de parede e tela de
# bloqueio com o mapa tático.
#
# Layout macOS: barra fina no topo (menu · relógio no centro · bandeja) e dock
# flutuante embaixo, só com ícones, ajustada ao conteúdo e que se afasta das
# janelas. Recursos nativos do Plasma: nada de programa extra.
#
# Antes da primeira mudança, cada arquivo de configuração tocado é salvo em
# ~/.local/state/b1n-dark/backup/ e o --restore o devolve como era.
#
# Variáveis: ICON_THEME (padrão: o instalado pelo install.sh, senão breeze-dark)
# ==========================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

ACTION=apply
B1N_ARGS=("$@")
LAYOUT=mac
DO_WALLPAPER=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --restore)      ACTION=restore ;;
        --layout)       LAYOUT="${2:?informe mac ou keep}"; shift ;;
        --no-layout)    LAYOUT=keep ;;
        --no-wallpaper) DO_WALLPAPER=0 ;;
        -h|--help)      sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done
[[ $LAYOUT == mac || $LAYOUT == keep ]] || die "--layout aceita mac ou keep."
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
b1n_log_start "plasma-$ACTION" "${B1N_ARGS[@]}"

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
KDE="$ROOT/kde"
WALL="$DATA/wallpapers/b1n-dark/contents/images/3840x2160.jpg"
STATE_LAYOUT="$B1N_STATE_DIR/plasma-layout"

# Arquivos de configuração que este script altera (salvos uma vez)
KDE_FILES=(kdeglobals kwinrc plasmarc konsolerc dolphinrc kscreenlockerrc
           plasma-org.kde.plasma.desktop-appletsrc plasmashellrc)

# Plasma 6 (kwriteconfig6) com alternativa para o 5
KWC="$(command -v kwriteconfig6 || command -v kwriteconfig5 || true)"

kwc() { "$KWC" --notify "$@" 2>/dev/null || "$KWC" "$@"; }

plasma_running() { pgrep -u "$EUID" -x plasmashell >/dev/null 2>&1; }

dbus_call() { # destino caminho método [args...]
    have dbus-send || return 1
    dbus-send --session --type=method_call --print-reply "$@" >/dev/null 2>&1
}

# Executa um script no plasmashell; se ele recusar, mostra a resposta no log.
eval_plasma_script() {
    have dbus-send || { warn "dbus-send ausente (pacote dbus-bin)"; return 1; }
    local out
    if out="$(dbus-send --session --type=method_call --print-reply --dest=org.kde.plasmashell \
              /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1)"; then
        return 0
    fi
    printf '%s\n' "$out" | sed 's/^/    plasmashell: /' >&2
    return 1
}

# Roda um comando do KDE; em caso de erro mostra a saída dele (vai para o log).
kde_cmd() {
    local out
    if out="$("$@" 2>&1)"; then return 0; fi
    printf '%s\n' "$out" | sed "s/^/    $1: /" >&2
    return 1
}

kwin_reconfigure() { dbus_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure || true; }

# Avisa os apps KDE abertos que paleta, fontes e estilo mudaram
notify_kde_apps() {
    local t
    for t in 0 1 2 3 4; do   # paleta, fontes, estilo, configurações, ícones
        dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange \
            "int32:$t" int32:0 2>/dev/null || true
    done
}

stop_plasmashell() {
    plasma_running || return 0
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        systemctl --user stop plasma-plasmashell.service
    else
        (kquitapp6 plasmashell || kquitapp5 plasmashell) >/dev/null 2>&1 || pkill -u "$EUID" -x plasmashell || true
    fi
    local _; for _ in $(seq 1 30); do plasma_running || return 0; sleep 0.2; done
    pkill -u "$EUID" -x plasmashell 2>/dev/null || true
}

start_plasmashell() {
    plasma_running && return 0
    [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || return 0
    if systemctl --user cat plasma-plasmashell.service >/dev/null 2>&1 \
       && systemctl --user start plasma-plasmashell.service 2>/dev/null; then
        return 0
    fi
    if have kstart; then
        kstart plasmashell >/dev/null 2>&1 && return 0
    fi
    setsid plasmashell >/dev/null 2>&1 < /dev/null &
    sleep 3
    plasma_running || warn "não consegui reiniciar o plasmashell: rode 'plasmashell &' ou saia e entre de novo"
}

backup_kde_files() {
    local f
    for f in "${KDE_FILES[@]}"; do backup_once "$CFG/$f" "kde-$f"; done
    backup_once "$DATA/dolphin/view_properties/global/.directory" kde-dolphin-global-view
}

install_assets() {
    step "Arquivos do tema KDE"
    install -Dm0644 "$KDE/color-schemes/B1nDark.colors" "$DATA/color-schemes/B1nDark.colors"
    local d
    for d in "plasma/desktoptheme/b1n-dark:desktoptheme/b1n-dark" "aurorae/themes/b1n-dark:aurorae/b1n-dark" \
             "wallpapers/b1n-dark:wallpaper/b1n-dark"; do
        rm -rf "${DATA:?}/${d%%:*}"
        mkdir -p "$(dirname "$DATA/${d%%:*}")"
        cp -r "$KDE/${d#*:}" "$DATA/${d%%:*}"
    done
    install -Dm0644 "$KDE/konsole/b1n-dark.colorscheme" "$DATA/konsole/b1n-dark.colorscheme"
    install -Dm0644 "$KDE/konsole/b1n.profile" "$DATA/konsole/b1n.profile"
    ok "esquema de cores, Plasma Style, decoração de janelas, Konsole e papel de parede"
}

icon_theme() {
    local t="${ICON_THEME:-}"
    if [[ -z "$t" ]]; then
        for t in b1n-Nordzy b1n-Papirus-Dark Papirus-Dark breeze-dark; do
            [[ -f "$DATA/icons/$t/index.theme" || -f "/usr/share/icons/$t/index.theme" ]] && break
        done
    fi
    printf '%s' "$t"
}

apply_settings() {
    step "Cores, estilo e fontes"
    # fontes no formato do Qt 6 (QFont::toString, 16 campos)
    local sans="IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    local sans_med="IBM Plex Sans,10,-1,5,500,0,0,0,0,0,0,0,0,0,0,1"
    local small="IBM Plex Sans,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    local mono="JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    if have plasma-apply-colorscheme; then
        kde_cmd plasma-apply-colorscheme B1nDark || kwc --file kdeglobals --group General --key ColorScheme B1nDark
    else
        kwc --file kdeglobals --group General --key ColorScheme B1nDark
    fi
    kwc --file kdeglobals --group KDE     --key widgetStyle Breeze
    kwc --file kdeglobals --group General --key font "$sans"
    kwc --file kdeglobals --group General --key menuFont "$sans"
    kwc --file kdeglobals --group General --key toolBarFont "$sans"
    kwc --file kdeglobals --group General --key smallestReadableFont "$small"
    kwc --file kdeglobals --group General --key fixed "$mono"
    kwc --file kdeglobals --group WM      --key activeFont "$sans_med"
    local icons; icons="$(icon_theme)"
    kwc --file kdeglobals --group Icons --key Theme "$icons"
    ok "B1nDark · IBM Plex Sans 10 · JetBrains Mono 10 · ícones $icons"

    step "Plasma Style e decoração de janelas"
    # descarta o cache de SVG do tema (senão o Plasma segue com a versão antiga)
    rm -f "${XDG_CACHE_HOME:-$HOME/.cache}"/plasma_theme_b1n-dark* \
          "${XDG_CACHE_HOME:-$HOME/.cache}"/plasma-svgelements-b1n-dark* 2>/dev/null || true
    if have plasma-apply-desktoptheme; then
        # já ativo: troca e volta para o Plasma recarregar os SVGs novos
        if [[ "$(kreadconfig6 --file plasmarc --group Theme --key name 2>/dev/null)" == b1n-dark ]]; then
            plasma-apply-desktoptheme breeze-dark >/dev/null 2>&1 || true
        fi
        kde_cmd plasma-apply-desktoptheme b1n-dark || kwc --file plasmarc --group Theme --key name b1n-dark
    else
        kwc --file plasmarc --group Theme --key name b1n-dark
    fi
    local g=org.kde.kdecoration2
    kwc --file kwinrc --group $g --key library org.kde.kwin.aurorae
    kwc --file kwinrc --group $g --key theme __aurorae__svg__b1n-dark
    kwc --file kwinrc --group $g --key BorderSize Tiny
    kwc --file kwinrc --group $g --key BorderSizeAuto false
    kwc --file kwinrc --group $g --key ButtonsOnLeft M
    kwc --file kwinrc --group $g --key ButtonsOnRight IAX
    kwin_reconfigure
    ok "painéis e popups retos · janelas com barra de 26 px e — □ × à direita"

    step "Konsole e Dolphin"
    kwc --file konsolerc --group "Desktop Entry" --key DefaultProfile b1n.profile
    kwc --file dolphinrc --group General --key GlobalViewProps true
    kwc --file dolphinrc --group DetailsMode --key PreviewSize 16
    kwc --file dolphinrc --group DetailsMode --key ExpandableFolders true
    kwc --file dolphinrc --group DetailsMode --key SidePadding 4
    local view="$DATA/dolphin/view_properties/global/.directory"
    mkdir -p "$(dirname "$view")"
    "$KWC" --file "$view" --group Dolphin --key ViewMode 1
    "$KWC" --file "$view" --group Dolphin --key Version 4
    "$KWC" --file "$view" --group Settings --key HiddenFilesShown false
    ok "Konsole com o perfil b1n · Dolphin em detalhes com pastas expansíveis"

    if [[ $DO_WALLPAPER -eq 1 ]]; then
        step "Papel de parede e tela de bloqueio"
        local grp=(--file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General)
        kwc "${grp[@]}" --key Image "file://$WALL"
        kwc "${grp[@]}" --key PreviewImage "file://$WALL"
        if plasma_running && have plasma-apply-wallpaperimage; then
            if kde_cmd plasma-apply-wallpaperimage "$WALL"; then ok "mapa tático na área de trabalho"
            else warn "o Plasma não aceitou o papel de parede; aplique em Configurações → Papel de parede"; fi
        else
            warn "plasmashell não está rodando: papel de parede da área de trabalho fica para depois"
        fi
        ok "mapa tático na tela de bloqueio"
    fi
    notify_kde_apps
}

# ------------------------------------------------------- layout macOS ---
DOCK_APPS=(
    "org.kde.dolphin"
    "google-chrome|firefox-esr|firefox|org.mozilla.firefox"
    "org.kde.konsole"
    "code|com.visualstudio.code"
    "org.telegram.desktop|telegramdesktop"
    "com.discordapp.Discord"
    "com.github.IsmaelMartinez.teams_for_linux"
    "com.ktechpit.whatsie"
    "chatgpt"
    "claude-desktop"
    "com.spotify.Client"
    "com.obsproject.Studio"
    "dbeaver-ce|io.dbeaver.DBeaverCommunity"
    "systemsettings"
)

desktop_exists() {
    local id="$1" d
    for d in "$DATA/applications" /usr/share/applications /usr/local/share/applications \
             "$DATA/flatpak/exports/share/applications" /var/lib/flatpak/exports/share/applications; do
        [[ -f "$d/$id.desktop" ]] && return 0
    done
    return 1
}

dock_launchers_js() {
    local entry alt out=()
    for entry in "${DOCK_APPS[@]}"; do
        IFS='|' read -ra alts <<<"$entry"
        for alt in "${alts[@]}"; do
            if desktop_exists "$alt"; then out+=("\"applications:$alt.desktop\""); break; fi
        done
    done
    local IFS=,
    printf '[%s]' "${out[*]}"
}

layout_script() {
    local launchers; launchers="$(dock_launchers_js)"
    cat <<JS
// b1n dark — barra superior + dock (gerado por apply-plasma.sh)
var old = panels();
for (var i = 0; i < old.length; i++) { old[i].remove(); }

var bar = new Panel;
bar.location = "top";
bar.height = 28;
bar.floating = false;
bar.hiding = "none";
bar.addWidget("org.kde.plasma.kickoff");
bar.addWidget("org.kde.plasma.panelspacer");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", 1);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd d MMM");
clock.writeConfig("use24hFormat", 2);
clock.writeConfig("autoFontAndSize", false);
clock.writeConfig("fontFamily", "IBM Plex Sans");
clock.writeConfig("fontWeight", 500);
clock.writeConfig("fontSize", 10);
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.systemtray");

var dock = new Panel;
dock.location = "bottom";
dock.height = 52;
dock.floating = true;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.hiding = "dodgewindows";
var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", $launchers);
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("groupingStrategy", 1);
tasks.writeConfig("iconSpacing", 1);
JS
}

apply_layout() {
    step "Layout macOS (barra superior + dock)"
    if ! plasma_running; then
        warn "plasmashell não está rodando: rode de novo dentro da sessão Plasma para aplicar o layout"
        return 0
    fi
    mkdir -p "$STATE_LAYOUT"
    layout_script > "$STATE_LAYOUT/last-layout.js"
    if eval_plasma_script "$(cat "$STATE_LAYOUT/last-layout.js")"; then
        touch "$STATE_LAYOUT/applied"
        ok "barra de 28 px no topo · dock flutuante embaixo, só ícones, afasta-se das janelas"
    else
        warn "o Plasma recusou o script de layout (veja $STATE_LAYOUT/last-layout.js)"
    fi
}

# ---------------------------------------------------------- restaurar ---
restore() {
    step "Restaurando o KDE"
    local f restarted=0
    if plasma_running; then stop_plasmashell; restarted=1; fi
    for f in "${KDE_FILES[@]}"; do
        if restore_backup "$CFG/$f" "kde-$f"; then ok "$f"; fi
    done
    if restore_backup "$DATA/dolphin/view_properties/global/.directory" kde-dolphin-global-view; then
        ok "visão padrão do Dolphin"
    fi
    rm -rf "${DATA:?}/plasma/desktoptheme/b1n-dark" "${DATA:?}/aurorae/themes/b1n-dark" \
           "${DATA:?}/wallpapers/b1n-dark"
    rm -f "$DATA/color-schemes/B1nDark.colors" "$DATA/konsole/b1n-dark.colorscheme" "$DATA/konsole/b1n.profile"
    rmdir "$DATA/color-schemes" "$DATA/konsole" "$DATA/aurorae/themes" "$DATA/aurorae" \
          "$DATA/plasma/desktoptheme" "$DATA/plasma" "$DATA/wallpapers" \
          "$DATA/dolphin/view_properties/global" "$DATA/dolphin/view_properties" "$DATA/dolphin" 2>/dev/null || true
    rm -rf "$STATE_LAYOUT"
    kwin_reconfigure
    notify_kde_apps
    if [[ $restarted -eq 1 ]]; then start_plasmashell; fi
    ok "configurações do KDE como antes"
}

[[ -n "$KWC" ]] || die "kwriteconfig6 não encontrado: rode dentro do KDE Plasma (pacote libkf6config-bin)."

case "$ACTION" in
    apply)
        mkdir -p "$B1N_STATE_DIR"
        backup_kde_files
        install_assets
        apply_settings
        if [[ $LAYOUT == mac ]]; then apply_layout; fi
        ;;
    restore) restore ;;
esac
