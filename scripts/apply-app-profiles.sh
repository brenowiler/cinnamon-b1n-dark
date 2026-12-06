#!/usr/bin/env bash
# ==========================================================================
# b1n dark — perfis visuais por aplicativo (fontes, cores e barra de título).
#
#   apply-app-profiles.sh              aplica nos apps instalados
#   apply-app-profiles.sh --restore    restaura os arquivos originais
#   apply-app-profiles.sh --only vscode,flameshot
#
# Perfis: vscode chrome flameshot (inclui Print Screen) wireshark dbeaver
# Cada arquivo é salvo uma única vez antes da 1ª alteração (uninstall restaura).
# Rode como seu usuário. Reexecute depois de instalar novos apps.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ROOT="$B1N_PROJECT_ROOT"
PT=(python3 "$ROOT/scripts/lib/profile_tools.py")
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
ALL=(vscode chrome flameshot wireshark dbeaver)
ACTION=apply
ONLY=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --restore) ACTION=restore ;;
        --only)    ONLY=",${2:?},"; shift ;;
        -h|--help) sed -n '3,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
have python3 || die "python3 é necessário para os perfis de aplicativos."

want() { [[ -z "$ONLY" || "$ONLY" == *",$1,"* ]]; }
flatpak_has() { have flatpak && flatpak info "$1" >/dev/null 2>&1; }

# Arquivos tocados por perfil (nome-do-backup|caminho)
files_for() {
    case "$1" in
        vscode)    echo "profile-vscode|$CFG/Code/User/settings.json" ;;
        chrome)    echo "profile-chrome|$CFG/google-chrome/Default/Preferences" ;;
        flameshot) echo "profile-flameshot|$CFG/flameshot/flameshot.ini" ;;
        wireshark) echo "profile-wireshark|$CFG/wireshark/preferences" ;;
        dbeaver)
            local ws="$HOME/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings"
            echo "profile-dbeaver|$ws/org.eclipse.ui.workbench.prefs" ;;
    esac
}

guard() { # guard PERFIL — faz o backup único de cada arquivo do perfil
    local spec
    while IFS= read -r spec; do backup_once "${spec#*|}" "${spec%%|*}"; done < <(files_for "$1")
}

p_vscode() {
    have code || { log "  VS Code não instalado"; return 0; }
    guard vscode
    local f; f="$(files_for vscode)"; f="${f#*|}"
    if "${PT[@]}" json-merge "$f" "$ROOT/configs/apps/vscode-settings.json"; then
        ok "VS Code: barra nativa, JetBrains Mono, paleta b1n"
    else
        warn "VS Code: settings.json não pôde ser lido com segurança; veja docs/app-overrides.md"
    fi
}

p_chrome() {
    have google-chrome-stable || { log "  Google Chrome não instalado"; return 0; }
    local f; f="$(files_for chrome)"; f="${f#*|}"
    if [[ ! -f "$f" ]]; then
        log "  Chrome ainda não foi aberto; rode este perfil depois do 1º uso"; return 0
    fi
    if pgrep -x chrome >/dev/null 2>&1; then
        warn "Chrome está aberto; feche-o e rode: scripts/apply-app-profiles.sh --only chrome"; return 0
    fi
    guard chrome
    # "Usar barra de título e bordas do sistema" → moldura do KWin (reta)
    "${PT[@]}" json-set "$f" browser.custom_chrome_frame false
    ok "Chrome: barra de título e bordas do sistema"
}

p_flameshot() {
    have flameshot || { log "  Flameshot não instalado"; return 0; }
    guard flameshot
    local f; f="$(files_for flameshot)"; f="${f#*|}"
    local kv
    while IFS= read -r kv; do
        [[ -z "$kv" || "$kv" == \#* ]] && continue
        "${PT[@]}" ini-set "$f" General "${kv%%=*}" "${kv#*=}"
    done < "$ROOT/configs/apps/flameshot.ini"
    # capturas em ~/Imagens/Capturas (pasta de imagens do idioma do sistema)
    local pics
    pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
    [[ -n "$pics" && "$pics" != "$HOME" ]] || pics="$HOME/Pictures"
    mkdir -p "$pics/Capturas"
    "${PT[@]}" ini-set "$f" General savePath "$pics/Capturas"
    ok "Flameshot: interface âmbar/grafite, capturas em ${pics/#$HOME/\~}/Capturas"
    flameshot_keys
}

# ---------------------------------------------- Print Screen → Flameshot ---
# (No KDE Plasma esse esquema não existe: a etapa é pulada sem alterar nada.)
# No Cinnamon, Print fica com o capturador próprio (media-keys). O perfil libera
# essas teclas e cria atalhos personalizados para o Flameshot. Os valores
# originais ficam em $B1N_STATE_DIR/flameshot-keys.backup (restore desfaz).
FS_MEDIA=org.cinnamon.desktop.keybindings.media-keys
FS_KB=org.cinnamon.desktop.keybindings
FS_CUSTOM=org.cinnamon.desktop.keybindings.custom-keybinding
FS_PATH=/org/cinnamon/desktop/keybindings/custom-keybindings
FS_BACKUP="$B1N_STATE_DIR/flameshot-keys.backup"
# nome|comando|tecla
FS_BINDINGS=(
    "b1n-flameshot-gui|flameshot gui|Print"
    "b1n-flameshot-full|flameshot full --clipboard|<Shift>Print"
)

fs_schema_ok() { gsettings list-keys "$FS_MEDIA" >/dev/null 2>&1 && gsettings list-keys "$FS_KB" >/dev/null 2>&1; }

# custom-list com nomes acrescentados/removidos (python: lida com "@as []")
fs_list_edit() { # fs_list_edit add|del NOME...
    local cur
    cur="$(gsettings get "$FS_KB" custom-list)"
    python3 - "$cur" "$@" <<'PY'
import ast, sys
cur, op, names = sys.argv[1], sys.argv[2], sys.argv[3:]
lst = ast.literal_eval(cur.replace("@as ", "", 1))
for n in names:
    if op == "add" and n not in lst:
        lst.append(n)
    elif op == "del":
        lst = [x for x in lst if x != n]
print("[" + ", ".join("'%s'" % x for x in lst) + "]")
PY
}

flameshot_keys() {
    have gsettings || return 0
    if ! fs_schema_ok; then log "  Print Screen: no KDE, associe o Flameshot em Configurações do Sistema → Atalhos"; return 0; fi
    mkdir -p "$B1N_STATE_DIR"
    if [[ ! -f "$FS_BACKUP" ]]; then
        local k
        for k in screenshot area-screenshot; do
            gsettings list-keys "$FS_MEDIA" | grep -qx "$k" && \
                printf '%s\t%s\n' "$k" "$(gsettings get "$FS_MEDIA" "$k")" >> "$FS_BACKUP"
        done
        [[ -f "$FS_BACKUP" ]] || : > "$FS_BACKUP"
    fi
    # libera Print e Shift+Print do capturador do Cinnamon
    gsettings set "$FS_MEDIA" screenshot "[]"
    gsettings list-keys "$FS_MEDIA" | grep -qx area-screenshot && gsettings set "$FS_MEDIA" area-screenshot "[]"
    local b name cmd key names=()
    for b in "${FS_BINDINGS[@]}"; do
        IFS='|' read -r name cmd key <<< "$b"
        gsettings set "$FS_CUSTOM:$FS_PATH/$name/" name "Flameshot (${cmd#flameshot })"
        gsettings set "$FS_CUSTOM:$FS_PATH/$name/" command "$cmd"
        gsettings set "$FS_CUSTOM:$FS_PATH/$name/" binding "['$key']"
        names+=("$name")
    done
    gsettings set "$FS_KB" custom-list "$(fs_list_edit add "${names[@]}")"
    ok "Print Screen → Flameshot (selecionar área) · Shift+Print → tela inteira"
}

flameshot_keys_restore() {
    have gsettings && fs_schema_ok || return 0
    local b name names=()
    for b in "${FS_BINDINGS[@]}"; do
        name="${b%%|*}"; names+=("$name")
        gsettings reset-recursively "$FS_CUSTOM:$FS_PATH/$name/" 2>/dev/null || true
    done
    local rest
    rest="$(fs_list_edit del "${names[@]}")"
    if [[ "$rest" == "@as []" || "$rest" == "[]" ]]; then
        gsettings reset "$FS_KB" custom-list      # lista vazia: volta ao padrão, sem gravar
    else
        gsettings set "$FS_KB" custom-list "$rest"
    fi
    if [[ -f "$FS_BACKUP" ]]; then
        local k v
        while IFS=$'\t' read -r k v; do
            [[ -n "$k" ]] && gsettings set "$FS_MEDIA" "$k" "$v"
        done < "$FS_BACKUP"
        rm -f "$FS_BACKUP"
        ok "Print Screen devolvido ao capturador do Cinnamon"
    fi
}

p_wireshark() {
    have wireshark || { log "  Wireshark não instalado"; return 0; }
    guard wireshark
    local f; f="$(files_for wireshark)"; f="${f#*|}"
    "${PT[@]}" kv-set "$f" gui.qt.font_name "JetBrains Mono,10,-1,5,50,0,0,0,0,0"
    ok "Wireshark: JetBrains Mono 10 nos painéis de pacotes"
}

p_dbeaver() {
    have dbeaver-ce || have dbeaver || { log "  DBeaver não instalado"; return 0; }
    guard dbeaver
    local f; f="$(files_for dbeaver)"; f="${f#*|}"
    "${PT[@]}" eq-set "$f" org.eclipse.jface.textfont "1|JetBrains Mono|10.0|0|GTK|1|;"
    ok "DBeaver: JetBrains Mono 10 no editor SQL"
}

restore_all() {
    step "Restaurando perfis de aplicativos"
    local p spec
    for p in "${ALL[@]}"; do
        want "$p" || continue
        while IFS= read -r spec; do
            if restore_backup "${spec#*|}" "${spec%%|*}"; then ok "$p restaurado"; fi
        done < <(files_for "$p")
    done
    want flameshot && flameshot_keys_restore
}

if [[ $ACTION == restore ]]; then
    restore_all
else
    step "Perfis visuais dos aplicativos"
    for p in "${ALL[@]}"; do want "$p" && "p_$p"; done
fi
exit 0
