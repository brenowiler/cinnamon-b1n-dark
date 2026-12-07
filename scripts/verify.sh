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

xq() { xfconf-query -c "$1" -p "$2" 2>/dev/null; }
installed_env() { grep -s "^$1=" "$B1N_STATE_DIR/install.env" | cut -d= -f2-; }
fix_theme="rode: scripts/install.sh"
fix_xfce="rode: scripts/apply-xfce.sh"

# ---------------------------------------------------------------- sessão ---
section "Sessão"
xv="$(timeout 5 xfce4-session --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1)"
if [[ -z "$xv" ]]; then r_fail "Xfce" "xfce4-session não encontrado (sudo apt install task-xfce-desktop)"
elif [[ "${xv%%.*}" -ge 4 && "$(cut -d. -f2 <<<"$xv")" -ge 18 ]]; then r_ok "Xfce" "$xv"
else r_warn "Xfce" "$xv (o tema foi feito para o Xfce 4.18/4.20)"; fi
if [[ "${XDG_CURRENT_DESKTOP:-}" == *XFCE* ]]; then r_ok "sessão" "${XDG_SESSION_TYPE:-x11} · ${XDG_CURRENT_DESKTOP}"
else r_warn "sessão" "fora do Xfce (${XDG_CURRENT_DESKTOP:-?}): rode o --check dentro dele"; fi
XFCONF_OK=0
if have xfconf-query && xfconf-query -c xsettings -l >/dev/null 2>&1; then r_ok "xfconf" "respondendo"; XFCONF_OK=1
else r_fail "xfconf" "não respondeu (rode dentro da sessão Xfce; pacote xfconf)"; fi
if [[ -f "$B1N_STATE_DIR/install.env" ]]; then r_ok "instalação registrada" "$(installed_env B1N_INSTALLED_AT)"
    case "$(installed_env B1N_ICONS)" in
        kora*) [[ "$(installed_env B1N_ICON_THEME)" == b1n-Kora* ]] \
                   || r_fail "ícones Kora" "não baixaram (ficou $(installed_env B1N_ICON_THEME)) · rode: scripts/install.sh --icons kora" ;;
    esac
else r_fail "instalação registrada" "install.env ausente: a instalação não chegou ao fim ($fix_theme)"; fi

# ------------------------------------------------------------ tema Xfce ---
section "Tema do Xfce"
if [[ $XFCONF_OK -eq 1 ]]; then
    v="$(xq xsettings /Net/ThemeName)"
    [[ "$v" == b1n-dark ]] && r_ok "tema GTK (xsettings)" "$v" || r_fail "tema GTK (xsettings)" "atual: ${v:-padrão} · $fix_xfce"
    v="$(xq xfwm4 /general/theme)"
    [[ "$v" == b1n-dark ]] && r_ok "janelas (xfwm4)" "$v" || r_fail "janelas (xfwm4)" "atual: ${v:-Default} · $fix_xfce"
    [[ -f "$HOME/.themes/b1n-dark/xfwm4/themerc" ]] && r_ok "arquivos do xfwm4" "" || r_fail "arquivos do xfwm4" "ausentes · $fix_theme"
    v="$(xq xsettings /Gtk/FontName)"
    [[ "$v" == "IBM Plex Sans"* ]] && r_ok "fonte da interface" "$v" || r_fail "fonte da interface" "atual: ${v:-padrão} · $fix_xfce"
    v="$(xq xsettings /Net/IconThemeName)"
    want="$(installed_env B1N_ICON_THEME)"
    case "$v" in
        "") r_fail "ícones" "padrão do sistema · $fix_theme" ;;
        "$want") r_ok "ícones" "$v" ;;
        b1n-*|Papirus*|kora*) if [[ -n "$want" ]]; then r_fail "ícones" "atual: $v, instalado: $want · $fix_xfce"
                              else r_ok "ícones" "$v"; fi ;;
        *) r_warn "ícones" "$v (não é um tema b1n)" ;;
    esac
    [[ -n "$v" && ! -f "$DATA/icons/$v/index.theme" && ! -f "/usr/share/icons/$v/index.theme" ]] \
        && r_fail "tema de ícones instalado" "$v não encontrado"
    v="$(xq xfce4-terminal /font-name)"
    [[ "$v" == "JetBrains Mono"* ]] && r_ok "terminal" "$v · paleta b1n" || r_warn "terminal" "fonte atual: ${v:-padrão}"
    v="$(xq xfce4-notifyd /theme)"
    [[ "$v" == b1n-dark ]] && r_ok "notificações" "$v" || r_warn "notificações" "tema atual: ${v:-Default}"
    layout="$(installed_env B1N_LAYOUT)"
    if [[ "$layout" == mac || -f "$B1N_STATE_DIR/xfce-layout/applied" ]]; then
        pos="$(xq xfce4-panel /panels/panel-2/position)"
        if [[ -f "$B1N_STATE_DIR/xfce-layout/applied" && "$(xq xfce4-panel /panels/panel-1/position)" == "p=0;"* && "$pos" == "p=10;"* ]]; then
            if xfconf-query -c xfce4-panel -lv 2>/dev/null | grep -q ' docklike$'; then r_ok "layout macOS" "barra suspensa no topo + dock (docklike)"
            else r_warn "layout macOS" "barra no topo + dock sem docklike (sudo apt install xfce4-docklike-plugin; depois $fix_xfce)"; fi
            if xfconf-query -c xfce4-panel -lv 2>/dev/null | grep -q ' genmon$'; then r_ok "indicadores da barra" "CPU, RAM, temperatura e bateria"
            else r_warn "indicadores da barra" "sem CPU/RAM em texto (sudo apt install xfce4-genmon-plugin; depois $fix_xfce)"; fi
            [[ "$(xq xfwm4 /general/margin_top)" -gt 0 ]] 2>/dev/null && r_ok "janelas maximizadas" "abaixo da barra suspensa" \
                || r_warn "janelas maximizadas" "podem ficar sob a barra · $fix_xfce"
        else
            r_fail "layout macOS" "não aplicado · rode dentro da sessão: scripts/apply-xfce.sh"
        fi
        pgrep -u "$EUID" -x xfce4-panel >/dev/null 2>&1 && r_ok "painel em execução" "" \
            || r_warn "painel em execução" "xfce4-panel parado: rode 'xfce4-panel &'"
    else
        r_na "layout macOS" "painéis mantidos (--layout keep)"
    fi
    if xfconf-query -c xfce4-desktop -lv 2>/dev/null | grep -q 'backgrounds/b1n-dark/'; then r_ok "papel de parede" "mapa tático"
    else r_warn "papel de parede" "não é o mapa tático (opção --no-wallpaper ou alterado depois)"; fi
    pm=/xfce4-power-manager
    if [[ "$(xq xfce4-power-manager $pm/inactivity-on-ac)" == 14 && "$(xq xfce4-power-manager $pm/dpms-enabled)" == false \
          && "$(xq xfce4-power-manager $pm/lid-action-on-battery)" == 0 ]]; then
        r_ok "energia (sessão)" "sem suspensão por inatividade, tela sempre acesa"
    else
        r_warn "energia (sessão)" "suspensão/tela no padrão do Xfce · $fix_xfce"
    fi
else
    r_na "tema do Xfce" "xfconf indisponível nesta sessão"
fi
if grep -qs '^HandleLidSwitch=ignore' /etc/systemd/logind.conf.d/90-b1n-lid.conf; then
    r_ok "tampa do notebook" "fechar não suspende nem desliga (logind)"
else
    r_warn "tampa do notebook" "padrão do sistema (suspende) · sudo scripts/setup-apps.sh --only power --no-upgrade"
fi
if grep -qs 'Option "Tapping" "on"' /etc/X11/xorg.conf.d/40-b1n-touchpad.conf; then
    r_ok "touchpad" "tocar clica (Xorg)"
else
    r_warn "touchpad" "toque desligado no login/novas sessões · sudo scripts/setup-apps.sh --only input --no-upgrade"
fi
if have xinput && [[ -n "${DISPLAY:-}" ]]; then
    tp_off=0
    while IFS= read -r id; do
        if xinput list-props "$id" 2>/dev/null | grep -qE 'libinput Tapping Enabled \([0-9]+\):[[:space:]]+0$'; then tp_off=1; fi
    done < <(xinput list --id-only 2>/dev/null)
    if [[ $tp_off -eq 1 ]]; then r_warn "touchpad nesta sessão" "toque desligado · $fix_xfce"; fi
fi
grep -qs 'QT_QPA_PLATFORMTHEME=qt5ct' "$HOME/.xsessionrc" && r_ok "apps Qt" "qt5ct/qt6ct pelo ~/.xsessionrc" \
    || r_fail "apps Qt" "bloco do ~/.xsessionrc ausente · $fix_theme"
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
grep -qi "IBM Plex Sans" <<<"$fonts" && r_ok "IBM Plex Sans" "" || r_fail "IBM Plex Sans" "sudo apt install fonts-ibm-plex"
grep -qi "JetBrains Mono" <<<"$fonts" && r_ok "JetBrains Mono" "" || r_fail "JetBrains Mono" "sudo apt install fonts-jetbrains-mono"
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
        && r_ok "Chrome: perfis novos" "tema GTK + moldura do sistema" \
        || r_warn "Chrome: perfis novos" "sem initial_preferences · sudo scripts/setup-apps.sh --only browsers --no-upgrade"
    n=0 m=0
    for f in "$CFG"/google-chrome/*/Preferences; do
        [[ -f "$f" ]] || continue
        n=$((n + 1))
        grep -q '"system_theme":1' "$f" && grep -q '"custom_chrome_frame":false' "$f" && m=$((m + 1))
    done
    if [[ $n -eq 0 ]]; then r_na "Chrome: perfis" "nunca aberto (o perfil novo já nasce com o tema)"
    elif [[ $m -eq $n ]]; then r_ok "Chrome: perfis" "$m de $n com tema GTK e moldura do sistema"
    else r_warn "Chrome: perfis" "$m de $n · feche o Chrome e rode scripts/apply-app-profiles.sh --only chrome"; fi
else
    r_na "Google Chrome" "não instalado"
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
