#!/usr/bin/env bash
# ==========================================================================
# b1n dark — perfis visuais por aplicativo (fontes, cores e barra de título).
#
#   apply-app-profiles.sh              aplica nos apps instalados
#   apply-app-profiles.sh --restore    restaura os arquivos originais
#   apply-app-profiles.sh --only vscode,flameshot
#
# Perfis: vscode chrome flameshot wireshark dbeaver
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
    # "Usar barra de título e bordas do sistema" → moldura do Muffin (reta)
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
    ok "Flameshot: interface âmbar/grafite"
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
}

if [[ $ACTION == restore ]]; then
    restore_all
else
    step "Perfis visuais dos aplicativos"
    for p in "${ALL[@]}"; do want "$p" && "p_$p"; done
fi
exit 0
