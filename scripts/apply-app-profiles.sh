#!/usr/bin/env bash
# ==========================================================================
# b1n dark — perfis visuais por aplicativo (fontes, cores e barra de título).
#
#   apply-app-profiles.sh              aplica nos apps instalados
#   apply-app-profiles.sh --restore    restaura os arquivos originais
#   apply-app-profiles.sh --only vscode,flameshot
#
# Perfis: vscode chrome firefox flameshot wireshark dbeaver
#   chrome   Chrome e Chromium: tema GTK (b1n-dark), esquema de cores do
#            sistema e barra de abas na barra de título, em todos os perfis
#   firefox  tema do sistema (GTK b1n-dark), abas na barra de título,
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
    local f src rc=0; f="$(files_for vscode)"; f="${f#*|}"
    src="$(mktemp)"; cp "$ROOT/configs/apps/vscode-settings.json" "$src"; b1n_mono_sed "$src"; b1n_palette_sed "$src"
    "${PT[@]}" json-merge "$f" "$src" || rc=$?
    rm -f "$src"
    if [[ $rc -eq 0 ]]; then
        ok "VS Code: barra nativa, $B1N_MONO_FONT, paleta b1n"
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
    local sys=1 spec f n=0 frame=true
    [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]] && sys=2
    # Cinnamon: a moldura própria do Chrome tem cantos arredondados; com a
    # barra do sistema o Muffin desenha a mesma moldura reta das outras janelas
    [[ "$(b1n_desktop)" == cinnamon ]] && frame=false
    guard chrome
    while IFS= read -r spec; do
        f="${spec#*|}"
        "${PT[@]}" json-set "$f" extensions.theme.system_theme "$sys"
        "${PT[@]}" json-set "$f" browser.theme.color_scheme2 0
        "${PT[@]}" json-set "$f" browser.custom_chrome_frame "$frame"
        n=$((n + 1))
    done <<<"$files"
    ok "Chrome: tema $([[ $sys == 2 ]] && echo 'Qt' || echo 'GTK (b1n-dark)'), modo do sistema e $([[ $frame == true ]] && echo 'abas na barra de título' || echo 'moldura do Muffin') ($n perfil(is))"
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
    local d n=0 js tmpjs
    tmpjs="$(mktemp)"; cp "$ROOT/configs/apps/firefox-user.js" "$tmpjs"; js="$tmpjs"
    b1n_mono_sed "$tmpjs"
    if [[ "$(b1n_desktop)" == cinnamon ]]; then
        # Cinnamon: barra de título do sistema (moldura reta do Muffin)
        sed -i 's/"browser.tabs.inTitlebar", 1)/"browser.tabs.inTitlebar", 0)/' "$tmpjs"
    fi
    while IFS= read -r d; do
        _write_block "$d/user.js" "$FF_JS_BEGIN" "$FF_JS_END" "$js"
        write_block "$d/chrome/userChrome.css" "$ROOT/configs/apps/firefox-userChrome.css"
        b1n_palette_sed "$d/chrome/userChrome.css"
        # cores dentro dos ícones embutidos (data:, "#" escrito como %23)
        if [[ -n "${B1N_PALETTE_SED:-}" ]]; then
            sed -i -f <(sed -n '/^s\//s/#/%23/gp' "$B1N_PALETTE_SED") "$d/chrome/userChrome.css"
        fi
        n=$((n + 1))
    done <<<"$profiles"
    [[ -z "$tmpjs" ]] || rm -f "$tmpjs"
    ok "Firefox: tema do sistema, $([[ "$(b1n_desktop)" == cinnamon ]] && echo 'moldura do Muffin' || echo 'abas na barra de título'), Adwaita Sans/$B1N_MONO_FONT e cantos retos ($n perfil(is))"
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
    ok "Flameshot: interface branco-gelo/grafite, capturas em ${pics/#$HOME/\~}/Capturas"
    "${PT[@]}" ini-set "$f" General startupLaunch true
    flameshot_autostart
    flameshot_keys
    flameshot_portal
}

# ------------------------------------------------- Flameshot ao iniciar ---
# Mesmo arquivo que a opção "Iniciar com o sistema" do Flameshot cria; o
# atraso deixa a bandeja (AppIndicator) subir antes. Abre agora se não estiver
# rodando, para o Print Screen já funcionar nesta sessão.
FS_AUTOSTART="$CFG/autostart/Flameshot.desktop"
flameshot_autostart() {
    mkdir -p "$CFG/autostart"
    cat > "$FS_AUTOSTART" <<'EOF'
[Desktop Entry]
Name=Flameshot
Comment=Capturas de tela (b1n-dark)
Icon=org.flameshot.Flameshot
Exec=flameshot
Terminal=false
Type=Application
X-GNOME-Autostart-enabled=true
X-GNOME-Autostart-Delay=3
X-B1n-Dark=true
EOF
    if [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] && ! pgrep -u "$USER" -x flameshot >/dev/null 2>&1; then
        setsid -f flameshot >/dev/null 2>&1 < /dev/null || true
    fi
    ok "Flameshot abre junto com a sessão (~/.config/autostart/Flameshot.desktop)"
}

# GNOME no Wayland: o Flameshot captura pelo portal, que pede licença a cada
# Print se ela não estiver gravada. Grava a licença para o Flameshot (pelo
# id do app e pelo id vazio dos apps de fora do Flatpak).
FS_PORTAL="$B1N_STATE_DIR/flameshot-portal"
flameshot_portal() {
    [[ "$(b1n_desktop)" == gnome && "${XDG_SESSION_TYPE:-}" == wayland ]] || return 0
    have flatpak || { log "  Print Screen: sem o flatpak, o GNOME pode pedir licença a cada captura"; return 0; }
    local id
    for id in "" org.flameshot.Flameshot; do
        flatpak permission-set screenshot screenshot "$id" yes >/dev/null 2>&1 || true
    done
    mkdir -p "$B1N_STATE_DIR"; touch "$FS_PORTAL"
    ok "GNOME: captura de tela liberada para o Flameshot (sem pedir licença a cada Print)"
}

flameshot_autostart_restore() {
    if grep -qs '^X-B1n-Dark=true' "$FS_AUTOSTART"; then
        rm -f "${FS_AUTOSTART:?}"; ok "Flameshot não abre mais com a sessão"
    fi
    if [[ -f "$FS_PORTAL" ]] && have flatpak; then
        local id
        for id in "" org.flameshot.Flameshot; do
            flatpak permission-remove screenshot screenshot "$id" >/dev/null 2>&1 || true
        done
        rm -f "${FS_PORTAL:?}"
    fi
}

# ---------------------------------------------- Print Screen → Flameshot ---
# No GNOME, Print abre a captura do Shell. O perfil tira Print e Shift+Print
# do Shell e cria atalhos personalizados para o Flameshot (o mesmo caminho de
# Configurações → Teclado → Atalhos personalizados). Os valores anteriores
# ficam em $B1N_STATE_DIR/flameshot-keys.backup e o --restore os devolve.
FS_BACKUP="$B1N_STATE_DIR/flameshot-keys.backup"
FS_MK=/org/gnome/settings-daemon/plugins/media-keys
FS_SHELL=/org/gnome/shell/keybindings
# nome|tecla|comando
# No Wayland, o Flameshot aberto por um atalho do GNOME (sem terminal) não
# captura; o "script" dá a ele um terminal falso, como manda a documentação
# do Flameshot para o GNOME.
FS_BINDINGS=("b1n-flameshot-area|Print|script --command \"flameshot gui\" /dev/null"
             "b1n-flameshot-full|<Shift>Print|script --command \"flameshot full --clipboard\" /dev/null")

# Cinnamon: Print é da captura do próprio Cinnamon (media-keys). O perfil a
# passa para Ctrl+Shift+Print e cria atalhos personalizados do Cinnamon
# (custom-list + custom-keybindings, os mesmos de Configurações → Teclado →
# Atalhos personalizados). No X11 o "flameshot gui" roda direto.
FS_CBACKUP="$B1N_STATE_DIR/flameshot-keys-cinnamon.backup"
FS_CMK=/org/cinnamon/desktop/keybindings/media-keys
FS_CKB=/org/cinnamon/desktop/keybindings
FS_CBINDINGS=("b1n-flameshot-area|Print|flameshot gui"
              "b1n-flameshot-full|<Shift>Print|flameshot full --clipboard")

flameshot_keys_cinnamon() {
    mkdir -p "$B1N_STATE_DIR"
    local k b name key cmd list
    if [[ ! -f "$FS_CBACKUP" ]]; then
        : > "$FS_CBACKUP"
        for k in "$FS_CMK/screenshot" "$FS_CMK/area-screenshot" "$FS_CMK/area-screenshot-clip" "$FS_CKB/custom-list"; do
            printf '%s\t%s\n' "$k" "$(dconf read "$k" 2>/dev/null || true)" >> "$FS_CBACKUP"
        done
    fi
    # captura do Cinnamon (tela inteira) fica em Ctrl+Shift+Print
    dconf write "$FS_CMK/screenshot" "['<Control><Shift>Print']"
    dconf write "$FS_CMK/area-screenshot" "@as []"
    dconf write "$FS_CMK/area-screenshot-clip" "@as []"
    list="$(dconf read "$FS_CKB/custom-list" 2>/dev/null || true)"
    for b in "${FS_CBINDINGS[@]}"; do
        IFS='|' read -r name key cmd <<< "$b"
        local path="$FS_CKB/custom-keybindings/$name/"
        dconf write "${path}name" "'Flameshot ($key)'"
        dconf write "${path}binding" "['$key']"
        dconf write "${path}command" "'$cmd'"
        list="$(python3 - "$list" "$name" <<'PY'
import ast, sys
s = sys.argv[1].strip()
if s.startswith('@as'): s = s[3:].strip()
try: l = list(ast.literal_eval(s)) if s else []
except Exception: l = []
if sys.argv[2] not in l: l.append(sys.argv[2])
print('[' + ', '.join(repr(x) for x in l) + ']')
PY
)"
    done
    dconf write "$FS_CKB/custom-list" "$list"
    ok "Print Screen → Flameshot (selecionar área) · Shift+Print → tela inteira · Ctrl+Shift+Print → captura do Cinnamon"
}

flameshot_keys() {
    have dconf || return 0
    if [[ "$(b1n_desktop)" == cinnamon ]]; then flameshot_keys_cinnamon; return 0; fi
    dconf read /org/gnome/desktop/interface/gtk-theme >/dev/null 2>&1 || { log "  Print Screen: dconf indisponível (rode dentro do GNOME)"; return 0; }
    mkdir -p "$B1N_STATE_DIR"
    local k b name key cmd list
    if [[ ! -f "$FS_BACKUP" ]]; then
        : > "$FS_BACKUP"
        for k in "$FS_SHELL/show-screenshot-ui" "$FS_SHELL/screenshot" "$FS_MK/custom-keybindings"; do
            printf '%s\t%s\n' "$k" "$(dconf read "$k" 2>/dev/null || true)" >> "$FS_BACKUP"
        done
    fi
    dconf write "$FS_SHELL/show-screenshot-ui" "['<Ctrl><Shift>Print']"
    dconf write "$FS_SHELL/screenshot" "@as []"
    list="$(dconf read "$FS_MK/custom-keybindings" 2>/dev/null || true)"
    for b in "${FS_BINDINGS[@]}"; do
        IFS='|' read -r name key cmd <<< "$b"
        local path="$FS_MK/custom-keybindings/$name/"
        dconf write "${path}name" "'Flameshot ($key)'"
        dconf write "${path}binding" "'$key'"
        dconf write "${path}command" "'$cmd'"
        list="$(python3 - "$list" "$path" <<'PY'
import ast, sys
s = sys.argv[1].strip()
if s.startswith('@as'): s = s[3:].strip()
try: l = list(ast.literal_eval(s)) if s else []
except Exception: l = []
if sys.argv[2] not in l: l.append(sys.argv[2])
print('[' + ', '.join(repr(x) for x in l) + ']')
PY
)"
    done
    dconf write "$FS_MK/custom-keybindings" "$list"
    ok "Print Screen → Flameshot (selecionar área) · Shift+Print → tela inteira · Ctrl+Shift+Print → captura do GNOME"
}

flameshot_keys_restore() {
    have dconf || return 0
    [[ -f "$FS_BACKUP" || -f "$FS_CBACKUP" ]] || return 0
    local k v b f
    for b in "${FS_BINDINGS[@]}"; do dconf reset -f "$FS_MK/custom-keybindings/${b%%|*}/"; done
    for b in "${FS_CBINDINGS[@]}"; do dconf reset -f "$FS_CKB/custom-keybindings/${b%%|*}/"; done
    for f in "$FS_BACKUP" "$FS_CBACKUP"; do
        [[ -f "$f" ]] || continue
        while IFS=$'\t' read -r k v; do
            [[ -n "$k" ]] || continue
            if [[ -z "$v" ]]; then dconf reset "$k"; else dconf write "$k" "$v"; fi
        done < "$f"
        rm -f "$f"
    done
    ok "Print Screen devolvido à captura do sistema"
}

p_wireshark() {
    have wireshark || { log "  Wireshark não instalado"; return 0; }
    guard wireshark
    local f; f="$(files_for wireshark)"; f="${f#*|}"
    "${PT[@]}" kv-set "$f" gui.qt.font_name "$B1N_MONO_FONT,10,-1,5,50,0,0,0,0,0"
    ok "Wireshark: $B1N_MONO_FONT 10 nos painéis de pacotes"
}

p_dbeaver() {
    have dbeaver-ce || have dbeaver || { log "  DBeaver não instalado"; return 0; }
    guard dbeaver
    local f; f="$(files_for dbeaver)"; f="${f#*|}"
    "${PT[@]}" eq-set "$f" org.eclipse.jface.textfont "1|$B1N_MONO_FONT|10.0|0|GTK|1|;"
    ok "DBeaver: $B1N_MONO_FONT 10 no editor SQL"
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
    want flameshot && flameshot_autostart_restore
    if want firefox; then firefox_restore; fi
}

if [[ $ACTION == restore ]]; then
    restore_all
else
    step "Perfis visuais dos aplicativos"
    for p in "${ALL[@]}"; do want "$p" && "p_$p"; done
fi
exit 0
