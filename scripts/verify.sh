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
KRC="$(command -v kreadconfig6 || command -v kreadconfig5 || true)"
N_OK=0 N_WARN=0 N_FAIL=0

r_ok()   { printf '  %sOK%s     %s %s\n' "$_c_green" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_OK=$((N_OK + 1)); }
r_warn() { printf '  %sAVISO%s  %s %s\n' "$_c_amber" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_WARN=$((N_WARN + 1)); }
r_fail() { printf '  %sFALHA%s  %s %s\n' "$_c_red" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; N_FAIL=$((N_FAIL + 1)); }
r_na()   { printf '  %s--%s     %s %s\n' "$_c_dim" "$_c_off" "$(b1n_pad "$1" 30)" "${2:-}"; }
section(){ printf '\n%s%s%s\n' "$_c_bold" "$1" "$_c_off"; }

kread() { # arquivo grupo chave
    [[ -n "$KRC" ]] || return 1
    "$KRC" --file "$1" --group "$2" --key "$3" 2>/dev/null
}
installed_env() { grep -s "^$1=" "$B1N_STATE_DIR/install.env" | cut -d= -f2-; }
fix_theme="rode: scripts/install.sh"
fix_plasma="rode: scripts/apply-plasma.sh"

# ---------------------------------------------------------------- sessão ---
section "Sessão"
pv="$(timeout 5 plasmashell --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | head -1)"
if [[ -z "$pv" ]]; then r_fail "KDE Plasma" "plasmashell não encontrado"
elif [[ "${pv%%.*}" -ge 6 ]]; then r_ok "KDE Plasma" "$pv"
else r_warn "KDE Plasma" "$pv (o tema foi feito para o Plasma 6)"; fi
if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]]; then r_ok "sessão" "${XDG_SESSION_TYPE:-?} · ${XDG_CURRENT_DESKTOP}"
else r_warn "sessão" "fora do Plasma (${XDG_CURRENT_DESKTOP:-?}): rode o --check dentro dele"; fi
if [[ -n "$KRC" ]]; then r_ok "kreadconfig" "$KRC"
else r_fail "kreadconfig6" "ausente: sudo apt install libkf6config-bin"; fi
if [[ -f "$B1N_STATE_DIR/install.env" ]]; then r_ok "instalação registrada" "$(installed_env B1N_INSTALLED_AT)"
else r_fail "instalação registrada" "install.env ausente: a instalação não chegou ao fim ($fix_theme)"; fi

# ------------------------------------------------------------- tema KDE ---
section "Tema do KDE Plasma"
v="$(kread kdeglobals General ColorScheme)"
[[ "$v" == B1nDark ]] && r_ok "esquema de cores" "$v" || r_fail "esquema de cores" "atual: ${v:-padrão} · $fix_plasma"
v="$(kread plasmarc Theme name)"
[[ "$v" == b1n-dark ]] && r_ok "Plasma Style" "$v" || r_fail "Plasma Style" "atual: ${v:-padrão} · $fix_plasma"
[[ -f "$DATA/plasma/desktoptheme/b1n-dark/metadata.json" ]] && r_ok "arquivos do Plasma Style" "" \
    || r_fail "arquivos do Plasma Style" "ausentes · $fix_plasma"
v="$(kread kwinrc org.kde.kdecoration2 theme)"
[[ "$v" == __aurorae__svg__b1n-dark ]] && r_ok "decoração de janelas" "Aurorae b1n-dark" \
    || r_fail "decoração de janelas" "atual: ${v:-Breeze} · $fix_plasma"
[[ -f "$DATA/aurorae/themes/b1n-dark/metadata.desktop" ]] && r_ok "arquivos da decoração" "" \
    || r_fail "arquivos da decoração" "ausentes · $fix_plasma"
v="$(kread kdeglobals General font)"
[[ "$v" == "IBM Plex Sans,"* ]] && r_ok "fonte da interface" "IBM Plex Sans" || r_fail "fonte da interface" "atual: ${v:-padrão}"
v="$(kread kdeglobals Icons Theme)"
case "$v" in
    b1n-*|Papirus*) r_ok "ícones" "$v" ;;
    "") r_fail "ícones" "padrão do sistema · $fix_theme" ;;
    *) r_warn "ícones" "$v (não é um tema b1n)" ;;
esac
[[ -n "$v" && ! -f "$DATA/icons/$v/index.theme" && ! -f "/usr/share/icons/$v/index.theme" ]] \
    && r_fail "tema de ícones instalado" "$v não encontrado"
v="$(kread konsolerc "Desktop Entry" DefaultProfile)"
[[ "$v" == b1n.profile ]] && r_ok "Konsole" "perfil b1n" || r_warn "Konsole" "perfil atual: ${v:-padrão}"
APPLETS="$CFG/plasma-org.kde.plasma.desktop-appletsrc"
layout="$(installed_env B1N_LAYOUT)"
if [[ "$layout" == mac || -f "$B1N_STATE_DIR/plasma-layout/applied" ]]; then
    if [[ -f "$B1N_STATE_DIR/plasma-layout/applied" ]] && grep -qs 'org.kde.plasma.icontasks' "$APPLETS"; then
        r_ok "layout macOS" "barra no topo + dock"
    else
        r_fail "layout macOS" "não aplicado · rode dentro da sessão: scripts/apply-plasma.sh"
    fi
else
    r_na "layout macOS" "painéis mantidos (--layout keep)"
fi
if grep -qs 'wallpapers/b1n-dark' "$APPLETS"; then r_ok "papel de parede" "mapa tático"
else r_warn "papel de parede" "não é o mapa tático (opção --no-wallpaper ou alterado depois)"; fi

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
        || r_warn "GSettings (GTK 4, portal)" "atual: ${v:-?} (o KDE pode ter regravado; $fix_theme)"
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
        && r_ok "Chrome: perfis novos" "tema Qt + moldura do KWin" \
        || r_warn "Chrome: perfis novos" "sem initial_preferences · sudo scripts/setup-apps.sh --only browsers --no-upgrade"
    n=0 m=0
    for f in "$CFG"/google-chrome/*/Preferences; do
        [[ -f "$f" ]] || continue
        n=$((n + 1))
        grep -q '"system_theme":2' "$f" && grep -q '"custom_chrome_frame":false' "$f" && m=$((m + 1))
    done
    if [[ $n -eq 0 ]]; then r_na "Chrome: perfis" "nunca aberto (o perfil novo já nasce com o tema)"
    elif [[ $m -eq $n ]]; then r_ok "Chrome: perfis" "$m de $n com tema Qt e moldura do KWin"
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
