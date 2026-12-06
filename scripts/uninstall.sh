#!/usr/bin/env bash
# ==========================================================================
# b1n dark — desinstalador. Devolve o KDE Plasma ao estado anterior.
#
# Uso: scripts/uninstall.sh [--keep-plasma]
#   --keep-plasma   mantém cores, estilo, decoração e layout do Plasma
#
# Restaura os arquivos de configuração salvos na instalação (KDE, GTK,
# Flatpak, perfis de apps), remove o tema GTK, os ícones b1n e os arquivos
# do tema KDE. Os aplicativos instalados não são removidos.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

KEEP_PLASMA=0
for arg in "$@"; do
    case "$arg" in
        --keep-plasma) KEEP_PLASMA=1 ;;
        -h|--help) sed -n '3,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $arg" ;;
    esac
done
[[ $EUID -ne 0 ]] || die "Não rode como root."
b1n_log_start uninstall "$@"

ROOT="$B1N_PROJECT_ROOT"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"

# ---------------------------------------------------------- 1. Plasma ---
if [[ $KEEP_PLASMA -eq 0 ]]; then
    bash "$ROOT/scripts/apply-plasma.sh" --restore
fi

# ------------------------------------------------- 2. perfis de apps ---
bash "$ROOT/scripts/apply-app-profiles.sh" --restore

# ------------------------------------------------- 3. tema e ícones ---
step "Removendo tema GTK e ícones"
NORDZY="$DATA/icons/b1n-Nordzy"
if [[ -f "$NORDZY/.b1n-installed" ]]; then rm -rf "${NORDZY:?}"; ok "removido $NORDZY"; fi
for d in "$HOME/.themes/$B1N_THEME_NAME" "$DATA/icons/b1n-Papirus-Dark"; do
    if [[ -d "$d" ]]; then rm -rf "${d:?}"; ok "removido $d"; fi
done
rmdir "$HOME/.themes" "$DATA/icons" 2>/dev/null || true

# ---------------------------------------------------- 4. fontconfig ---
step "Removendo configuração de fontes"
FC_USER="$CFG/fontconfig/conf.d/99-b1n-typography.conf"
if [[ -f "$FC_USER" ]]; then rm -f "$FC_USER"; ok "removido $FC_USER"; fi
rmdir "$CFG/fontconfig/conf.d" "$CFG/fontconfig" 2>/dev/null || true
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi

# ------------------------------------------------------- 5. GTK ---
step "Restaurando GTK"
for f in "$CFG/gtk-3.0/gtk.css" "$CFG/gtk-4.0/gtk.css"; do
    if [[ -f "$f" ]]; then strip_block "$f"; ok "bloco b1n-dark removido de $f"; fi
done
for v in gtk-3.0 gtk-4.0; do
    rm -rf "${CFG:?}/${v:?}/b1n-assets"
    if restore_backup "$CFG/$v/settings.ini" "${v/./}-settings"; then ok "$v/settings.ini restaurado"; fi
    rmdir "$CFG/$v" 2>/dev/null || true
done
GS_BACKUP="$B1N_STATE_DIR/gsettings.backup"
if [[ -f "$GS_BACKUP" ]] && have gsettings; then
    while IFS=$'\t' read -r key val; do
        [[ -n "$key" ]] || continue
        if [[ "$val" == "@padrao" ]]; then
            gsettings reset org.gnome.desktop.interface "$key"
        else
            gsettings set org.gnome.desktop.interface "$key" "$val"
        fi
    done < "$GS_BACKUP"
    rm -f "$GS_BACKUP"
    ok "GSettings restaurados"
fi
for v in gtksourceview-3.0 gtksourceview-4 gtksourceview-5; do
    rm -f "$DATA/$v/styles/b1n-dark.xml"
    rmdir "$DATA/$v/styles" "$DATA/$v" 2>/dev/null || true
done

# ------------------------------------------------------- 6. Flatpak ---
step "Restaurando overrides do Flatpak"
if restore_backup "$DATA/flatpak/overrides/global" flatpak-user-global; then
    ok "override --user restaurado"
    rmdir "$DATA/flatpak/overrides" "$DATA/flatpak" 2>/dev/null || true
else
    log "nenhum backup de override --user"
fi

# -------------------------------------------------------- 7. estado ---
rm -f "$B1N_STATE_DIR/install.env"
rmdir "$B1N_STATE_DIR/backup" 2>/dev/null || true
rmdir "$B1N_STATE_DIR" 2>/dev/null || true

if grep -qs 'legacyUserProfileCustomizations' /etc/firefox-esr/policies/policies.json /etc/firefox/policies/policies.json \
   || grep -qs '"system_theme"' /opt/google/chrome/initial_preferences; then
    log "as políticas de sistema dos navegadores continuam; para tirá-las:"
    log "  sudo scripts/setup-apps.sh --remove browsers"
fi

step "Concluído"
echo "  Tema b1n dark removido. Apps abertos voltam ao visual anterior ao serem reiniciados."
