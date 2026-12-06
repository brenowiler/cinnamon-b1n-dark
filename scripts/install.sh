#!/usr/bin/env bash
# ==========================================================================
# b1n dark — instalador idempotente do tema para Cinnamon (Debian).
#
# Uso: scripts/install.sh [opções]
#
#   --user          instala o tema em ~/.themes (padrão)
#   --system        instala em /usr/share/themes e fontconfig em /etc/fonts
#                   (pede sudo; o tema também é espelhado em ~/.themes para
#                   que apps Flatpak o enxerguem)
#   --with-apps     antes do tema, roda scripts/setup-apps.sh (atualização do
#                   Debian, Flatpak + Flathub e os 10 aplicativos)
#   --no-settings   não aplica gsettings (tema, fontes, botões, fundo)
#   --no-flatpak    não aplica overrides do Flatpak
#   --no-gtk-env    não define GTK_THEME=b1n-dark nos overrides do Flatpak
#   --no-wallpaper  repassado ao apply-settings.sh
#   -h, --help      mostra esta ajuda
#
# Rode como seu usuário normal (o sudo é pedido só quando necessário).
# Pode ser executado várias vezes: sempre converge para o mesmo estado.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

MODE=user
WITH_APPS=0
DO_SETTINGS=1
DO_FLATPAK=1
SETTINGS_ARGS=()

usage() { sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)         MODE=user ;;
        --system)       MODE=system ;;
        --with-apps)    WITH_APPS=1 ;;
        --no-settings)  DO_SETTINGS=0 ;;
        --no-flatpak)   DO_FLATPAK=0 ;;
        --no-gtk-env)   export B1N_FLATPAK_GTK_THEME_ENV=0 ;;
        --no-wallpaper) SETTINGS_ARGS+=(--no-wallpaper) ;;
        -h|--help)      usage; exit 0 ;;
        *) usage; die "Opção desconhecida: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "Não rode como root. Execute como seu usuário: o sudo será pedido quando preciso."
check_debian

ROOT="$B1N_PROJECT_ROOT"
SRC_THEME="$ROOT/themes/$B1N_THEME_NAME"
[[ -f "$SRC_THEME/index.theme" ]] || die "Tema não encontrado em $SRC_THEME"

mkdir -p "$B1N_STATE_DIR"

# ------------------------------------------------------------ 1. apps ---
if [[ $WITH_APPS -eq 1 ]]; then
    step "Provisionando sistema e aplicativos (setup-apps.sh)"
    as_root bash "$ROOT/scripts/setup-apps.sh" --target-user "$USER"
fi

# ---------------------------------------------------------- 2. fontes ---
step "Verificando fontes"
missing_fonts=()
fc-list 2>/dev/null | grep -qi "JetBrains Mono" || missing_fonts+=(fonts-jetbrains-mono)
fc-list 2>/dev/null | grep -qi "IBM Plex Sans"  || missing_fonts+=(fonts-ibm-plex)
if [[ ${#missing_fonts[@]} -gt 0 ]]; then
    if have apt-get; then
        log "Instalando: ${missing_fonts[*]}"
        as_root apt-get install -y "${missing_fonts[@]}" || warn "Falha ao instalar fontes; usando fallbacks (Inter/DejaVu)."
    else
        warn "Fontes ausentes: ${missing_fonts[*]}"
    fi
else
    ok "JetBrains Mono e IBM Plex Sans presentes"
fi

# ----------------------------------------------------------- 3. tema ---
install_theme_dir() {
    # $1 destino-base; $2 "root" para usar sudo
    local base="$1" root="${2:-}" dest tmp
    dest="$base/$B1N_THEME_NAME"
    if [[ -n "$root" ]]; then
        as_root mkdir -p "$base"
        tmp="$(as_root mktemp -d "$base/.b1n-XXXXXX")"
        as_root cp -a "$SRC_THEME/." "$tmp/"
        as_root chmod -R u=rwX,go=rX "$tmp"
        as_root rm -rf "$dest"
        as_root mv "$tmp" "$dest"
    else
        mkdir -p "$base"
        tmp="$(mktemp -d "$base/.b1n-XXXXXX")"
        cp -a "$SRC_THEME/." "$tmp/"
        chmod -R u=rwX,go=rX "$tmp"
        rm -rf "$dest"
        mv "$tmp" "$dest"
    fi
    ok "tema em $dest"
}

step "Instalando tema ($MODE)"
if [[ $MODE == system ]]; then
    install_theme_dir /usr/share/themes root
    # espelho para o sandbox Flatpak (não enxerga /usr/share/themes)
    if have flatpak && [[ $DO_FLATPAK -eq 1 ]]; then
        install_theme_dir "$HOME/.themes"
    fi
else
    install_theme_dir "$HOME/.themes"
fi

# ----------------------------------------------------- 4. fontconfig ---
step "Tipografia (fontconfig)"
FC_SRC="$ROOT/configs/fontconfig/99-b1n-typography.conf"
if [[ $MODE == system ]]; then
    as_root install -D -m 0644 "$FC_SRC" /etc/fonts/conf.d/99-b1n-typography.conf
    ok "/etc/fonts/conf.d/99-b1n-typography.conf"
else
    install -D -m 0644 "$FC_SRC" "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-b1n-typography.conf"
    ok "$HOME/.config/fontconfig/conf.d/99-b1n-typography.conf"
fi
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi

# --------------------------------------------- 5. CSS de usuário GTK ---
step "CSS de usuário GTK 3/4 (cantos retos + paleta)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
write_block "$CFG/gtk-3.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css"
write_block "$CFG/gtk-4.0/gtk.css" "$ROOT/configs/gtk/sharp-corners.css" "$ROOT/configs/gtk/libadwaita-vars.css"
ok "$CFG/gtk-3.0/gtk.css"
ok "$CFG/gtk-4.0/gtk.css"

# ------------------------------------------------- 5b. apps Qt (sessão) ---
step "Integração Qt → GTK (~/.xsessionrc)"
write_shell_block "$HOME/.xsessionrc" "$ROOT/configs/session/xsessionrc.sh"
ok "QT_QPA_PLATFORMTHEME=gtk3 a partir do próximo login"

# ------------------------------------------------------- 6. Flatpak ---
if [[ $DO_FLATPAK -eq 1 ]] && have flatpak; then
    step "Overrides do Flatpak"
    mapfile -t FP_ARGS < <(b1n_flatpak_override_args)
    backup_once "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/overrides/global" flatpak-user-global
    flatpak override --user "${FP_ARGS[@]}"
    ok "override --user aplicado"
    if [[ $MODE == system ]]; then
        backup_once /var/lib/flatpak/overrides/global flatpak-system-global root
        as_root flatpak override --system "${FP_ARGS[@]}"
        ok "override --system aplicado"
    fi
elif [[ $DO_FLATPAK -eq 1 ]]; then
    log "Flatpak não instalado; overrides ignorados (use --with-apps para instalar)."
fi

# ----------------------------------------------------- 7. gsettings ---
if [[ $DO_SETTINGS -eq 1 ]]; then
    bash "$ROOT/configs/cinnamon/apply-settings.sh" "${SETTINGS_ARGS[@]}"
fi

# ------------------------------------------------------- 8. estado ---
cat > "$B1N_STATE_DIR/install.env" <<STATE
B1N_MODE=$MODE
B1N_INSTALLED_AT=$(date -Iseconds)
B1N_SOURCE=$ROOT
STATE

step "Concluído"
cat <<MSG
  Tema b1n dark instalado (modo: $MODE).
  • Recarregue o Cinnamon: Ctrl+Alt+Esc (ou encerre a sessão e entre de novo).
  • Apps abertos precisam ser reiniciados para ler o novo CSS.
  • Ajustes por aplicativo: docs/app-overrides.md
  • Reverter: scripts/uninstall.sh$( [[ $MODE == system ]] && printf ' --system' )
MSG
