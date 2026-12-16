#!/usr/bin/env bash
# ==========================================================================
# b1n dark — aplica o visual no Cinnamon 6.x (Debian 13 ou Linux Mint 22+,
# incluindo o LMDE; X11).
#
#   apply-cinnamon.sh                 tema, janelas, fontes, terminal e fundo
#   apply-cinnamon.sh --restore       volta tudo ao estado anterior
#   apply-cinnamon.sh --keep-power    não mexe na energia (suspensão, tela)
#   apply-cinnamon.sh --no-wallpaper  não troca o papel de parede
#   apply-cinnamon.sh --layout omarchy  barra fina no topo (Waybar) + dock
#                                     embaixo; mac: um painel embaixo com os
#                                     apps no centro; keep: não mexe no painel.
#                                     Padrão: omarchy no estilo Omarchy (Mint),
#                                     senão mac.
#
# Janelas iguais em qualquer app: no Cinnamon convivem dois tipos de moldura.
#   • SSD: o Muffin desenha a barra (Qt, Electron, Chrome, Firefox, Nemo e
#     outros apps sem headerbar). No Cinnamon 6 ele desenha a moldura com o
#     CSS do tema GTK (headerbar.default-decoration) e do ~/.config/gtk-3.0.
#   • CSD: o app desenha a barra (apps GTK 3/4 e libadwaita com headerbar).
# O tema GTK b1n-dark e o ~/.config/gtk-{3.0,4.0}/gtk.css (install.sh) dão aos
# dois o mesmo desenho: cantos retos, contorno de 1 px (#3d3f43 com foco,
# #2c2c30 sem), barra de 28 px com a linha de 1 px embaixo, título
# centralizado e os mesmos botões — □ × de 1 px.
# Os dois usam os botões à direita (:minimize,maximize,close) e o título na
# JetBrainsMono Nerd Font Bold 10. Chrome e Firefox passam a usar a moldura
# do Muffin (apply-app-profiles.sh) para não desenharem a própria, que é
# arredondada.
#
# Também: tema do painel e menus b1n-dark (cantos retos), fontes do Omarchy
# (JetBrainsMono Nerd Font no painel, títulos e terminal; Adwaita Sans 11 nos
# apps), modo escuro, ícones, 5 áreas de trabalho fixas com Super+N e
# Super+Shift+N, GNOME Terminal com a paleta b1n, Nemo em lista, toque no
# touchpad, papel de parede Europa e energia sempre ligada.
#
# Tudo vai pelo dconf. Antes da primeira mudança as árvores tocadas são salvas
# em ~/.local/state/b1n-dark/backup/ e o --restore as devolve.
#
# Variáveis: ICON_THEME (padrão: o escolhido no install.sh, senão Papirus-Dark)
#            B1N_WORKSPACES (padrão: 5; de 1 a 9)
# ==========================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

ACTION=apply
B1N_ARGS=("$@")
DO_WALLPAPER=1
DO_POWER=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --restore)      ACTION=restore ;;
        --no-wallpaper) DO_WALLPAPER=0 ;;
        --keep-power)   DO_POWER=0 ;;
        --layout)    LAYOUT="${2:?mac, omarchy ou keep}"; shift ;;   # keep: não mexe na disposição do painel
        --no-layout) LAYOUT=keep ;;
        -h|--help)      sed -n '3,39p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
b1n_log_start "cinnamon-$ACTION" "${B1N_ARGS[@]}"

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
WALL_SRC="$ROOT/gnome/wallpaper"
WALL_DIR="$DATA/backgrounds/b1n-dark"
BUTTONS=":minimize,maximize,close"

# árvores do dconf que este script altera (cada uma é salva uma vez)
DCONF_TREES=(
    "cinnamon:/org/cinnamon/"
    "cinnamon-terminal:/org/gnome/terminal/legacy/"
    "nemo:/org/nemo/"
    "xapps:/org/x/apps/"
)

dset() { dconf write "$1" "$2"; }
q() { local s="${1//\\/\\\\}"; printf "'%s'" "${s//\'/\\\'}"; }   # string GVariant

backup_cinnamon() {
    local t name path dst
    mkdir -p "$B1N_STATE_DIR/backup"
    for t in "${DCONF_TREES[@]}"; do
        name="${t%%:*}"; path="${t#*:}"
        dst="$B1N_STATE_DIR/backup/dconf-$name.ini"
        [[ -e "$dst" ]] || dconf dump "$path" > "$dst"
    done
}

icon_theme() {
    local t="${ICON_THEME:-}"
    # sem ICON_THEME: o tema escolhido na última instalação, se ainda existir
    if [[ -z "$t" ]]; then
        t="$(grep -s '^B1N_ICON_THEME=' "$B1N_STATE_DIR/install.env" | cut -d= -f2-)"
        [[ -n "$t" && ( -f "$DATA/icons/$t/index.theme" || -f "$HOME/.icons/$t/index.theme" \
           || -f "/usr/share/icons/$t/index.theme" ) ]] || t=""
    fi
    if [[ -z "$t" ]]; then
        for t in b1n-elementary-Grey b1n-Papirus-Dark b1n-Colloid-Grey b1n-Kora b1n-Nordzy Papirus-Dark Adwaita; do
            [[ -f "$DATA/icons/$t/index.theme" || -f "$HOME/.icons/$t/index.theme" \
               || -f "/usr/share/icons/$t/index.theme" ]] && break
        done
    fi
    printf '%s' "$t"
}

# ------------------------------------------------------------ arquivos ---
install_assets() {
    step "Arquivos do tema Cinnamon"
    local t="$HOME/.themes/$B1N_THEME_NAME"
    # o install.sh já copia o tema inteiro; aqui só cobre a execução avulsa
    if [[ ! -f "$t/cinnamon/cinnamon.css" ]]; then
        mkdir -p "$t"; cp -a "$ROOT/themes/$B1N_THEME_NAME/cinnamon" "$t/"
    fi
    mkdir -p "$WALL_DIR"
    cp -f "$WALL_SRC"/*.jpg "$WALL_DIR/"
    ok "tema do painel e menus e papel de parede"
}

# ----------------------------------------------------------- aparência ---
apply_settings() {
    local icons ui sz; icons="$(icon_theme)"; ui="$(b1n_ui_font)"; sz="$(b1n_ui_size)"
    local i=/org/cinnamon/desktop/interface w=/org/cinnamon/desktop/wm/preferences
    step "Aparência (GTK, painel, ícones, fontes)"
    dset $i/gtk-theme "$(q "$B1N_THEME_NAME")"
    dset $i/icon-theme "$(q "$icons")"
    dset $i/font-name "$(q "$ui $sz")"
    dset $i/clock-use-24h true
    dset /org/cinnamon/theme/name "$(q "$B1N_THEME_NAME")"
    dset /org/x/apps/portal/color-scheme "'prefer-dark'"
    local x=/org/cinnamon/settings-daemon/plugins/xsettings
    dset $x/antialiasing "'rgba'"
    dset $x/hinting "'slight'"
    dset $x/rgba-order "'rgb'"
    ok "GTK e painel b1n-dark · modo escuro · ícones $icons · $ui $sz nos apps"

    step "Janelas (moldura igual em todos os apps)"
    dset $w/theme "$(q "$B1N_THEME_NAME")"
    dset $w/button-layout "$(q "$BUTTONS")"
    dset $w/titlebar-font "$(q "$B1N_MONO_FONT Bold 10")"
    dset $w/titlebar-uses-system-font false
    dset $w/action-double-click-titlebar "'toggle-maximize'"
    dset $w/action-middle-click-titlebar "'lower'"
    dset /org/cinnamon/muffin/center-new-windows true
    dset /org/cinnamon/muffin/edge-tiling true
    dset /org/cinnamon/muffin/attach-modal-dialogs false
    # sem efeito de "escala" ao abrir/fechar: a moldura aparece já reta e inteira
    dset /org/cinnamon/desktop-effects-map "'none'"
    dset /org/cinnamon/desktop-effects-close "'none'"
    ok "moldura reta de 1 px no Muffin e nos apps GTK · — □ × à direita · títulos em $B1N_MONO_FONT Bold 10"

    apply_workspaces
    apply_panel_icons
    case "$(panel_layout)" in
        keep)    ;;
        omarchy) apply_panel_omarchy ;;
        *)       apply_panel_layout ;;
    esac

    step "Toque (touchpad)"
    local tp=/org/cinnamon/desktop/peripherals/touchpad
    dset $tp/tap-to-click true
    dset $tp/disable-while-typing true
    dset $tp/natural-scroll true
    ok "toque para clicar, ignora a palma ao digitar, rolagem natural"

    apply_terminal

    step "Arquivos (Nemo)"
    dset /org/nemo/preferences/default-folder-viewer "'list-view'"
    dset /org/nemo/list-view/default-zoom-level "'smaller'"
    dset /org/nemo/preferences/ignore-view-metadata true
    dset /org/nemo/window-state/side-pane-view "'places'"
    # sem a barra de menus (Arquivo, Editar…): a tecla Alt mostra o menu
    dset /org/nemo/window-state/start-with-menu-bar false
    # a lista de arquivos usa a fonte geral do sistema; a extensão (nemo-python)
    # garante a mesma fonte dos apps mesmo se o Cinnamon reenviar outra
    local ext="${XDG_DATA_HOME:-$HOME/.local/share}/nemo-python/extensions"
    mkdir -p "$ext"
    sed "s|@FONT@|$(b1n_ui_font) $(b1n_ui_size)|" "$ROOT/configs/nemo/b1n-font.py" > "$ext/b1n-font.py"
    compgen -G "/usr/lib/*/nemo/extensions-3.0/libnemo-python.so" >/dev/null \
        || warn "Nemo: instale o nemo-python (sudo apt install nemo-python)"
    ok "lista compacta, igual em todas as pastas, sem barra de menus (Alt mostra)"

    if [[ $DO_WALLPAPER -eq 1 ]]; then apply_wallpaper; fi
    if [[ $DO_POWER -eq 1 ]]; then apply_power; fi
}

# Áreas de trabalho no jeito do Omarchy: quantidade fixa, Super+N vai, Super+Shift+N leva.
# Ícones do lado direito do painel num tamanho só. O Cinnamon põe os ícones
# coloridos da bandeja (Bluetooth, Flameshot, apps) em 24 px e os simbólicos
# (rede, som, bateria) em 16 px: as caixas têm larguras diferentes e o espaço
# entre os ícones fica desigual. Com os dois em 16 px o passo é o mesmo.
B1N_PANEL_ICON=16
# disposição do painel: keep, omarchy ou mac; o "mac" padrão vira "omarchy"
# quando o estilo escolhido é o do Omarchy (padrão no Linux Mint)
panel_layout() {
    case "${LAYOUT:-mac}" in
        keep|omarchy) printf '%s' "$LAYOUT" ;;
        *) if [[ "$(b1n_estilo)" == omarchy ]]; then printf omarchy; else printf mac; fi ;;
    esac
}
apply_panel_icons() {
    step "Painel (ícones da direita)"
    local key cur new
    for key in panel-zone-icon-sizes panel-zone-symbolic-icon-sizes; do
        cur="$(dconf read /org/cinnamon/$key 2>/dev/null)"
        [[ -n "$cur" ]] || cur="$(gsettings get org.cinnamon $key 2>/dev/null || true)"
        new="$(python3 - "$cur" "$B1N_PANEL_ICON" "$(panel_layout)" <<'PY'
import ast, json, sys
raw, size, layout = sys.argv[1].strip(), int(sys.argv[2]), sys.argv[3]
try:
    zones = json.loads(ast.literal_eval(raw)) if raw else []
except Exception:
    zones = []
if not zones:
    zones = [{"panelId": 1, "left": 0, "center": 0, "right": size}]
if layout == "omarchy":
    # topo fino: ícones de 16 px também no menu; a dock escala pela altura
    ids = {z.get("panelId") for z in zones}
    for pid in (1, 2):
        if pid not in ids:
            zones.append({"panelId": pid, "left": 0, "center": 0, "right": size})
    for z in zones:
        if z.get("panelId") == 1:
            z["left"] = size
for z in zones:
    z["right"] = size
print(json.dumps(zones))
PY
)" || continue
        dset /org/cinnamon/$key "$(q "$new")"
    done
    ok "ícones da bandeja e do sistema em ${B1N_PANEL_ICON} px: espaçamento igual entre eles"
}

# Lista de apps (grouped-window-list) no centro do painel, como uma dock:
# menu à esquerda, apps no meio, bandeja e relógio à direita. O separador
# entre o menu e a lista sai (sem a lista ao lado, ele sobra). Volta com
# --restore (backup de /org/cinnamon/); --layout keep não mexe.
apply_panel_layout() {
    step "Painel (apps no centro)"
    local cur new
    cur="$(dconf read /org/cinnamon/enabled-applets 2>/dev/null)"
    [[ -n "$cur" ]] || cur="$(gsettings get org.cinnamon enabled-applets 2>/dev/null || true)"
    new="$(python3 - "$cur" <<'PY'
import ast, sys
raw = sys.argv[1].strip()
if raw.startswith("@as"): raw = raw[3:].strip()
try:
    items = list(ast.literal_eval(raw)) if raw else []
except Exception:
    sys.exit(1)
gwl = [i for i in items if i.split(":")[3:4] == ["grouped-window-list@cinnamon.org"]]
if not gwl:
    sys.exit(1)
out = []
for i in items:
    panel, zone, order, uuid = i.split(":")[:4]
    rest = i.split(":")[4:]
    if uuid == "separator@cinnamon.org" and zone == "left":
        continue
    if uuid == "grouped-window-list@cinnamon.org":
        i = ":".join([panel, "center", "0", uuid] + rest)
    out.append(i)
print("[" + ", ".join(repr(x) for x in out) + "]")
PY
)" || { warn "lista de apps (grouped-window-list) não encontrada no painel; disposição mantida"; return 0; }
    dset /org/cinnamon/enabled-applets "$new"
    ok "menu à esquerda · apps no centro · bandeja e relógio à direita"
}

# Layout "omarchy": barra fina no topo, como a Waybar do Omarchy (menu e áreas
# numeradas à esquerda, dia e hora no centro, bandeja e sistema à direita) e
# uma dock embaixo, só com a lista de apps, centralizada e que se esconde
# quando uma janela encosta nela. Os applets mantêm o número de instância
# (e as configurações em ~/.config/cinnamon/spices); os que faltam ganham um
# número novo. Volta com --restore (backup de /org/cinnamon/).
B1N_TOP_HEIGHT=26
B1N_DOCK_HEIGHT=40
apply_panel_omarchy() {
    step "Painel (estilo Omarchy: barra no topo e dock embaixo)"
    local cur out
    cur="$(dconf read /org/cinnamon/enabled-applets 2>/dev/null)"
    [[ -n "$cur" ]] || cur="$(gsettings get org.cinnamon enabled-applets 2>/dev/null || true)"
    out="$(python3 - "$cur" <<'PY'
import ast, sys
raw = sys.argv[1].strip()
if raw.startswith("@as"): raw = raw[3:].strip()
try:
    items = list(ast.literal_eval(raw)) if raw else []
except Exception:
    sys.exit(1)
DROP = {"separator@cinnamon.org", "spacer@cinnamon.org", "window-list@cinnamon.org",
        "panel-launchers@cinnamon.org", "show-desktop@cinnamon.org", "cornerbar@cinnamon.org"}
parsed, used = [], set()
for i in items:
    f = i.split(":")
    if len(f) < 4: continue
    iid = f[4] if len(f) > 4 and f[4].isdigit() else None
    if iid: used.add(int(iid))
    parsed.append({"zone": f[1], "order": int(f[2]) if f[2].isdigit() else 0, "uuid": f[3], "id": iid})
nxt = max(used | {0}) + 1
def inst(uuid):
    global nxt
    for p in parsed:
        if p["uuid"] == uuid and not p.get("taken"):
            p["taken"] = True
            if p["id"] is None:
                p["id"] = str(nxt); nxt += 1
            return p["id"]
    i = str(nxt); nxt += 1
    return i
fixed = {"menu@cinnamon.org", "workspace-switcher@cinnamon.org", "calendar@cinnamon.org",
         "grouped-window-list@cinnamon.org"}
menu, ws, cal, gwl = (inst(u) for u in ("menu@cinnamon.org", "workspace-switcher@cinnamon.org",
                                        "calendar@cinnamon.org", "grouped-window-list@cinnamon.org"))
zord = {"left": 0, "center": 1, "right": 2}
rest = sorted((p for p in parsed if p["uuid"] not in fixed | DROP and not p.get("taken")),
              key=lambda p: (zord.get(p["zone"], 3), p["order"]))
seen, right = set(), []
for p in rest:
    if p["uuid"] in seen: continue
    seen.add(p["uuid"]); right.append((p["uuid"], inst(p["uuid"])))
if not right:
    right = [(u, inst(u)) for u in ("systray@cinnamon.org", "xapp-status@cinnamon.org",
             "notifications@cinnamon.org", "network@cinnamon.org", "sound@cinnamon.org",
             "power@cinnamon.org")]
out = [f"panel1:left:0:menu@cinnamon.org:{menu}",
       f"panel1:left:1:workspace-switcher@cinnamon.org:{ws}",
       f"panel1:center:0:calendar@cinnamon.org:{cal}"]
out += [f"panel1:right:{n}:{u}:{i}" for n, (u, i) in enumerate(right)]
out.append(f"panel2:center:0:grouped-window-list@cinnamon.org:{gwl}")
print("[" + ", ".join(repr(x) for x in out) + "]")
print(menu, ws, cal, gwl)
PY
)" || { warn "não consegui ler os applets do painel; disposição mantida"; return 0; }
    local ids menu ws cal gwl
    ids="$(tail -n1 <<<"$out")"
    read -r menu ws cal gwl <<<"$ids"
    dset /org/cinnamon/panels-enabled "['1:0:top', '2:0:bottom']"
    dset /org/cinnamon/panels-height "['1:$B1N_TOP_HEIGHT', '2:$B1N_DOCK_HEIGHT']"
    dset /org/cinnamon/panels-autohide "['1:false', '2:intel']"
    dset /org/cinnamon/panels-hide-delay "['1:0', '2:0']"
    dset /org/cinnamon/panels-show-delay "['1:0', '2:0']"
    dset /org/cinnamon/enabled-applets "$(head -n1 <<<"$out")"
    # configurações dos applets (lidas ao carregar e acompanhadas ao vivo)
    spice_set menu@cinnamon.org "$menu" menu-label='""' menu-icon-size=16
    spice_set workspace-switcher@cinnamon.org "$ws" display-type='"buttons"'
    spice_set calendar@cinnamon.org "$cal" use-custom-format=true \
        custom-format='"%a %d  %H:%M"' custom-tooltip-format='"%A, %e de %B de %Y"'
    spice_set grouped-window-list@cinnamon.org "$gwl" super-num-hotkeys=false \
        title-display=1 show-all-workspaces=true
    ok "topo de ${B1N_TOP_HEIGHT} px: menu e áreas 1…n · dia e hora no centro · bandeja à direita"
    ok "dock de ${B1N_DOCK_HEIGHT} px embaixo, centralizada, se esconde sob janelas"
}

# spice_set UUID INSTÂNCIA chave=valor-json…  grava no arquivo de configuração
# do applet. Se ele ainda não existe, nasce do settings-schema.json com
# __md5__ vazio: o Cinnamon faz a "atualização" e mantém os valores daqui.
spice_set() {
    local uuid="$1" id="$2"; shift 2
    local dir="$CFG/cinnamon/spices/$uuid" schema=""
    for schema in "$DATA/cinnamon/applets/$uuid/settings-schema.json" \
                  "/usr/share/cinnamon/applets/$uuid/settings-schema.json"; do
        [[ -r "$schema" ]] && break
    done
    mkdir -p "$dir"
    python3 - "$dir/$id.json" "$schema" "$@" <<'PY' || warn "configuração de $uuid não gravada"
import json, os, sys
path, schema, pairs = sys.argv[1], sys.argv[2], sys.argv[3:]
if os.path.exists(path):
    d = json.load(open(path))
else:
    d = json.load(open(schema)) if os.path.exists(schema) else {}
    for k, v in d.items():
        if isinstance(v, dict) and "default" in v:
            v["value"] = v["default"]
    d["__md5__"] = ""
for kv in pairs:
    k, v = kv.split("=", 1)
    d.setdefault(k, {})["value"] = json.loads(v)
json.dump(d, open(path, "w"), indent=4)
PY
}

apply_workspaces() {
    local n="${B1N_WORKSPACES:-5}" i kb=/org/cinnamon/desktop/keybindings/wm
    [[ "$n" =~ ^[0-9]+$ && $n -ge 1 && $n -le 9 ]] || { warn "B1N_WORKSPACES=$n inválido (1 a 9); usando 5"; n=5; }
    step "Áreas de trabalho"
    dset /org/cinnamon/muffin/dynamic-workspaces false
    dset /org/cinnamon/desktop/wm/preferences/num-workspaces "$n"
    dset /org/cinnamon/number-workspaces "$n"
    for i in 1 2 3 4 5 6 7 8 9; do
        if [[ $i -le $n ]]; then
            dset $kb/switch-to-workspace-$i "['<Super>$i']"
            dset $kb/move-to-workspace-$i "['<Super><Shift>$i']"
        else
            dset $kb/switch-to-workspace-$i "@as []"
            dset $kb/move-to-workspace-$i "@as []"
        fi
    done
    free_super_numbers
    ok "$n áreas fixas · Super+1…$n troca · Super+Shift+1…$n leva a janela"
}

# A lista de janelas do painel (grouped-window-list) usa Super+1…9 para abrir
# os apps fixados; desliga isso para as teclas ficarem com as áreas de trabalho.
free_super_numbers() {
    local f n=0
    for f in "$CFG"/cinnamon/spices/grouped-window-list@cinnamon.org/*.json; do
        [[ -f "$f" ]] || continue
        python3 - "$f" <<'PY' && n=$((n + 1))
import json, sys
p = sys.argv[1]
d = json.load(open(p))
k = d.get("super-num-hotkeys")
if not isinstance(k, dict) or k.get("value") is False:
    sys.exit(1)
k["value"] = False
json.dump(d, open(p, "w"), indent=4)
PY
    done
    [[ $n -eq 0 ]] || log "  lista de janelas do painel: Super+número liberado para as áreas"
}

# GNOME Terminal: perfil padrão com a paleta b1n (o mesmo do GNOME).
apply_terminal() {
    have gnome-terminal || { log "GNOME Terminal não instalado; terminal mantido"; return 0; }
    step "Terminal (GNOME Terminal)"
    local base=/org/gnome/terminal/legacy/profiles: id p
    id="$(dconf read $base/default 2>/dev/null | tr -d "'" || true)"
    if [[ -z "$id" ]]; then
        id="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || python3 -c 'import uuid;print(uuid.uuid4())')"
        dset $base/default "$(q "$id")"
        dset $base/list "[$(q "$id")]"
    fi
    p="$base/:$id"
    dset "$p/visible-name" "'b1n dark'"
    dset "$p/use-system-font" false
    dset "$p/font" "$(q "$B1N_MONO_FONT 10")"
    dset "$p/use-theme-colors" false
    # fundo: tom das listas (azul) ou o cinza escuro do painel (equilux)
    local tfg tbg; tfg="$(b1n_color '#e1ebf7')"; tbg='#242427'
    [[ "$B1N_CORES" != equilux ]] || tbg='#2d2d2d'
    [[ "$B1N_CORES" != europa ]] || tbg='#1c1c1e'
    dset "$p/foreground-color" "$(q "$tfg")"
    dset "$p/background-color" "$(q "$tbg")"
    dset "$p/palette" "['#1c1c1e','#fa6d80','#cef058','#ffd330','#93b6f2','#cba6f7','#8fd8d2','#c4cfdc','#5e6068','#ff8d9c','#dcf585','#ffe170','#b3cdf7','#dcc2fa','#b0e6e1','#f4f8fc']"
    dset "$p/bold-is-bright" false
    dset "$p/cursor-colors-set" true
    dset "$p/cursor-background-color" "$(q "$tfg")"
    dset "$p/cursor-foreground-color" "$(q "$tbg")"
    dset "$p/cursor-shape" "'ibeam'"
    dset "$p/highlight-colors-set" true
    dset "$p/highlight-background-color" "$(q "$(b1n_color '#4a8eff')")"
    dset "$p/highlight-foreground-color" "'#ffffff'"
    dset "$p/scrollbar-policy" "'never'"
    dset "$p/default-size-columns" 168
    dset "$p/default-size-rows" 53
    dset /org/gnome/terminal/legacy/theme-variant "'dark'"
    dset /org/gnome/terminal/legacy/default-show-menubar false
    # terminal padrão do Cinnamon (Ctrl+Alt+T e "Abrir no terminal" do Nemo)
    dset /org/cinnamon/desktop/default-applications/terminal/exec "'gnome-terminal'"
    ok "$B1N_MONO_FONT 10 com as cores do terminal Europa · paleta $B1N_CORES"
}

apply_wallpaper() {
    step "Papel de parede"
    local f="$WALL_DIR/b1n-dark-3840x2160.jpg" b=/org/cinnamon/desktop/background
    [[ -f "$f" ]] || f="$WALL_DIR/b1n-dark-1920x1080.jpg"
    dset $b/picture-uri "$(q "file://$f")"
    dset $b/picture-options "'zoom'"
    dset $b/primary-color "'#161618'"
    dset $b/color-shading-type "'solid'"
    # o Linux Mint pode vir com a troca automática de fundos ligada
    dset $b/slideshow/slideshow-enabled false
    ok "Europa (lua de Júpiter)"
}

# Energia: o notebook fica sempre ligado e com a tela acesa (a tampa é do
# systemd-logind, etapa "power" do setup-apps.sh).
apply_power() {
    step "Energia (suspensão e tela)"
    local pw=/org/cinnamon/settings-daemon/plugins/power
    dset $pw/sleep-inactive-ac-timeout 0
    dset $pw/sleep-inactive-battery-timeout 0
    dset $pw/sleep-display-ac 0
    dset $pw/sleep-display-battery 0
    dset $pw/idle-dim-battery false
    dset /org/cinnamon/desktop/session/idle-delay "uint32 0"
    dset /org/cinnamon/desktop/screensaver/lock-enabled false
    ok "sem suspensão por inatividade · tela sempre acesa"
}

# Tema do painel e do Muffin só recarregam numa sessão no ar.
reload_session() {
    [[ "${XDG_CURRENT_DESKTOP:-}" == *Cinnamon* ]] || { log "fora da sessão Cinnamon: vale no próximo login"; return 0; }
    if have cinnamon-dbus-command && cinnamon-dbus-command ReloadTheme >/dev/null 2>&1; then
        ok "tema recarregado nesta sessão"
    else
        log "o painel pega o tema novo no próximo login (ou Ctrl+Alt+Esc)"
    fi
}

# ---------------------------------------------------------- restaurar ---
restore() {
    step "Restaurando o Cinnamon"
    local t name path bk any=0
    for t in "${DCONF_TREES[@]}"; do
        name="${t%%:*}"; path="${t#*:}"
        bk="$B1N_STATE_DIR/backup/dconf-$name.ini"
        [[ -e "$bk" ]] || continue
        dconf reset -f "$path"
        dconf load "$path" < "$bk"
        rm -f "$bk"; ok "$path"; any=1
    done
    if [[ $any -eq 1 ]]; then ok "configurações do Cinnamon como antes"
    else log "nada salvo para restaurar"; fi
}

case "$ACTION" in
    apply)
        have dconf || die "dconf não encontrado (pacote dconf-cli)."
        have python3 || die "python3 não encontrado."
        dconf read /org/cinnamon/desktop/interface/gtk-theme >/dev/null 2>&1 \
            || die "o dconf não respondeu (sem sessão D-Bus?): rode dentro da sessão Cinnamon."
        mkdir -p "$B1N_STATE_DIR"
        backup_cinnamon
        install_assets
        apply_settings
        reload_session
        ;;
    restore) restore ;;
esac
