#!/usr/bin/env bash
# ==========================================================================
# b1n dark — aplica o visual no Xfce 4.18/4.20 (Debian 13, X11).
#
#   apply-xfce.sh                 tema + layout macOS (padrão)
#   apply-xfce.sh --layout keep   só o tema; painéis ficam como estão
#   apply-xfce.sh --restore       volta tudo ao estado anterior
#   apply-xfce.sh --keep-power    não mexe na energia (suspensão, tampa, tela)
#
# Tema: GTK b1n-dark, janelas b1n-dark (xfwm4: barra de 24 px, contorno de
# 1 px, — □ × à direita), fontes IBM Plex Sans / JetBrains Mono, ícones,
# notificações, xfce4-terminal, Thunar em detalhes e o mapa tático de fundo.
#
# Layout macOS: barra suspensa no topo, a 8 px das bordas (⏻ menu 1 2 3 4 ·
# relógio · CPU RAM TEMP BAT │ bandeja) e dock translúcida embaixo, só com ícones juntos, ajustada ao conteúdo e que se esconde
# quando uma janela encosta (docklike; sem ele, lançadores + lista de tarefas).
#
# Tudo é gravado pelo xfconf (o mesmo caminho das Configurações do Xfce).
# Antes da primeira mudança, os canais tocados e ~/.config/xfce4/panel são
# salvos em ~/.local/state/b1n-dark/backup/ e o --restore os devolve.
#
# Energia (notebook): nunca suspende por inatividade, a tela não apaga nem
# bloqueia sozinha e fechar a tampa não faz nada (a parte do sistema, o
# systemd-logind, fica na etapa "power" do setup-apps.sh).
#
# Variáveis: ICON_THEME (padrão: o instalado pelo install.sh, senão Papirus-Dark)
# ==========================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

ACTION=apply
B1N_ARGS=("$@")
LAYOUT=mac
DO_WALLPAPER=1
DO_POWER=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --restore)      ACTION=restore ;;
        --layout)       LAYOUT="${2:?informe mac ou keep}"; shift ;;
        --no-layout)    LAYOUT=keep ;;
        --no-wallpaper) DO_WALLPAPER=0 ;;
        --keep-power)   DO_POWER=0 ;;
        -h|--help)      sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done
[[ $LAYOUT == mac || $LAYOUT == keep ]] || die "--layout aceita mac ou keep."
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
b1n_log_start "xfce-$ACTION" "${B1N_ARGS[@]}"

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
XML="$CFG/xfce4/xfconf/xfce-perchannel-xml"
PANEL_DIR="$CFG/xfce4/panel"
WALL_SRC="$ROOT/xfce/wallpaper"
WALL_DIR="$DATA/backgrounds/b1n-dark"
STATE_LAYOUT="$B1N_STATE_DIR/xfce-layout"

# canais do xfconf que este script altera (o XML de cada um é salvo uma vez)
CHANNELS=(xsettings xfwm4 xfce4-panel xfce4-desktop xfce4-terminal thunar xfce4-notifyd
          xfce4-power-manager xfce4-screensaver pointers)

# ------------------------------------------------------------ xfconf ---
xq() { xfconf-query "$@" 2>/dev/null; }
# xfset canal caminho tipo valor   (cria a propriedade se não existir)
xfset() {
    local ch="$1" p="$2" t="$3" v="$4"
    xfconf-query -c "$ch" -p "$p" -n -t "$t" -s "$v" 2>/dev/null \
        || xfconf-query -c "$ch" -p "$p" -s "$v"
}
# xarr canal caminho tipo valor...   (lista; recria do zero)
xarr() {
    local ch="$1" p="$2" t="$3"; shift 3
    local a=() v
    for v in "$@"; do a+=(-t "$t" -s "$v"); done
    xq -c "$ch" -p "$p" -r || true
    xfconf-query -c "$ch" -p "$p" -n -a "${a[@]}"
}

running() { pgrep -u "$EUID" -x "$1" >/dev/null 2>&1; }
plugin_exists() { compgen -G "/usr/lib/*/xfce4/panel/plugins/lib$1.so" >/dev/null \
                  || [[ -f "/usr/share/xfce4/panel/plugins/$1.desktop" ]]; }

backup_xfce() {
    local ch
    for ch in "${CHANNELS[@]}"; do backup_once "$XML/$ch.xml" "xfce-$ch.xml"; done
    if [[ ! -e "$B1N_STATE_DIR/backup/xfce-panel-dir.tar" && ! -e "$B1N_STATE_DIR/backup/xfce-panel-dir.tar.absent" ]]; then
        if [[ -d "$PANEL_DIR" ]]; then tar -C "$CFG/xfce4" -cf "$B1N_STATE_DIR/backup/xfce-panel-dir.tar" panel
        else : > "$B1N_STATE_DIR/backup/xfce-panel-dir.tar.absent"; fi
    fi
}

icon_theme() {
    local t="${ICON_THEME:-}"
    if [[ -z "$t" ]]; then
        for t in b1n-Kora b1n-Nordzy b1n-Papirus-Dark Papirus-Dark elementary-xfce-dark Adwaita; do
            [[ -f "$DATA/icons/$t/index.theme" || -f "/usr/share/icons/$t/index.theme" ]] && break
        done
    fi
    printf '%s' "$t"
}

# --------------------------------------------------------- arquivos ---
install_assets() {
    step "Arquivos do tema Xfce"
    install -Dm0644 "$ROOT/xfce/terminal/b1n-dark.theme" "$DATA/xfce4/terminal/colorschemes/b1n-dark.theme"
    mkdir -p "$WALL_DIR"
    cp -f "$WALL_SRC"/*.jpg "$WALL_DIR/"
    install -Dm0755 "$ROOT/xfce/bar/b1n-bar-stats" "$BAR_STATS"
    install -Dm0755 "$ROOT/xfce/bar/b1n-fit-bar" "$BAR_FIT"
    ok "esquema do terminal, papel de parede e scripts da barra superior"
}

# ------------------------------------------------------ aparência ---
apply_settings() {
    local icons; icons="$(icon_theme)"
    step "Aparência (GTK, ícones, fontes)"
    xfset xsettings /Net/ThemeName string "$B1N_THEME_NAME"
    xfset xsettings /Net/IconThemeName string "$icons"
    xfset xsettings /Gtk/FontName string "IBM Plex Sans 10"
    xfset xsettings /Gtk/MonospaceFontName string "JetBrains Mono 10"
    xfset xsettings /Gtk/DecorationLayout string "icon:minimize,maximize,close"
    xfset xsettings /Gtk/ButtonImages bool false
    xfset xsettings /Gtk/MenuImages bool true
    xfset xsettings /Xft/Antialias int 1
    xfset xsettings /Xft/Hinting int 1
    xfset xsettings /Xft/HintStyle string hintslight
    xfset xsettings /Xft/RGBA string rgb
    ok "GTK b1n-dark · ícones $icons · IBM Plex Sans 10 · JetBrains Mono 10"

    step "Janelas (xfwm4)"
    xfset xfwm4 /general/theme string "$B1N_THEME_NAME"
    xfset xfwm4 /general/title_font string "IBM Plex Sans Medium 10"
    xfset xfwm4 /general/title_alignment string left
    xfset xfwm4 /general/button_layout string "|HMC"
    xfset xfwm4 /general/use_compositing bool true
    xfset xfwm4 /general/show_frame_shadow bool true
    xfset xfwm4 /general/show_popup_shadow bool true
    xfset xfwm4 /general/show_dock_shadow bool false
    xfset xfwm4 /general/frame_opacity int 100
    xfset xfwm4 /general/inactive_opacity int 100
    xfset xfwm4 /general/cycle_preview bool true
    xfset xfwm4 /general/placement_ratio int 100   # janelas novas no centro
    ok "barra de 24 px, contorno de 1 px, — □ × à direita, sombras do compositor"

    step "Notificações, terminal e Thunar"
    xfset xfce4-notifyd /theme string "$B1N_THEME_NAME"
    xfset xfce4-notifyd /initial-opacity double 1.0
    local pal
    pal="$(sed -n 's/^ColorPalette=//p' "$ROOT/xfce/terminal/b1n-dark.theme")"
    xfset xfce4-terminal /font-use-system bool false
    xfset xfce4-terminal /font-name string "JetBrains Mono 11"
    xfset xfce4-terminal /color-foreground string "#d5dbe0"
    xfset xfce4-terminal /color-background string "#121619"
    xfset xfce4-terminal /color-cursor string "#e0a23a"
    xfset xfce4-terminal /color-cursor-use-default bool false
    xfset xfce4-terminal /color-selection string "#d5dbe0"
    xfset xfce4-terminal /color-selection-background string "#2f3a42"
    xfset xfce4-terminal /color-selection-use-default bool false
    xfset xfce4-terminal /color-bold-use-default bool true
    xfset xfce4-terminal /color-palette string "$pal"
    xfset xfce4-terminal /misc-cursor-shape string TERMINAL_CURSOR_SHAPE_IBEAM
    xfset xfce4-terminal /misc-menubar-default bool false
    xfset xfce4-terminal /scrolling-bar string TERMINAL_SCROLLBAR_NONE
    xfset thunar /last-view string ThunarDetailsView
    xfset thunar /misc-expandable-folders bool true
    xfset thunar /misc-small-toolbar-icons bool true
    ok "notificações b1n · terminal JetBrains Mono 11 com a paleta b1n · Thunar em detalhes"

    if [[ $DO_WALLPAPER -eq 1 ]]; then apply_wallpaper; fi
    if [[ $DO_POWER -eq 1 ]]; then apply_power; fi
    apply_input
}

# Toque: touchpad clica com um toque leve (tap-to-click), arrasta com toque
# duplo e ignora a palma enquanto você digita. Vale na hora (xinput) e nas
# próximas sessões (canal "pointers" do xfconf, que o xfsettingsd reaplica ao
# entrar). A parte do sistema (Xorg, vale até na tela de login) fica na etapa
# "input" do setup-apps.sh.
xfce_device_name() { # nome do dispositivo como o xfsettingsd grava no xfconf
    local n="${1// /_}"; printf '%s' "${n//[^A-Za-z0-9_-]/}"
}
apply_input() {
    step "Toque (touchpad e tela sensível)"
    local id name dev props n=0
    if ! have xinput || [[ -z "${DISPLAY:-}" ]]; then
        warn "xinput ausente (pacote xinput): o toque passa a valer pelo Xorg após entrar de novo"
        return 0
    fi
    while IFS= read -r id; do
        props="$(xinput list-props "$id" 2>/dev/null)" || continue
        name="$(xinput list --name-only "$id" 2>/dev/null)" || continue
        dev="$(xfce_device_name "$name")"
        if grep -q "libinput Tapping Enabled (" <<<"$props"; then
            xinput set-prop "$id" "libinput Tapping Enabled" 1 2>/dev/null || true
            xfset pointers "/$dev/Properties/libinput_Tapping_Enabled" int 1
            if grep -q "libinput Tapping Drag Enabled (" <<<"$props"; then
                xinput set-prop "$id" "libinput Tapping Drag Enabled" 1 2>/dev/null || true
                xfset pointers "/$dev/Properties/libinput_Tapping_Drag_Enabled" int 1
            fi
            if grep -q "libinput Disable While Typing Enabled (" <<<"$props"; then
                xinput set-prop "$id" "libinput Disable While Typing Enabled" 1 2>/dev/null || true
            fi
            ok "toque para clicar: $name"; n=$((n + 1))
        elif grep -q "Synaptics Tap Action (" <<<"$props"; then
            # driver synaptics: toque com 1 dedo = clique, 2 = direito, 3 = meio
            xinput set-prop "$id" "Synaptics Tap Action" 0 0 0 0 1 3 2 2>/dev/null || true
            xfset pointers "/$dev/Properties/Synaptics_Tap_Action" string "0;0;0;0;1;3;2"
            ok "toque para clicar (synaptics): $name"; n=$((n + 1))
        fi
    done < <(xinput list --id-only 2>/dev/null)
    if xinput list --name-only 2>/dev/null | grep -qi 'touchscreen\|touch screen\|wacom.*finger\|elan.*touch\|goodix'; then
        ok "tela sensível ao toque detectada: toque = clique (Firefox com MOZ_USE_XINPUT2 após entrar de novo)"
    fi
    [[ $n -gt 0 ]] || log "nenhum touchpad com opção de toque encontrado nesta sessão"
}

# A sessão em andamento guarda fontes, CSS e tema da hora em que cada
# programa abriu: recarrega painel, janelas, área de trabalho, notificações e
# Thunar para o visual valer já, sem reiniciar.
refresh_session() {
    [[ -n "${DISPLAY:-}" ]] || return 0
    step "Recarregando a sessão (sem reiniciar)"
    have fc-cache && fc-cache >/dev/null 2>&1 || true
    if running xfsettingsd; then setsid xfsettingsd --replace >/dev/null 2>&1 < /dev/null & fi
    sleep 1
    if running xfwm4; then setsid xfwm4 --replace >/dev/null 2>&1 < /dev/null & fi
    if running xfdesktop; then
        xfdesktop --quit >/dev/null 2>&1 || true
        local _; for _ in $(seq 1 20); do running xfdesktop || break; sleep 0.2; done
        setsid xfdesktop >/dev/null 2>&1 < /dev/null &
    fi
    if running xfce4-panel; then xfce4-panel -r >/dev/null 2>&1 || true; fi
    pkill -u "$EUID" -x xfce4-notifyd 2>/dev/null || true   # volta sozinho (D-Bus) já com o tema
    if running Thunar || running thunar; then thunar -q >/dev/null 2>&1 || true; fi
    sleep 2
    running xfce4-panel || { setsid xfce4-panel >/dev/null 2>&1 < /dev/null & }
    ok "painel, janelas, área de trabalho e notificações recarregados"
    log "apps que já estavam abertos (navegador, editor) pegam o tema ao serem reabertos; apps Qt, após sair e entrar"
}

# Energia: o notebook fica sempre ligado e com a tela acesa, inclusive com a
# tampa fechada (monitor externo). Suspender continua possível pelo botão de
# sair. Valores do xfce4-power-manager: lid-action 0 = nada (com
# logind-handle-lid-switch, quem decide é o logind, configurado para ignorar);
# inactivity 14 = nunca; dpms/blank 0 = nunca.
apply_power() {
    step "Energia (suspensão, tampa e tela)"
    local pm=/xfce4-power-manager k
    for k in on-ac on-battery; do
        xfset xfce4-power-manager "$pm/lid-action-$k" uint 0
        xfset xfce4-power-manager "$pm/inactivity-$k" uint 14
        xfset xfce4-power-manager "$pm/blank-$k" int 0
        xfset xfce4-power-manager "$pm/dpms-$k-sleep" uint 0
        xfset xfce4-power-manager "$pm/dpms-$k-off" uint 0
    done
    xfset xfce4-power-manager "$pm/logind-handle-lid-switch" bool true
    xfset xfce4-power-manager "$pm/dpms-enabled" bool false
    xfset xfce4-power-manager "$pm/presentation-mode" bool false
    # protetor de tela do Xfce: não escurece nem bloqueia por inatividade
    xfset xfce4-screensaver /saver/enabled bool false
    xfset xfce4-screensaver /saver/idle-activation/enabled bool false
    xfset xfce4-screensaver /lock/enabled bool false
    # protetor de tela do próprio X (usado quando não há gerenciador de energia)
    if have xset && [[ -n "${DISPLAY:-}" ]]; then xset s off -dpms 2>/dev/null || true; fi
    if [[ -f /etc/systemd/logind.conf.d/90-b1n-lid.conf ]]; then
        ok "sem suspensão por inatividade · tela sempre acesa · tampa fechada não faz nada"
    else
        ok "sem suspensão por inatividade · tela sempre acesa · tampa: ação do Xfce desligada"
        warn "falta a parte do sistema para a tampa: sudo scripts/setup-apps.sh --only power --no-upgrade"
    fi
}

wallpaper_file() {
    local w=0 m
    if have xrandr && [[ -n "${DISPLAY:-}" ]]; then
        m="$(xrandr --current 2>/dev/null | sed -n 's/.* connected.* \([0-9]\+\)x[0-9]\++.*/\1/p' | sort -n | tail -1)"
        w="${m:-0}"
    fi
    if [[ $w -gt 1920 && -f "$WALL_DIR/b1n-dark-3840x2160.jpg" ]]; then
        printf '%s' "$WALL_DIR/b1n-dark-3840x2160.jpg"
    else
        printf '%s' "$WALL_DIR/b1n-dark-1920x1080.jpg"
    fi
}

apply_wallpaper() {
    step "Papel de parede"
    local img mons=() m ws n p
    img="$(wallpaper_file)"
    # monitores: os que o xfdesktop já conhece + os conectados agora (xrandr)
    while IFS= read -r p; do
        [[ "$p" =~ ^/backdrop/screen0/(monitor[^/]+)/ ]] && mons+=("${BASH_REMATCH[1]}")
    done < <(xq -c xfce4-desktop -l || true)
    if have xrandr && [[ -n "${DISPLAY:-}" ]]; then
        while read -r m; do mons+=("monitor$m"); done \
            < <(xrandr --current 2>/dev/null | awk '$2=="connected"{print $1}')
    fi
    mons+=(monitor0)
    n="$(xq -c xfwm4 -p /general/workspace_count || echo 4)"
    [[ "$n" =~ ^[0-9]+$ ]] || n=4
    mapfile -t mons < <(printf '%s\n' "${mons[@]}" | sort -u)
    for m in "${mons[@]}"; do
        for ((ws = 0; ws < n; ws++)); do
            p="/backdrop/screen0/$m/workspace$ws"
            xfset xfce4-desktop "$p/last-image" string "$img"
            xfset xfce4-desktop "$p/image-style" int 5          # ampliar (preenche a tela)
            xfset xfce4-desktop "$p/color-style" int 0
        done
    done
    xfset xfce4-desktop /desktop-icons/style int 0               # área de trabalho limpa
    if running xfdesktop; then xfdesktop --reload >/dev/null 2>&1 || true; fi
    ok "mapa tático em ${#mons[@]} monitor(es) × $n área(s) de trabalho · sem ícones na área de trabalho"
}

# -------------------------------------------------------- layout ---
# Apps da dock: o primeiro que existir de cada linha (IDs .desktop)
DOCK_APPS=(
    "thunar|org.xfce.thunar"
    "google-chrome|firefox-esr|firefox|org.mozilla.firefox"
    "xfce4-terminal|org.xfce.terminal"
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
    "xfce-settings-manager|org.xfce.settings.manager"
)

desktop_path() {
    local id="$1" d
    for d in "$DATA/applications" /usr/share/applications /usr/local/share/applications \
             "$DATA/flatpak/exports/share/applications" /var/lib/flatpak/exports/share/applications; do
        [[ -f "$d/$id.desktop" ]] && { printf '%s' "$d/$id.desktop"; return 0; }
    done
    return 1
}

dock_paths() {
    local entry alt p
    for entry in "${DOCK_APPS[@]}"; do
        IFS='|' read -ra alts <<<"$entry"
        for alt in "${alts[@]}"; do
            if p="$(desktop_path "$alt")"; then printf '%s\n' "$p"; break; fi
        done
    done
}

# rgba do painel: #181d22 (bg1)
P_RGBA=(0.094118 0.113725 0.133333)

panel_common() { # id tamanho posição comprimento opacidade
    local id="$1" pp="/panels/panel-$1"
    xfset xfce4-panel "$pp/size" uint "$2"
    xfset xfce4-panel "$pp/position" string "$3"
    xfset xfce4-panel "$pp/length" uint "$4"
    xfset xfce4-panel "$pp/position-locked" bool true
    xfset xfce4-panel "$pp/mode" uint 0
    xfset xfce4-panel "$pp/background-style" uint 1
    xarr xfce4-panel "$pp/background-rgba" double "${P_RGBA[@]}" "$5"
    xfset xfce4-panel "$pp/enter-opacity" uint 100
    xfset xfce4-panel "$pp/leave-opacity" uint 100
    : "$id"
}

plugin() { # id tipo
    xfset xfce4-panel "/plugins/plugin-$1" string "$2"
}

# Barra suspensa: o Xfce só desgruda um painel da borda em modo livre (p=0),
# com posição em pixels e sem reservar espaço; então a posição é calculada
# pelo monitor principal e o xfwm4 reserva a faixa de cima (margin_top) para
# janelas maximizadas não ficarem por baixo. Ao entrar na sessão, um
# autoiniciar refaz a conta (monitor externo, outra resolução).
BAR_H=32      # altura da barra
BAR_GAP=8     # distância do topo e das laterais
BAR_STATS="$DATA/b1n-dark/bin/b1n-bar-stats"
BAR_FIT="$DATA/b1n-dark/bin/b1n-fit-bar"
AUTOSTART_BAR="$CFG/autostart/b1n-dark-bar.desktop"
fit_bar() { BAR_H="$BAR_H" BAR_GAP="$BAR_GAP" sh "$BAR_FIT"; }

apply_layout() {
    step "Layout macOS (barra superior + dock)"
    have xfconf-query || { warn "xfconf-query ausente"; return 1; }
    local was_running=0 id=0 top=() dock=() p apps
    if running xfce4-panel; then
        was_running=1
        xfce4-panel --quit >/dev/null 2>&1 || true
        local _; for _ in $(seq 1 25); do running xfce4-panel || break; sleep 0.2; done
        running xfce4-panel && pkill -u "$EUID" -x xfce4-panel || true
    fi
    # do zero: canal do painel vazio e rc antigos dos plugins fora
    xq -c xfce4-panel -p / -R -r || true
    mkdir -p "$PANEL_DIR"
    rm -rf "${PANEL_DIR:?}"/launcher-* "${PANEL_DIR:?}"/docklike-* "${PANEL_DIR:?}"/whiskermenu-* "${PANEL_DIR:?}"/genmon-*

    xfset xfce4-panel /configver int 2
    xfset xfce4-panel /panels/dark-mode bool true

    # ---- barra superior suspensa (flutua a BAR_GAP px das bordas):
    #      ⏻ menu 1 2 3 4 · · · relógio · · · CPU RAM TEMP BAT │ bandeja som energia notificações
    local ld
    id=$((id + 1)); top+=("$id"); plugin "$id" launcher            # desligar/sair
    ld="$PANEL_DIR/launcher-$id"; mkdir -p "$ld"
    cat > "$ld/b1n-power.desktop" <<'DESK'
[Desktop Entry]
Type=Application
Name=Desligar ou sair
Comment=Desligar, reiniciar, suspender ou encerrar a sessão
Exec=xfce4-session-logout
Icon=system-shutdown-symbolic
DESK
    xarr xfce4-panel "/plugins/plugin-$id/items" string b1n-power.desktop
    xfset xfce4-panel "/plugins/plugin-$id/show-label" bool false
    id=$((id + 1)); top+=("$id")
    if plugin_exists whiskermenu; then
        plugin "$id" whiskermenu
        xfset xfce4-panel "/plugins/plugin-$id/button-icon" string view-app-grid-symbolic
        xfset xfce4-panel "/plugins/plugin-$id/show-button-title" bool false
        xfset xfce4-panel "/plugins/plugin-$id/show-button-icon" bool true
        xfset xfce4-panel "/plugins/plugin-$id/menu-width" int 520
        xfset xfce4-panel "/plugins/plugin-$id/menu-height" int 560
        xfset xfce4-panel "/plugins/plugin-$id/category-icon-size" int 1
        xfset xfce4-panel "/plugins/plugin-$id/item-icon-size" int 2
    else
        plugin "$id" applicationsmenu
        xfset xfce4-panel "/plugins/plugin-$id/button-icon" string view-app-grid-symbolic
        xfset xfce4-panel "/plugins/plugin-$id/show-button-title" bool false
    fi
    id=$((id + 1)); top+=("$id"); plugin "$id" pager               # áreas de trabalho 1 2 3 4
    xfset xfce4-panel "/plugins/plugin-$id/rows" uint 1
    xfset xfce4-panel "/plugins/plugin-$id/miniature-view" bool false
    xfset xfce4-panel "/plugins/plugin-$id/workspace-scrolling" bool true
    xarr xfwm4 /general/workspace_names string 1 2 3 4
    xfset xfwm4 /general/workspace_count int 4
    id=$((id + 1)); top+=("$id"); plugin "$id" separator
    xfset xfce4-panel "/plugins/plugin-$id/expand" bool true
    xfset xfce4-panel "/plugins/plugin-$id/style" uint 0
    id=$((id + 1)); top+=("$id"); plugin "$id" clock
    xfset xfce4-panel "/plugins/plugin-$id/mode" uint 2
    xfset xfce4-panel "/plugins/plugin-$id/digital-layout" uint 3
    xfset xfce4-panel "/plugins/plugin-$id/digital-time-format" string "%a %-d %b   %H:%M"
    xfset xfce4-panel "/plugins/plugin-$id/digital-time-font" string "IBM Plex Sans SemiBold 10"
    xfset xfce4-panel "/plugins/plugin-$id/tooltip-format" string "%A, %d de %B de %Y"
    id=$((id + 1)); top+=("$id"); plugin "$id" separator
    xfset xfce4-panel "/plugins/plugin-$id/expand" bool true
    xfset xfce4-panel "/plugins/plugin-$id/style" uint 0
    if plugin_exists genmon && [[ -x "$BAR_STATS" ]]; then          # CPU RAM TEMP BAT em texto
        id=$((id + 1)); top+=("$id"); plugin "$id" genmon
        cat > "$PANEL_DIR/genmon-$id.rc" <<RC
Command=$BAR_STATS
UseLabel=0
Text=
UpdatePeriod=2000
Font=JetBrains Mono Medium 9
RC
        xfset xfce4-panel "/plugins/plugin-$id/command" string "$BAR_STATS"
        xfset xfce4-panel "/plugins/plugin-$id/use-label" bool false
        xfset xfce4-panel "/plugins/plugin-$id/update-period" int 2000
        xfset xfce4-panel "/plugins/plugin-$id/font" string "JetBrains Mono Medium 9"
        id=$((id + 1)); top+=("$id"); plugin "$id" separator
        xfset xfce4-panel "/plugins/plugin-$id/style" uint 1
    else
        warn "indicadores de CPU/RAM ausentes (pacote xfce4-genmon-plugin)"
    fi
    id=$((id + 1)); top+=("$id"); plugin "$id" systray
    xfset xfce4-panel "/plugins/plugin-$id/square-icons" bool true
    xfset xfce4-panel "/plugins/plugin-$id/icon-size" uint 16
    for p in pulseaudio power-manager-plugin notification-plugin; do
        plugin_exists "$p" || continue
        id=$((id + 1)); top+=("$id"); plugin "$id" "$p"
    done
    if plugin_exists pulseaudio; then
        for p in "${top[@]}"; do
            [[ "$(xq -c xfce4-panel -p "/plugins/plugin-$p")" == pulseaudio ]] || continue
            xfset xfce4-panel "/plugins/plugin-$p/enable-keyboard-shortcuts" bool true
            xfset xfce4-panel "/plugins/plugin-$p/show-notifications" bool true
        done
    fi
    xfset xfce4-panel /panels/panel-1/icon-size uint 16
    panel_common 1 "$BAR_H" "p=0;x=0;y=0" 100 0.86
    xfset xfce4-panel /panels/panel-1/length-adjust bool false
    xarr xfce4-panel /panels/panel-1/plugin-ids int "${top[@]}"
    fit_bar
    mkdir -p "$(dirname "$AUTOSTART_BAR")"
    cat > "$AUTOSTART_BAR" <<DESK
[Desktop Entry]
Type=Application
Name=b1n dark: barra superior
Comment=Reposiciona a barra suspensa no monitor principal
Exec=sh "$BAR_FIT" --wait
OnlyShowIn=XFCE;
NoDisplay=true
X-GNOME-Autostart-enabled=true
DESK

    # ---- dock: ícones dos apps fixados + janelas abertas
    mapfile -t apps < <(dock_paths)
    if plugin_exists docklike; then
        id=$((id + 1)); dock+=("$id"); plugin "$id" docklike
        local pinned; pinned="$(printf '%s;' "${apps[@]}")"
        cat > "$PANEL_DIR/docklike-$id.rc" <<RC
[user]
pinned=$pinned
onlyDisplayVisible=false
onlyDisplayScreen=false
showPreviews=true
showWindowCount=false
noWindowsListIfSingle=true
indicatorOrientation=0
indicatorStyle=0
inactiveIndicatorStyle=0
indicatorColorFromTheme=false
indicatorColor=rgb(224,162,58)
inactiveColor=rgb(139,151,162)
forceIconSize=true
iconSize=38
RC
        ok "dock (docklike): ${#apps[@]} app(s) fixado(s)"
    else
        local a ld
        for a in "${apps[@]}"; do
            id=$((id + 1)); dock+=("$id"); plugin "$id" launcher
            ld="$PANEL_DIR/launcher-$id"; mkdir -p "$ld"
            cp -f "$a" "$ld/$(basename "$a")"
            xarr xfce4-panel "/plugins/plugin-$id/items" string "$(basename "$a")"
        done
        id=$((id + 1)); dock+=("$id"); plugin "$id" separator
        xfset xfce4-panel "/plugins/plugin-$id/style" uint 1
        id=$((id + 1)); dock+=("$id"); plugin "$id" tasklist
        xfset xfce4-panel "/plugins/plugin-$id/show-labels" bool false
        xfset xfce4-panel "/plugins/plugin-$id/flat-buttons" bool true
        xfset xfce4-panel "/plugins/plugin-$id/grouping" uint 1
        xfset xfce4-panel "/plugins/plugin-$id/include-all-workspaces" bool true
        xfset xfce4-panel "/plugins/plugin-$id/show-handle" bool false
        warn "docklike ausente (pacote xfce4-docklike-plugin): dock com lançadores + lista de tarefas"
    fi
    xfset xfce4-panel /panels/panel-2/icon-size uint 38
    xfset xfce4-panel /panels/panel-2/autohide-behavior uint 1   # esconde quando uma janela encosta
    panel_common 2 48 "p=10;x=0;y=0" 1 0.55
    xfset xfce4-panel /panels/panel-2/length-adjust bool true
    xarr xfce4-panel /panels/panel-2/plugin-ids int "${dock[@]}"
    xarr xfce4-panel /panels int 1 2

    mkdir -p "$STATE_LAYOUT"; touch "$STATE_LAYOUT/applied"
    if [[ $was_running -eq 1 || -n "${DISPLAY:-}" ]]; then
        setsid xfce4-panel >/dev/null 2>&1 < /dev/null &
        sleep 2
        running xfce4-panel || warn "o painel não voltou sozinho: rode 'xfce4-panel &' ou saia e entre de novo"
    fi
    ok "barra superior suspensa ($BAR_H px, a $BAR_GAP px das bordas) · dock translúcido de 48 px que se esconde perto das janelas"
}

# ----------------------------------------------------- restaurar ---
restore() {
    step "Restaurando o Xfce"
    local ch any=0 panel_on=0
    if running xfce4-panel; then panel_on=1; xfce4-panel --quit >/dev/null 2>&1 || true; sleep 1; fi
    # o xfconfd guarda tudo em memória: encerra para os arquivos voltarem valendo
    pkill -u "$EUID" -x xfconfd 2>/dev/null || true
    local _; for _ in $(seq 1 25); do running xfconfd || break; sleep 0.2; done
    for ch in "${CHANNELS[@]}"; do
        if restore_backup "$XML/$ch.xml" "xfce-$ch.xml"; then ok "$ch"; any=1; fi
    done
    local bk="$B1N_STATE_DIR/backup/xfce-panel-dir.tar"
    if [[ -e "$bk" ]]; then
        rm -rf "${PANEL_DIR:?}"; tar -C "$CFG/xfce4" -xf "$bk"; rm -f "$bk"; any=1
    elif [[ -e "$bk.absent" ]]; then
        rm -rf "${PANEL_DIR:?}"; rm -f "$bk.absent"
    fi
    rm -rf "$DATA/xfce4/terminal/colorschemes/b1n-dark.theme" "$WALL_DIR" "$STATE_LAYOUT" \
        "$BAR_STATS" "$BAR_FIT" "$AUTOSTART_BAR"
    rmdir "$DATA/b1n-dark/bin" "$DATA/b1n-dark" "$(dirname "$AUTOSTART_BAR")" 2>/dev/null || true
    rmdir "$DATA/xfce4/terminal/colorschemes" "$DATA/xfce4/terminal" "$DATA/backgrounds" 2>/dev/null || true
    if [[ -n "${DISPLAY:-}" ]]; then
        running xfsettingsd && { setsid xfsettingsd --replace >/dev/null 2>&1 < /dev/null & }
        running xfwm4 && { setsid xfwm4 --replace >/dev/null 2>&1 < /dev/null & }
        running xfdesktop && { xfdesktop --reload >/dev/null 2>&1 || true; }
        [[ $panel_on -eq 1 ]] && { setsid xfce4-panel >/dev/null 2>&1 < /dev/null & }
        sleep 2
    fi
    if [[ $any -eq 1 ]]; then ok "configurações do Xfce como antes"
    else log "nada salvo para restaurar"; fi
}

case "$ACTION" in
    apply)
        have xfconf-query || die "xfconf-query não encontrado: rode dentro do Xfce (pacote xfconf)."
        xq -c xsettings -l >/dev/null || xfconf-query -l >/dev/null 2>&1 \
            || die "o xfconf não respondeu (sem sessão D-Bus?): rode dentro da sessão Xfce."
        mkdir -p "$B1N_STATE_DIR"
        backup_xfce
        install_assets
        apply_settings
        if [[ $LAYOUT == mac ]]; then apply_layout; fi
        refresh_session
        ;;
    restore) restore ;;
esac
