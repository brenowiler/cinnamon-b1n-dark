#!/usr/bin/env bash
# ==========================================================================
# b1n dark — aplica o visual no GNOME 46–48 (Debian 13 ou Zorin OS 18,
# Wayland ou X11).
#
#   apply-gnome.sh                 tema + layout (barra suspensa + dock)
#   apply-gnome.sh --layout keep   só o tema; dock e favoritos ficam como estão
#   apply-gnome.sh --restore       volta tudo ao estado anterior
#   apply-gnome.sh --keep-power    não mexe na energia (suspensão, tela)
#   apply-gnome.sh --no-wallpaper  não troca o papel de parede
#   apply-gnome.sh --no-sefaz      não instala o Monitor SEFAZ
#
# Tema: GTK b1n-dark, tema do GNOME Shell b1n-dark (barra superior suspensa
# a 8 px das bordas, cantos retos, na disposição do Flat Remix GNOME: áreas
# de trabalho à esquerda · data e hora no centro abrindo notificações e
# calendário · ícones de sistema à direita), modo escuro, destaque branco-gelo,
# fontes do Omarchy (JetBrainsMono Nerd Font no Shell, terminal e títulos;
# Adwaita Sans nos apps), ícones, GNOME Terminal com a paleta
# b1n, Arquivos em lista e o papel de parede Europa.
#
# Áreas de trabalho: 5 fixas (B1N_WORKSPACES), numeradas no canto esquerdo
# da barra como no Omarchy; Super+N vai para a área N e Super+Shift+N leva a
# janela para ela.
#
# Estilo Omarchy (install.sh --estilo omarchy): a barra fica colada no topo,
# reta e fina como a Waybar e as áreas só nos números, com a atual
# sublinhada (gnome/estilo-omarchy.css, somado à folha da extensão b1n-dark).
#
# Layout: dock (Dash to Dock) embaixo no estilo do Mac (flutuante, vidro
# fosco com cantos arredondados, ícones de 44 px, ponto embaixo dos apps
# abertos) ou, no estilo Omarchy, reta como a do Omarchy (contorno de 1 px,
# ícones de 36 px, traço nos abertos); se esconde quando uma janela encosta;
# Firefox fixo nela;
# ícones de bandeja (AppIndicator).
#
# Notas adesivas (se o Sticky Notes estiver instalado): Super+N cria uma nota
# nova, Super+Shift+N mostra todas.
#
# Teclado: português do Brasil (ABNT2) por padrão; B1N_TECLADO=us+intl
# para o americano internacional, B1N_TECLADO=manter para não mexer.
#
# Zorin OS 18: o painel do Zorin (Zorin Taskbar), o menu e os ícones da área
# de trabalho são desligados e a barra superior + dock do b1n entram no lugar;
# a bandeja do Zorin e o Tiling Shell continuam. Fontes: as do próprio Zorin
# (install.sh --fontes sistema, padrão no Zorin).
#
# Tudo é gravado pelo dconf (o mesmo caminho das Configurações). Antes da
# primeira mudança, as árvores tocadas são salvas em
# ~/.local/state/b1n-dark/backup/ e o --restore as devolve.
#
# Monitor SEFAZ: extensão com a disponibilidade dos webservices da NF-e,
# NFC-e, CT-e e demais documentos por estado (bandeira na barra). Baixada de
# github.com/brenowiler/omarchy-monitor-sefaz a cada execução (instala ou
# atualiza); se não houver rede, fica a versão já instalada.
#
# Energia (notebook): nunca suspende por inatividade e a tela não apaga nem
# bloqueia sozinha (a tampa fica na etapa "power" do setup-apps.sh).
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
LAYOUT=mac
DO_WALLPAPER=1
DO_POWER=1
DO_SEFAZ=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --restore)      ACTION=restore ;;
        --layout)       LAYOUT="${2:?informe mac ou keep}"; shift ;;
        --no-layout)    LAYOUT=keep ;;
        --no-wallpaper) DO_WALLPAPER=0 ;;
        --keep-power)   DO_POWER=0 ;;
        --no-sefaz)     DO_SEFAZ=0 ;;
        -h|--help)      sed -n '3,58p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done
[[ $LAYOUT == mac || $LAYOUT == keep ]] || die "--layout aceita mac ou keep."
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
b1n_log_start "gnome-$ACTION" "${B1N_ARGS[@]}"

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
WALL_SRC="$ROOT/gnome/wallpaper"
WALL_DIR="$DATA/backgrounds/b1n-dark"
EXT_UUID="b1n-dark@b1n-dark"
EXT_SRC="$ROOT/gnome/extension/$EXT_UUID"
EXT_DIR="$DATA/gnome-shell/extensions/$EXT_UUID"
STATE_LAYOUT="$B1N_STATE_DIR/gnome-layout"

# árvores do dconf que este script altera (cada uma é salva uma vez)
DCONF_TREES=(
    "desktop:/org/gnome/desktop/"
    "shell:/org/gnome/shell/"
    "mutter:/org/gnome/mutter/"
    "power:/org/gnome/settings-daemon/plugins/power/"
    "terminal:/org/gnome/terminal/legacy/"
    "nautilus:/org/gnome/nautilus/"
    "atalhos:/org/gnome/settings-daemon/plugins/media-keys/"
)

SEFAZ_UUID="monitor-sefaz@b1n"
SEFAZ_DIR="$DATA/gnome-shell/extensions/$SEFAZ_UUID"
SEFAZ_TAR="https://codeload.github.com/brenowiler/omarchy-monitor-sefaz/tar.gz/refs/heads/main"

EXT_USER_THEME="user-theme@gnome-shell-extensions.gcampax.github.com"
EXT_DOCKS="dash-to-dock@micxgx.gmail.com ubuntu-dock@ubuntu.com"
EXT_TRAYS="zorin-appindicator@zorinos.com appindicatorsupport@rgcjonas.gmail.com ubuntu-appindicators@ubuntu.com"
# Zorin OS: o painel (Zorin Taskbar, um Dash to Panel), o menu, a dock e os
# ícones da área de trabalho do Zorin dão lugar à barra superior e à dock do
# b1n. Ficam: bandeja (Zorin AppIndicator), Tiling Shell e as demais.
ZORIN_OFF_RE="^zorin-(taskbar|menu|dash|desktop-icons|hide-activities[^@]*|[^@]*move-clock[^@]*)@"

# ------------------------------------------------------------- dconf ---
dset() { dconf write "$1" "$2"; }
q() { local s="${1//\\/\\\\}"; printf "'%s'" "${s//\'/\\\'}"; }   # string GVariant

backup_gnome() {
    local t name path dst
    mkdir -p "$B1N_STATE_DIR/backup"
    for t in "${DCONF_TREES[@]}"; do
        name="${t%%:*}"; path="${t#*:}"
        dst="$B1N_STATE_DIR/backup/dconf-$name.ini"
        [[ -e "$dst" ]] || dconf dump "$path" > "$dst"
    done
}

ext_installed() {
    local d
    for d in "$DATA/gnome-shell/extensions" /usr/share/gnome-shell/extensions \
             /usr/local/share/gnome-shell/extensions; do
        [[ -f "$d/$1/metadata.json" ]] && return 0
    done
    return 1
}
first_installed() { local u; for u in "$@"; do ext_installed "$u" && { printf '%s' "$u"; return 0; }; done; return 1; }

# Lista de extensões como o Shell a vê: o valor gravado ou, sem ele, o padrão
# da distribuição (o Zorin e o Ubuntu ligam as suas pelo padrão do schema;
# ler só o dconf as perderia).
ext_list() { # enabled-extensions|disabled-extensions
    local v=""
    if have gsettings; then v="$(gsettings get org.gnome.shell "$1" 2>/dev/null)" || v=""; fi
    [[ -n "$v" ]] || v="$(dconf read "/org/gnome/shell/$1" 2>/dev/null || true)"
    printf '%s' "$v"
}

# Liga (+uuid) ou desliga (-uuid) extensões: ajusta enabled/disabled-extensions
# sem duplicar e, com a sessão no ar, pede ao Shell para aplicar já.
set_extensions() {
    local out
    mapfile -t out < <(python3 - "$(ext_list enabled-extensions)" "$(ext_list disabled-extensions)" "$@" <<'PY'
import ast, sys
def parse(s):
    s = s.strip()
    if s.startswith('@as'): s = s[3:].strip()
    try: return list(ast.literal_eval(s)) if s else []
    except Exception: return []
cur, dis = parse(sys.argv[1]), parse(sys.argv[2])
for op in sys.argv[3:]:
    u = op[1:]
    if op[0] == '+':
        if u not in cur: cur.append(u)
        dis = [x for x in dis if x != u]
    else:
        cur = [x for x in cur if x != u]
        if u not in dis: dis.append(u)
fmt = lambda l: ('[' + ', '.join(repr(x) for x in l) + ']') if l else '@as []'
print(fmt(cur)); print(fmt(dis))
PY
)
    dset /org/gnome/shell/enabled-extensions "${out[0]}"
    dset /org/gnome/shell/disabled-extensions "${out[1]}"
    dset /org/gnome/shell/disable-user-extensions false
    if have gnome-extensions; then
        local op; for op in "$@"; do
            if [[ $op == +* ]]; then gnome-extensions enable "${op#+}" >/dev/null 2>&1 || true
            else gnome-extensions disable "${op#-}" >/dev/null 2>&1 || true; fi
        done
    fi
}
enable_extensions()  { local u a=(); for u in "$@"; do a+=("+$u"); done; set_extensions "${a[@]}"; }
disable_extensions() { local u a=(); for u in "$@"; do a+=("-$u"); done; set_extensions "${a[@]}"; }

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

# --------------------------------------------------------- arquivos ---
install_assets() {
    step "Arquivos do tema GNOME"
    mkdir -p "$WALL_DIR"
    cp -f "$WALL_SRC"/*.jpg "$WALL_DIR/"
    rm -rf "$EXT_DIR"; mkdir -p "$EXT_DIR"
    cp -f "$EXT_SRC"/* "$EXT_DIR/"
    # estilo Omarchy: barra reta colada no topo (Waybar) e dock sólida
    [[ "$(b1n_estilo)" != omarchy ]] || cat "$ROOT/gnome/estilo-omarchy.css" >> "$EXT_DIR/stylesheet.css"
    # fonte mono e paleta escolhidas no install.sh (--mono, --cores)
    b1n_mono_sed "$EXT_DIR"; b1n_palette_sed "$EXT_DIR"
    if [[ ! -f "$HOME/.themes/$B1N_THEME_NAME/gnome-shell/gnome-shell.css" ]]; then
        mkdir -p "$HOME/.themes/$B1N_THEME_NAME"
        cp -a "$ROOT/themes/$B1N_THEME_NAME/gnome-shell" "$HOME/.themes/$B1N_THEME_NAME/"
        b1n_mono_sed "$HOME/.themes/$B1N_THEME_NAME/gnome-shell"
        b1n_palette_sed "$HOME/.themes/$B1N_THEME_NAME/gnome-shell"
    fi
    ok "papel de parede, tema do Shell e extensão de estilo da dock"
}

# ------------------------------------------------------ aparência ---
apply_settings() {
    local icons ui sz; icons="$(icon_theme)"; ui="$(b1n_ui_font)"; sz="$(b1n_ui_size)"
    local i=/org/gnome/desktop/interface
    step "Aparência (GTK, ícones, fontes)"
    dset $i/gtk-theme "$(q "$B1N_THEME_NAME")"
    dset $i/icon-theme "$(q "$icons")"
    dset $i/color-scheme "'prefer-dark'"
    dset $i/accent-color "'slate'" 2>/dev/null || true   # GNOME 47+
    dset $i/font-name "$(q "$ui $sz")"
    dset $i/document-font-name "$(q "$ui $sz")"
    dset $i/monospace-font-name "$(q "$B1N_MONO_FONT $B1N_MONO_SIZE")"
    dset $i/font-hinting "'slight'"
    dset $i/font-antialiasing "'rgba'"
    dset $i/clock-format "'24h'"
    dset $i/clock-show-weekday true
    dset $i/enable-hot-corners false
    dset $i/show-battery-percentage true
    ok "GTK b1n-dark · modo escuro · ícones $icons · $ui $sz nos apps · $B1N_MONO_FONT $B1N_MONO_SIZE"

    step "Janelas"
    dset /org/gnome/desktop/wm/preferences/button-layout "'appmenu:minimize,maximize,close'"
    # títulos na mono (Omarchy) ou, com as fontes do sistema, na da interface
    local tfont="$B1N_MONO_FONT Bold 10"
    [[ "$B1N_MONO" != sistema ]] || tfont="$ui Bold $sz"
    dset /org/gnome/desktop/wm/preferences/titlebar-font "$(q "$tfont")"
    dset /org/gnome/desktop/wm/preferences/titlebar-uses-system-font false
    dset /org/gnome/mutter/center-new-windows true
    dset /org/gnome/mutter/edge-tiling true
    ok "— □ × à direita · janelas novas no centro · encaixe nas bordas"

    apply_workspaces

    step "GNOME Shell (barra superior suspensa)"
    if ext_installed "$EXT_USER_THEME"; then
        enable_extensions "$EXT_USER_THEME" "$EXT_UUID"
        dset /org/gnome/shell/extensions/user-theme/name "$(q "$B1N_THEME_NAME")"
        ok "tema do Shell b1n-dark: barra de vidro a 4 px das bordas, cantos retos, calendário no centro"
    else
        enable_extensions "$EXT_UUID"
        warn "extensão User Themes ausente (pacote gnome-shell-extensions): o Shell fica no tema padrão"
    fi

    step "Toque (touchpad)"
    local tp=/org/gnome/desktop/peripherals/touchpad
    dset $tp/tap-to-click true
    dset $tp/tap-and-drag true
    dset $tp/disable-while-typing true
    dset $tp/natural-scroll true
    ok "toque para clicar, toque duplo arrasta, ignora a palma ao digitar (tela sensível: nativo no GNOME)"

    apply_keyboard
    apply_notas

    apply_terminal

    step "Arquivos (Nautilus)"
    dset /org/gnome/nautilus/preferences/default-folder-viewer "'list-view'"
    dset /org/gnome/nautilus/list-view/use-tree-view true
    ok "lista com pastas expansíveis"

    if [[ $DO_WALLPAPER -eq 1 ]]; then apply_wallpaper; fi
    if [[ $DO_POWER -eq 1 ]]; then apply_power; fi
}

# Teclado: B1N_TECLADO (padrão "br", ABNT2; "us+intl" para o americano
# internacional; "manter" não mexe). Troca a lista inteira de layouts, o que
# também tira métodos de entrada que o instalador tenha posto (ex.: japonês).
apply_keyboard() {
    local t="${B1N_TECLADO:-br}" k=/org/gnome/desktop/input-sources
    [[ "$t" != manter ]] || return 0
    step "Teclado"
    dset $k/sources "[('xkb', $(q "$t"))]"
    dset $k/mru-sources "[('xkb', $(q "$t"))]"
    dset $k/per-window false
    ok "layout $t$([[ $t == br ]] && echo ' (português do Brasil, ABNT2)')"
}

# Notas adesivas (Sticky Notes, etapa "notas" do setup-apps): Super+N cria
# uma nota nova (quantas quiser) e Super+Shift+N mostra todas. O Super+N do
# GNOME (foco na notificação) sai para dar lugar ao atalho.
NOTAS_APP="com.vixalien.sticky"
MK=/org/gnome/settings-daemon/plugins/media-keys
apply_notas() {
    have flatpak && flatpak info "$NOTAS_APP" >/dev/null 2>&1 || return 0
    step "Notas adesivas (atalhos)"
    mkdir -p "$HOME/.local/bin"
    install -m 0755 "$ROOT/scripts/bin/b1n-nota" "$HOME/.local/bin/b1n-nota"
    atalho b1n-nota-nova "Nota adesiva nova" "$HOME/.local/bin/b1n-nota" "<Super>n"
    atalho b1n-nota-todas "Todas as notas adesivas" "$HOME/.local/bin/b1n-nota todas" "<Super><Shift>n"
    dset /org/gnome/shell/keybindings/focus-active-notification "@as []"
    ok "Super+N: nota nova · Super+Shift+N: todas as notas"
}

# Atalho personalizado do GNOME (o mesmo das Configurações › Teclado).
atalho() { # id nome comando tecla
    local path="$MK/custom-keybindings/$1/" lista
    lista="$(dconf read "$MK/custom-keybindings" 2>/dev/null || true)"
    lista="$(python3 - "$lista" "$path" <<'PY'
import ast, sys
atual, novo = sys.argv[1].strip(), sys.argv[2]
if atual.startswith("@as"):
    atual = atual[3:].strip()
itens = ast.literal_eval(atual) if atual else []
if novo not in itens:
    itens.append(novo)
print("[" + ", ".join("'%s'" % i for i in itens) + "]")
PY
)"
    dset "$MK/custom-keybindings" "$lista"
    dset "${path}name" "$(q "$2")"
    dset "${path}command" "$(q "$3")"
    dset "${path}binding" "$(q "$4")"
}

# Áreas de trabalho no jeito do Omarchy: quantidade fixa, números na barra
# (extensão b1n-dark) e Super+N / Super+Shift+N. No GNOME, Super+1…9 abre
# os apps da dock; esses atalhos saem para dar lugar às áreas.
apply_workspaces() {
    local n="${B1N_WORKSPACES:-5}" i kb=/org/gnome/desktop/wm/keybindings
    [[ "$n" =~ ^[0-9]+$ && $n -ge 1 && $n -le 9 ]] || { warn "B1N_WORKSPACES=$n inválido (1 a 9); usando 5"; n=5; }
    step "Áreas de trabalho"
    dset /org/gnome/mutter/dynamic-workspaces false
    dset /org/gnome/desktop/wm/preferences/num-workspaces "$n"
    for i in 1 2 3 4 5 6 7 8 9; do
        dset /org/gnome/shell/keybindings/switch-to-application-$i "@as []"
        if [[ $i -le $n ]]; then
            dset $kb/switch-to-workspace-$i "['<Super>$i']"
            dset $kb/move-to-workspace-$i "['<Super><Shift>$i']"
        else
            dset $kb/switch-to-workspace-$i "@as []"
            dset $kb/move-to-workspace-$i "@as []"
        fi
    done
    # Super+Tab troca de app (padrão do GNOME); Super+Ctrl+setas anda entre áreas.
    dset $kb/switch-to-workspace-left "['<Super><Control>Left', '<Control><Alt>Left']"
    dset $kb/switch-to-workspace-right "['<Super><Control>Right', '<Control><Alt>Right']"
    ok "$n áreas fixas · números na barra · Super+1…$n troca · Super+Shift+1…$n leva a janela"
}

# GNOME Terminal: perfil padrão com a paleta b1n (cria um se não houver).
apply_terminal() {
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
    dset "$p/font" "$(q "$B1N_MONO_FONT $B1N_MONO_SIZE")"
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
    ok "$B1N_MONO_FONT $B1N_MONO_SIZE com as cores do terminal Europa · paleta $B1N_CORES"
    apply_terminal_temas "$base" "$p"
}

# Temas extras (configs/terminal-themes.json): perfis a mais, da mesma família
# do Europa, que aparecem no menu Perfis do terminal. O padrão não muda; os ids
# são fixos, então rodar de novo só atualiza os mesmos perfis.
apply_terminal_temas() { # base-dos-perfis perfil-padrão
    local base="$1" padrao="$2" arq="$ROOT/configs/terminal-themes.json" linhas lista nomes=()
    [[ -r "$arq" ]] || return 0
    linhas="$(python3 - "$arq" <<'PY'
import json, sys
for t in json.load(open(sys.argv[1]))["temas"]:
    pal = "[" + ",".join("'%s'" % c for c in t["paleta"]) + "]"
    print("\t".join([t["id"], t["nome"], t["fundo"], t["texto"], t["selecao"], pal]))
PY
)" || { warn "temas do terminal não lidos"; return 0; }
    lista="$(dconf read "$base/list" 2>/dev/null || true)"
    local id nome fundo texto sel pal p chave
    while IFS=$'\t' read -r id nome fundo texto sel pal; do
        [[ -n "$id" ]] || continue
        p="$base/:$id"
        # mesma fonte, cursor e tamanho do perfil padrão
        for chave in use-system-font font bold-is-bright cursor-colors-set cursor-shape \
                     highlight-colors-set scrollbar-policy default-size-columns default-size-rows; do
            local v; v="$(dconf read "$padrao/$chave" 2>/dev/null || true)"
            [[ -z "$v" ]] || dset "$p/$chave" "$v"
        done
        dset "$p/visible-name" "$(q "$nome")"
        dset "$p/use-theme-colors" false
        dset "$p/foreground-color" "$(q "$texto")"
        dset "$p/background-color" "$(q "$fundo")"
        dset "$p/palette" "$pal"
        dset "$p/cursor-background-color" "$(q "$texto")"
        dset "$p/cursor-foreground-color" "$(q "$fundo")"
        dset "$p/highlight-background-color" "$(q "$sel")"
        dset "$p/highlight-foreground-color" "$(q "$texto")"
        [[ "$lista" == *"$id"* ]] || lista="$(python3 -c 'import ast,sys
l=sys.argv[1].strip(); l=l[3:].strip() if l.startswith("@as") else l
v=list(ast.literal_eval(l)) if l else []
v.append(sys.argv[2]); print("[" + ", ".join(repr(x) for x in v) + "]")' "$lista" "$id")"
        nomes+=("${nome#b1n }")
    done <<<"$linhas"
    [[ -z "$lista" ]] || dset "$base/list" "$lista"
    ok "temas extras no menu Perfis do terminal: ${nomes[*]}"
}

wallpaper_file() {
    if [[ -f "$WALL_DIR/b1n-dark-3840x2160.jpg" ]]; then
        printf '%s' "$WALL_DIR/b1n-dark-3840x2160.jpg"   # o GNOME reduz sozinho
    else
        printf '%s' "$WALL_DIR/b1n-dark-1920x1080.jpg"
    fi
}

apply_wallpaper() {
    step "Papel de parede"
    local uri; uri="file://$(wallpaper_file)"
    dset /org/gnome/desktop/background/picture-uri "$(q "$uri")"
    dset /org/gnome/desktop/background/picture-uri-dark "$(q "$uri")"
    dset /org/gnome/desktop/background/picture-options "'zoom'"
    dset /org/gnome/desktop/background/primary-color "'#161618'"
    dset /org/gnome/desktop/screensaver/picture-uri "$(q "$uri")"
    dset /org/gnome/desktop/screensaver/picture-options "'zoom'"
    ok "Europa (lua de Júpiter) no fundo e na tela de bloqueio"
}

# Energia: o notebook fica sempre ligado e com a tela acesa. Suspender continua
# possível pelo menu do canto. A tampa é do systemd-logind (setup-apps power).
apply_power() {
    step "Energia (suspensão e tela)"
    local pw=/org/gnome/settings-daemon/plugins/power
    dset $pw/sleep-inactive-ac-type "'nothing'"
    dset $pw/sleep-inactive-battery-type "'nothing'"
    dset $pw/idle-dim false
    dset $pw/power-button-action "'interactive'"
    dset /org/gnome/desktop/session/idle-delay "uint32 0"
    dset /org/gnome/desktop/screensaver/lock-enabled false
    dset /org/gnome/desktop/screensaver/idle-activation-enabled false
    if [[ -f /etc/systemd/logind.conf.d/90-b1n-lid.conf ]]; then
        ok "sem suspensão por inatividade · tela sempre acesa · tampa fechada não faz nada"
    else
        ok "sem suspensão por inatividade · tela sempre acesa"
        warn "falta a parte do sistema para a tampa: sudo scripts/setup-apps.sh --only power --no-upgrade"
    fi
}

# -------------------------------------------------------- layout ---
# Apps da dock: o primeiro que existir de cada linha (IDs .desktop). Um
# nome com * fixa todos os que casarem (apps web de cada empresa).
DOCK_APPS=(
    "org.gnome.Nautilus"
    "google-chrome|brave-browser|com.brave.Browser"
    "firefox-esr|firefox|firefox_firefox|org.mozilla.firefox"
    "org.gnome.Terminal|org.gnome.Console"
    "code|com.visualstudio.code"
    "org.telegram.desktop|telegramdesktop"
    "b1n-webapp-discord|com.discordapp.Discord"
    "b1n-webapp-teams-*|com.github.IsmaelMartinez.teams_for_linux"
    "b1n-webapp-outlook-*"
    "b1n-webapp-whatsapp-*"
    "b1n-webapp-chatgpt|chatgpt"
    "b1n-webapp-claude|claude-desktop"
    "com.spotify.Client"
    "com.obsproject.Studio"
    "dbeaver-ce|io.dbeaver.DBeaverCommunity"
    "com.vixalien.sticky"
    "org.gnome.Settings"
)

desktop_exists() {
    local d
    for d in "$DATA/applications" /usr/share/applications /usr/local/share/applications \
             "$DATA/flatpak/exports/share/applications" /var/lib/flatpak/exports/share/applications \
             /var/lib/snapd/desktop/applications; do
        [[ -f "$d/$1.desktop" ]] && return 0
    done
    return 1
}

dock_ids() {
    local entry alt alts
    for entry in "${DOCK_APPS[@]}"; do
        IFS='|' read -ra alts <<<"$entry"
        for alt in "${alts[@]}"; do
            if [[ "$alt" == *'*'* ]]; then
                local f found=0
                for f in "$DATA/applications/"$alt.desktop; do
                    [[ -f "$f" ]] || continue
                    printf '%s\n' "${f##*/}"; found=1
                done
                [[ $found -eq 1 ]] && break
            elif desktop_exists "$alt"; then printf '%s.desktop\n' "$alt"; break; fi
        done
    done
}

apply_layout() {
    step "Layout (dock + bandeja)"
    local apps=() a list="" dock tray d=/org/gnome/shell/extensions/dash-to-dock
    mapfile -t apps < <(dock_ids)
    for a in "${apps[@]}"; do list+="${list:+,}$(q "$a")"; done
    dset /org/gnome/shell/favorite-apps "[$list]"
    ok "${#apps[@]} app(s) fixado(s) na dock"

    if dock="$(first_installed $EXT_DOCKS)"; then
        dset $d/dock-position "'BOTTOM'"
        dset $d/extend-height false
        dset $d/dock-fixed false
        dset $d/intellihide true
        dset $d/intellihide-mode "'FOCUS_APPLICATION_WINDOWS'"
        dset $d/autohide true
        dset $d/dash-max-icon-size 44
        dset $d/icon-size-fixed true
        dset $d/custom-theme-shrink true
        dset $d/apply-custom-theme false
        dset $d/transparency-mode "'DEFAULT'"
        dset $d/show-trash false
        dset $d/show-mounts false
        dset $d/show-apps-button true
        dset $d/show-apps-at-top false
        dset $d/running-indicator-style "'DOT'"
        dset $d/custom-theme-customize-running-dots true
        dset $d/custom-theme-running-dots-color "$(q "$(b1n_color '#e1ebf7')")"
        dset $d/custom-theme-running-dots-border-color "$(q "$(b1n_color '#e1ebf7')")"
        dset $d/click-action "'focus-minimize-or-previews'"
        dset $d/scroll-action "'cycle-windows'"
        dset $d/hot-keys false
        dset $d/multi-monitor false
        dset $d/height-fraction 0.9
        if [[ "$(b1n_estilo)" == omarchy ]]; then
            # dock do Omarchy: ícones de 36 px e traços (não pontos) nos apps abertos
            dset $d/dash-max-icon-size 36
            dset $d/running-indicator-style "'DASHES'"
            enable_extensions "$dock"
            ok "dock no estilo do Omarchy: reta, colada embaixo, contorno fino, ícones de 36 px, traço nos abertos; some quando uma janela encosta"
        else
            enable_extensions "$dock"
            ok "dock no estilo do Mac: flutuante, vidro com cantos arredondados, ícones de 44 px, ponto nos abertos; some quando uma janela encosta"
        fi
        zorin_layout_off
    else
        warn "Dash to Dock ausente (pacote gnome-shell-extension-dashtodock): sem dock fixa"
        if b1n_is_zorin; then
            warn "Zorin: a barra de tarefas do Zorin fica ligada até a Dash to Dock ser instalada (sudo scripts/setup-apps.sh --only base --no-upgrade)"
        fi
    fi
    if tray="$(first_installed $EXT_TRAYS)"; then
        enable_extensions "$tray"
        ok "ícones de bandeja (AppIndicator) na barra superior"
    else
        warn "AppIndicator ausente (pacote gnome-shell-extension-appindicator): sem ícones de bandeja"
    fi
    mkdir -p "$STATE_LAYOUT"; touch "$STATE_LAYOUT/applied"
}

# Zorin OS: desliga o painel, o menu e os ícones de mesa do Zorin (a barra
# superior do GNOME volta sozinha). O backup do dconf (/org/gnome/shell/)
# devolve tudo no --restore; pelo Zorin Appearance também dá para voltar.
zorin_layout_off() {
    b1n_is_zorin || return 0
    local u off=()
    while IFS= read -r u; do
        [[ -n "$u" && "$u" =~ $ZORIN_OFF_RE ]] && off+=("$u")
    done < <(python3 -c 'import ast, sys
s = sys.argv[1].strip()
s = s[3:].strip() if s.startswith("@as") else s
print("\n".join(ast.literal_eval(s) if s else []))' "$(ext_list enabled-extensions)" 2>/dev/null)
    if [[ ${#off[@]} -gt 0 ]]; then
        disable_extensions "${off[@]}"
        ok "Zorin: desligados ${off[*]//@zorinos.com/} · barra superior e dock do b1n no lugar"
    else
        ok "Zorin: painel e menu do Zorin já desligados"
    fi
}

# --------------------------------------------------- Monitor SEFAZ ---
apply_sefaz() {
    step "Monitor SEFAZ"
    local tmp src
    if ! have curl || ! have tar; then
        warn "Monitor SEFAZ: faltam curl e tar"; return 0
    fi
    tmp="$(mktemp -d)"
    if curl -fsSL --retry 2 --max-time 120 -o "$tmp/sefaz.tar.gz" "$SEFAZ_TAR" \
       && tar -xzf "$tmp/sefaz.tar.gz" -C "$tmp" \
       && src="$(find "$tmp" -mindepth 2 -maxdepth 3 -path '*/gnome/install.sh' -printf '%h\n' | head -1)" \
       && [[ -n "$src" ]] && bash "$src/install.sh" >"$tmp/install.log" 2>&1; then
        enable_extensions "$SEFAZ_UUID"
        ok "Monitor SEFAZ: bandeira de $(dconf read /org/gnome/shell/extensions/monitor-sefaz/estado-principal 2>/dev/null | tr -d "'" | grep . || echo SP) na barra · opções: gnome-extensions prefs $SEFAZ_UUID"
    elif ext_installed "$SEFAZ_UUID"; then
        warn "Monitor SEFAZ: não deu para baixar a versão nova; fica a instalada"
        enable_extensions "$SEFAZ_UUID"
    else
        [[ -f "$tmp/install.log" ]] && tail -3 "$tmp/install.log" >&2
        warn "Monitor SEFAZ: não deu para baixar (sem rede?) · rode de novo: scripts/apply-gnome.sh --layout keep"
    fi
    rm -rf -- "${tmp:?}"
}

restore_sefaz() {
    [[ -f "$SEFAZ_DIR/metadata.json" ]] || return 0
    have gnome-extensions && gnome-extensions disable "$SEFAZ_UUID" >/dev/null 2>&1 || true
    rm -rf -- "${SEFAZ_DIR:?}"
    dconf reset -f /org/gnome/shell/extensions/monitor-sefaz/ 2>/dev/null || true
    ok "Monitor SEFAZ removido"
}

# Extensões instaladas com a sessão no ar só carregam após sair e entrar
# (no Wayland o Shell não reinicia sozinho).
report_session() {
    have gnome-extensions || return 0
    [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || return 0
    local u st pend=()
    for u in "$EXT_USER_THEME" "$EXT_UUID" "$SEFAZ_UUID"; do
        ext_installed "$u" || continue
        st="$(gnome-extensions info "$u" 2>/dev/null | sed -n 's/^ *\(State\|Estado\): *//p' | head -1 || true)"
        [[ "$st" == ACTIVE || "$st" == ENABLED ]] || pend+=("$u")
    done
    if [[ ${#pend[@]} -gt 0 ]]; then
        warn "saia e entre de novo na sessão para o GNOME carregar: ${pend[*]}"
    else
        ok "visual valendo nesta sessão"
    fi
}

# ----------------------------------------------------- restaurar ---
restore() {
    step "Restaurando o GNOME"
    local t name path bk any=0
    for t in "${DCONF_TREES[@]}"; do
        name="${t%%:*}"; path="${t#*:}"
        bk="$B1N_STATE_DIR/backup/dconf-$name.ini"
        [[ -e "$bk" ]] || continue
        dconf reset -f "$path"
        dconf load "$path" < "$bk"
        rm -f "$bk"; ok "$path"; any=1
    done
    restore_sefaz
    rm -rf "$EXT_DIR" "$WALL_DIR" "$STATE_LAYOUT"
    rmdir "$DATA/backgrounds" 2>/dev/null || true
    if [[ $any -eq 1 ]]; then ok "configurações do GNOME como antes (saia e entre para o Shell voltar ao padrão)"
    else log "nada salvo para restaurar"; fi
}

case "$ACTION" in
    apply)
        have dconf || die "dconf não encontrado (pacote dconf-cli)."
        have python3 || die "python3 não encontrado."
        dconf read /org/gnome/desktop/interface/gtk-theme >/dev/null 2>&1 \
            || die "o dconf não respondeu (sem sessão D-Bus?): rode dentro da sessão GNOME."
        mkdir -p "$B1N_STATE_DIR"
        backup_gnome
        install_assets
        apply_settings
        if [[ $LAYOUT == mac ]]; then apply_layout; fi
        if [[ $DO_SEFAZ -eq 1 ]]; then apply_sefaz; fi
        report_session
        ;;
    restore) restore ;;
esac
