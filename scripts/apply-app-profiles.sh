#!/usr/bin/env bash
# ==========================================================================
# b1n dark — perfis visuais por aplicativo (fontes, cores e barra de título).
#
#   apply-app-profiles.sh              aplica nos apps instalados
#   apply-app-profiles.sh --restore    restaura os arquivos originais
#   apply-app-profiles.sh --only vscode,flameshot
#
# Perfis: vscode chrome firefox flameshot wireshark dbeaver
#   chrome   Chrome e Chromium: tema Qt (cores do esquema B1nDark do Plasma),
#            esquema de cores do sistema e moldura do KWin, em todos os perfis
#   firefox  tema do sistema (GTK b1n-dark), barra do KWin, diálogos do KDE,
#            fontes b1n e userChrome com cantos retos, em todos os perfis
#            (cria o perfil padrão se o Firefox nunca foi aberto)
# Cada arquivo é salvo uma única vez antes da 1ª alteração (uninstall restaura).
# Rode como seu usuário. Reexecute depois de instalar novos apps.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ROOT="$B1N_PROJECT_ROOT"
PT=(python3 "$ROOT/scripts/lib/profile_tools.py")
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
ALL=(vscode chrome firefox flameshot wireshark dbeaver)
ACTION=apply
B1N_ARGS=("$@")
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
b1n_log_start app-profiles "${B1N_ARGS[@]}"
have python3 || die "python3 é necessário para os perfis de aplicativos."

want() { [[ -z "$ONLY" || "$ONLY" == *",$1,"* ]]; }
flatpak_has() { have flatpak && flatpak info "$1" >/dev/null 2>&1; }

# Arquivos tocados por perfil (nome-do-backup|caminho)
files_for() {
    case "$1" in
        vscode)    echo "profile-vscode|$CFG/Code/User/settings.json" ;;
        chrome)
            local pf n
            for pf in "$CFG"/google-chrome/*/Preferences "$CFG"/chromium/*/Preferences; do
                [[ -f "$pf" ]] || continue
                n="${pf#"$CFG"/}"; n="${n%/Preferences}"; n="${n//[^A-Za-z0-9]/-}"
                if [[ "$n" == google-chrome-Default ]]; then n=""; else n="-$n"; fi
                echo "profile-chrome$n|$pf"
            done ;;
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

chrome_running() { pgrep -x chrome >/dev/null 2>&1 || pgrep -x chromium >/dev/null 2>&1; }

p_chrome() {
    if ! have google-chrome-stable && ! have chromium; then log "  Chrome/Chromium não instalado"; return 0; fi
    local files; files="$(files_for chrome)"
    if [[ -z "$files" ]]; then
        log "  Chrome ainda não foi aberto: o perfil novo já nasce com o tema (etapa browsers da instalação)"
        return 0
    fi
    if chrome_running; then
        warn "Chrome está aberto; feche-o e rode: scripts/apply-app-profiles.sh --only chrome"; return 0
    fi
    # 2 = Qt (cores do Plasma) no KDE; 1 = GTK nos demais desktops
    local sys=1 spec f n=0
    [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]] && sys=2
    guard chrome
    while IFS= read -r spec; do
        f="${spec#*|}"
        "${PT[@]}" json-set "$f" extensions.theme.system_theme "$sys"
        "${PT[@]}" json-set "$f" browser.theme.color_scheme2 0
        "${PT[@]}" json-set "$f" browser.custom_chrome_frame false
        n=$((n + 1))
    done <<<"$files"
    ok "Chrome: tema $([[ $sys == 2 ]] && echo 'Qt (cores B1nDark)' || echo GTK), modo do sistema e moldura do KWin ($n perfil(is))"
}

# ------------------------------------------------------------- Firefox ---
FF_JS_BEGIN="// >>> b1n-dark (gerenciado por b1n dark) >>>"
FF_JS_END="// <<< b1n-dark <<<"
firefox_bin() {
    local b
    for b in firefox-esr firefox; do have "$b" && { echo "$b"; return 0; }; done
    return 1
}
firefox_running() { pgrep -x firefox-esr >/dev/null 2>&1 || pgrep -x firefox >/dev/null 2>&1 || pgrep -x firefox-bin >/dev/null 2>&1; }
firefox_roots() {
    printf '%s\n' "$HOME/.mozilla/firefox" "$CFG/mozilla/firefox" \
        "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox" \
        "$HOME/.var/app/org.mozilla.firefox/config/mozilla/firefox"
}
firefox_profiles() { # um diretório de perfil por linha (lidos do profiles.ini)
    local root ini line rel=1 path=""
    while IFS= read -r root; do
        ini="$root/profiles.ini"
        [[ -f "$ini" ]] || continue
        while IFS= read -r line || [[ -n "$line" ]]; do
            case "$line" in
                \[*) path=""; rel=1 ;;
                IsRelative=*) rel="${line#IsRelative=}" ;;
                Path=*) path="${line#Path=}" ;;
            esac
            if [[ -n "$path" && "$line" == Path=* ]]; then
                if [[ "$rel" == 1 ]]; then echo "$root/$path"; else echo "$path"; fi
            fi
        done < "$ini"
    done < <(firefox_roots) | sort -u | while IFS= read -r d; do [[ -d "$d" ]] && echo "$d"; done
}
firefox_keys() { sed -n 's/^user_pref("\([^"]*\)".*/\1/p' "$ROOT/configs/apps/firefox-user.js"; }

p_firefox() {
    local bin
    if ! bin="$(firefox_bin)" && ! flatpak_has org.mozilla.firefox; then log "  Firefox não instalado"; return 0; fi
    local profiles; profiles="$(firefox_profiles)"
    if [[ -z "$profiles" && -n "${bin:-}" ]] && ! firefox_running; then
        # nunca aberto: cria o perfil padrão (abre e fecha sozinho, sem janela)
        log "  criando o perfil padrão do Firefox"
        timeout 40 "$bin" --headless --screenshot "$(mktemp -u /tmp/b1n-ff-XXXXXX.png)" about:blank >/dev/null 2>&1 || true
        rm -f /tmp/b1n-ff-*.png
        profiles="$(firefox_profiles)"
    fi
    if [[ -z "$profiles" ]]; then
        log "  nenhum perfil do Firefox; as políticas do sistema (etapa browsers) já valem para o perfil novo"
        return 0
    fi
    local d n=0
    while IFS= read -r d; do
        _write_block "$d/user.js" "$FF_JS_BEGIN" "$FF_JS_END" "$ROOT/configs/apps/firefox-user.js"
        write_block "$d/chrome/userChrome.css" "$ROOT/configs/apps/firefox-userChrome.css"
        n=$((n + 1))
    done <<<"$profiles"
    ok "Firefox: tema do sistema, barra do KWin, diálogos do KDE, IBM Plex/JetBrains Mono e cantos retos ($n perfil(is))"
    if firefox_running; then log "  o Firefox está aberto: vale ao reiniciá-lo"; fi
}

firefox_restore() {
    local d keys k changed=0
    keys="$(firefox_keys)"
    while IFS= read -r d; do
        [[ -n "$d" ]] || continue
        if grep -qsF "$FF_JS_BEGIN" "$d/user.js"; then
            strip_block "$d/user.js" "$FF_JS_BEGIN" "$FF_JS_END"; changed=1
            # os valores ficam gravados no prefs.js: tira só as chaves do b1n
            if [[ -f "$d/prefs.js" ]] && ! firefox_running; then
                while IFS= read -r k; do
                    sed -i "/^user_pref(\"${k//./\\.}\",/d" "$d/prefs.js"
                done <<<"$keys"
            fi
        fi
        if grep -qsF "$B1N_MARK_BEGIN" "$d/chrome/userChrome.css"; then
            strip_block "$d/chrome/userChrome.css"; changed=1
            rmdir "$d/chrome" 2>/dev/null || true
        fi
    done < <(firefox_profiles)
    if [[ $changed -eq 1 ]]; then
        ok "Firefox restaurado"
        firefox_running && warn "o Firefox está aberto: feche-o e rode --restore de novo para limpar o prefs.js"
    fi
    return 0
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
    if want firefox; then firefox_restore; fi
}

if [[ $ACTION == restore ]]; then
    restore_all
else
    step "Perfis visuais dos aplicativos"
    for p in "${ALL[@]}"; do want "$p" && "p_$p"; done
fi
exit 0
