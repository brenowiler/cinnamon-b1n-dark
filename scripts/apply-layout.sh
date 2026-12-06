#!/usr/bin/env bash
# ==========================================================================
# b1n dark — layout estilo macOS: barra superior + dock (Plank).
#
#   apply-layout.sh --mac       barra no topo (menu · relógio · bandeja) + dock
#   apply-layout.sh --restore   volta painéis, applets e Plank ao estado anterior
#
# Barra: o painel 1 do Cinnamon vai para o topo, com 28 px; menu à esquerda,
# relógio no centro e bandeja/rede/som/energia à direita. A lista de janelas
# sai do painel (o dock faz esse papel). Os IDs dos applets existentes são
# reaproveitados, então as configurações deles (formato do relógio etc.) ficam.
#
# Dock: Plank (Plank Reloaded, ou o original) centralizado embaixo, com tema b1n-dark, zoom leve, ocultação
# inteligente e os apps instalados como lançadores. Requer o Plank
# (etapa "dock" do setup-apps.sh, que instala o Plank Reloaded).
#
# Tudo o que é alterado é salvo antes em ~/.local/state/b1n-dark/layout/.
# Rode como seu usuário, dentro da sessão Cinnamon.
# ==========================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

ACTION=""
for arg in "$@"; do
    case "$arg" in
        --mac)     ACTION=mac ;;
        --restore) ACTION=restore ;;
        -h|--help) sed -n '3,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $arg" ;;
    esac
done
[[ -n "$ACTION" ]] || die "Use --mac ou --restore (veja --help)."
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
have gsettings || die "gsettings não encontrado."

STATE="$B1N_STATE_DIR/layout"
BACKUP="$STATE/layout.backup"          # chave<TAB>valor das chaves do Cinnamon
PLANK_DCONF="/net/launchpad/plank/docks/dock1/"
PLANK_SCHEMA="net.launchpad.plank.dock.settings:$PLANK_DCONF"
PLANK_CFG="${XDG_CONFIG_HOME:-$HOME/.config}/plank/dock1/launchers"
PLANK_THEME_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/plank/themes/b1n-dark"
AUTOSTART="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/b1n-plank.desktop"
CINNAMON_KEYS=(panels-enabled panels-height enabled-applets panels-autohide)

cinnamon_ok() { gsettings list-keys org.cinnamon 2>/dev/null | grep -qx enabled-applets; }

# Nova lista de applets: reaproveita o ID de cada applet que já existe.
build_applets() {
    python3 -I - "$1" <<'PY'
import ast, sys
cur = sys.argv[1].strip()
if cur.startswith("@as"):
    cur = cur[3:].strip()
entries = ast.literal_eval(cur) if cur else []
ids, used = {}, set()
for e in entries:
    parts = e.split(":")
    if len(parts) >= 5 and parts[4].isdigit():
        used.add(int(parts[4]))
        if parts[0] == "panel1":
            ids.setdefault(parts[3], int(parts[4]))
nxt = max(used | {99}) + 1
layout = [
    ("left",   ["menu@cinnamon.org"]),
    ("center", ["calendar@cinnamon.org"]),
    ("right",  ["systray@cinnamon.org", "xapp-status@cinnamon.org", "notifications@cinnamon.org",
                "removable-drives@cinnamon.org", "keyboard@cinnamon.org", "network@cinnamon.org",
                "sound@cinnamon.org", "power@cinnamon.org"]),
]
out = [e for e in entries if not e.startswith("panel1:")]   # outros painéis ficam como estão
for zone, uuids in layout:
    for pos, uuid in enumerate(uuids):
        if uuid in ids:
            iid = ids[uuid]
        else:
            iid = nxt
            nxt += 1
        out.append("panel1:%s:%d:%s:%d" % (zone, pos, uuid, iid))
print("[" + ", ".join("'%s'" % e for e in out) + "]")
PY
}

# Painel 1 no topo do mesmo monitor; demais painéis inalterados.
build_panels() {
    python3 -I - "$1" <<'PY'
import ast, sys
cur = sys.argv[1].strip()
if cur.startswith("@as"):
    cur = cur[3:].strip()
entries = ast.literal_eval(cur) if cur else []
out, found = [], False
for e in entries:
    p = e.split(":")
    if p[0] == "1":
        out.append("1:%s:top" % (p[1] if len(p) > 1 else "0")); found = True
    else:
        out.append(e)
if not found:
    out.insert(0, "1:0:top")
print("[" + ", ".join("'%s'" % e for e in out) + "]")
PY
}

set_panel_value() { # $1 chave (panels-height|panels-autohide)  $2 valor para o painel 1
    python3 -I - "$(gsettings get org.cinnamon "$1")" "$2" <<'PY'
import ast, sys
cur, val = sys.argv[1].strip(), sys.argv[2]
if cur.startswith("@as"):
    cur = cur[3:].strip()
entries = [e for e in (ast.literal_eval(cur) if cur else []) if not e.startswith("1:")]
entries.insert(0, "1:" + val)
print("[" + ", ".join("'%s'" % e for e in entries) + "]")
PY
}

# Lançadores: o primeiro .desktop encontrado de cada app, na ordem do dock.
DOCK_APPS=(
    "nemo"
    "google-chrome firefox"
    "org.gnome.Terminal gnome-terminal org.gnome.Console xfce4-terminal"
    "code com.visualstudio.code"
    "org.telegram.desktop telegram-desktop"
    "com.discordapp.Discord discord"
    "com.github.IsmaelMartinez.teams_for_linux teams-for-linux"
    "com.ktechpit.whatsie whatsie"
    "chatgpt"
    "claude-desktop com.anthropic.claude"
    "com.spotify.Client spotify"
    "com.obsproject.Studio obs-studio"
    "dbeaver-ce io.dbeaver.DBeaverCommunity"
    "cinnamon-settings"
)
desktop_file() {
    local n d
    for n in "$@"; do
        for d in "${XDG_DATA_HOME:-$HOME/.local/share}/applications" \
                 "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share/applications" \
                 /var/lib/flatpak/exports/share/applications /usr/local/share/applications \
                 /usr/share/applications; do
            [[ -f "$d/$n.desktop" ]] && { echo "$d/$n.desktop"; return 0; }
        done
    done
    return 1
}

apply_mac() {
    cinnamon_ok || die "Esquema org.cinnamon não encontrado: rode dentro do Cinnamon."
    mkdir -p "$STATE"

    step "Barra superior (painel do Cinnamon no topo)"
    if [[ ! -f "$BACKUP" ]]; then
        local k
        for k in "${CINNAMON_KEYS[@]}"; do
            # chave no valor padrão: na restauração volta com reset, sem gravar valor
            if have dconf && [[ -z "$(dconf read "/org/cinnamon/$k" 2>/dev/null)" ]]; then
                printf '%s\t%s\n' "$k" "@padrao" >> "$BACKUP"
            else
                printf '%s\t%s\n' "$k" "$(gsettings get org.cinnamon "$k")" >> "$BACKUP"
            fi
        done
        log "estado anterior salvo em ${BACKUP/#$HOME/\~}"
    fi
    gsettings set org.cinnamon panels-enabled  "$(build_panels "$(gsettings get org.cinnamon panels-enabled)")"
    gsettings set org.cinnamon panels-height   "$(set_panel_value panels-height 28)"
    gsettings set org.cinnamon panels-autohide "$(set_panel_value panels-autohide false)"
    gsettings set org.cinnamon enabled-applets "$(build_applets "$(gsettings get org.cinnamon enabled-applets)")"
    ok "menu à esquerda · relógio no centro · bandeja à direita · 28 px"

    step "Dock (Plank)"
    if ! have plank; then
        warn "Plank não instalado: rode a etapa 'dock' (sudo ./scripts/setup-apps.sh --only dock)"
        return 0
    fi
    mkdir -p "$(dirname "$PLANK_THEME_DIR")"
    rm -rf "$PLANK_THEME_DIR"
    cp -r "$ROOT/configs/plank/b1n-dark" "$PLANK_THEME_DIR"

    # configuração anterior do Plank (dconf e lançadores), se havia
    if [[ ! -f "$STATE/plank.saved" ]]; then
        if have dconf; then dconf dump "$PLANK_DCONF" > "$STATE/plank.dconf" 2>/dev/null || true; fi
        if [[ -d "$PLANK_CFG" ]]; then
            mkdir -p "$STATE/plank-launchers"
            cp -a "$PLANK_CFG/." "$STATE/plank-launchers/"
        fi
        touch "$STATE/plank.saved"
    fi

    mkdir -p "$PLANK_CFG"
    find "$PLANK_CFG" -maxdepth 1 -name '*.dockitem' -delete
    local items=() spec f name
    for spec in "${DOCK_APPS[@]}"; do
        # shellcheck disable=SC2086
        f="$(desktop_file $spec)" || continue
        name="$(basename "$f" .desktop)"
        printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$PLANK_CFG/$name.dockitem"
        items+=("'$name.dockitem'")
    done
    local list; list="[$(IFS=,; echo "${items[*]}")]"
    plank_set() { gsettings set "$PLANK_SCHEMA" "$1" "$2" 2>/dev/null || true; }
    plank_set dock-items     "$list"
    plank_set theme          "'b1n-dark'"
    plank_set position       "'bottom'"
    plank_set alignment      "'center'"
    plank_set icon-size      36
    plank_set zoom-enabled   true
    plank_set zoom-percent   130
    plank_set hide-mode      "'intelligent'"
    plank_set show-dock-item false
    plank_set tooltips-enabled true
    plank_set lock-items     false
    ok "Plank: ${#items[@]} apps, tema b1n-dark, centralizado, oculta quando uma janela encosta"

    mkdir -p "$(dirname "$AUTOSTART")"
    cat > "$AUTOSTART" <<EOF
[Desktop Entry]
Type=Application
Name=Plank (b1n dark)
Comment=Dock do layout b1n
Exec=plank
X-GNOME-Autostart-enabled=true
NoDisplay=true
EOF
    ok "Plank inicia com a sessão"
    if [[ -n "${DISPLAY:-}" ]]; then
        # reinicia se já estava aberto, para recarregar o tema
        if pgrep -u "$EUID" -x plank >/dev/null 2>&1; then
            pkill -u "$EUID" -x plank 2>/dev/null || true
            sleep 1
        fi
        setsid plank >/dev/null 2>&1 < /dev/null &
        ok "Plank iniciado"
    fi
}

restore() {
    if [[ ! -d "$STATE" ]]; then
        log "layout b1n não aplicado; nada a restaurar"; return 0
    fi
    step "Restaurando painéis e dock"
    if [[ -f "$BACKUP" ]] && cinnamon_ok; then
        local k v
        while IFS=$'\t' read -r k v; do
            [[ -n "$k" ]] || continue
            if [[ "$v" == "@padrao" ]]; then
                gsettings reset org.cinnamon "$k"
            else
                gsettings set org.cinnamon "$k" "$v"
            fi
            ok "org.cinnamon $k"
        done < "$BACKUP"
    fi
    pkill -u "$EUID" -x plank 2>/dev/null || true
    rm -f "$AUTOSTART"
    rm -rf "$PLANK_THEME_DIR"
    rmdir "$(dirname "$PLANK_THEME_DIR")" "$(dirname "$(dirname "$PLANK_THEME_DIR")")" 2>/dev/null || true
    if [[ -f "$STATE/plank.saved" ]]; then
        if have dconf; then
            dconf reset -f "$PLANK_DCONF" 2>/dev/null || true
            if [[ -s "$STATE/plank.dconf" ]]; then dconf load "$PLANK_DCONF" < "$STATE/plank.dconf"; fi
        fi
        if [[ -d "$PLANK_CFG" ]]; then find "$PLANK_CFG" -maxdepth 1 -name '*.dockitem' -delete; fi
        if [[ -d "$STATE/plank-launchers" ]]; then
            mkdir -p "$PLANK_CFG"; cp -a "$STATE/plank-launchers/." "$PLANK_CFG/"
        else
            rmdir "$PLANK_CFG" "$(dirname "$PLANK_CFG")" "$(dirname "$(dirname "$PLANK_CFG")")" 2>/dev/null || true
        fi
    fi
    rm -rf "$STATE"
    ok "layout anterior restaurado"
}

case "$ACTION" in
    mac)     apply_mac ;;
    restore) restore ;;
esac
