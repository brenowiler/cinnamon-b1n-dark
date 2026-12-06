#!/usr/bin/env bash
# ==========================================================================
# b1n dark — reverte a instalação do tema.
#
# Uso: scripts/uninstall.sh [--user|--system] [--keep-settings]
#
#   --user           remove a instalação de usuário (padrão)
#   --system         remove também /usr/share/themes/b1n-dark,
#                    /etc/fonts/conf.d/99-b1n-typography.conf e o override
#                    Flatpak de sistema (pede sudo)
#   --keep-settings  não restaura os gsettings originais
#
# Os aplicativos instalados pelo setup-apps.sh NÃO são removidos.
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

MODE=""
KEEP_SETTINGS=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)          MODE=user ;;
        --system)        MODE=system ;;
        --keep-settings) KEEP_SETTINGS=1 ;;
        -h|--help)       sed -n '3,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "Não rode como root. Execute como seu usuário."

if [[ -z "$MODE" ]]; then
    MODE=user
    if [[ -f "$B1N_STATE_DIR/install.env" ]] && grep -q '^B1N_MODE=system' "$B1N_STATE_DIR/install.env"; then
        warn "A instalação foi feita com --system; use 'uninstall.sh --system' para remover os arquivos de sistema."
    fi
fi

ROOT="$B1N_PROJECT_ROOT"

# ----------------------------------------------------- 1. gsettings ---
if [[ $KEEP_SETTINGS -eq 0 ]]; then
    bash "$ROOT/configs/cinnamon/apply-settings.sh" --restore
fi

# ------------------------------------------- 1a. layout (painel/dock) ---
if [[ -d "$B1N_STATE_DIR/layout" ]]; then
    bash "$ROOT/scripts/apply-layout.sh" --restore
fi

# ------------------------------------------------ 1b. perfis de apps ---
bash "$ROOT/scripts/apply-app-profiles.sh" --restore

# ---------------------------------------------------------- 2. tema ---
step "Removendo tema"
# Kora só sai se foi instalado por este projeto (marcador .b1n-installed)
for d in "${XDG_DATA_HOME:-$HOME/.local/share}/icons/kora" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/kora-pgrey" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/icons/b1n-Kora" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/icons/b1n-Nordzy"; do
    if [[ -f "$d/.b1n-installed" ]]; then rm -rf "$d"; ok "removido $d"; fi
done
for d in "$HOME/.themes/$B1N_THEME_NAME" "$HOME/.local/share/themes/$B1N_THEME_NAME" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/icons/b1n-Papirus-Dark"; do
    if [[ -d "$d" ]]; then rm -rf "$d"; ok "removido $d"; fi
done
if [[ $MODE == system && -d "/usr/share/themes/$B1N_THEME_NAME" ]]; then
    as_root rm -rf "/usr/share/themes/$B1N_THEME_NAME"
    ok "removido /usr/share/themes/$B1N_THEME_NAME"
fi

# ---------------------------------------------------- 3. fontconfig ---
step "Removendo configuração de fontes"
FC_USER="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-b1n-typography.conf"
[[ -f "$FC_USER" ]] && rm -f "$FC_USER" && ok "removido $FC_USER"
if [[ $MODE == system && -f /etc/fonts/conf.d/99-b1n-typography.conf ]]; then
    as_root rm -f /etc/fonts/conf.d/99-b1n-typography.conf
    ok "removido /etc/fonts/conf.d/99-b1n-typography.conf"
fi
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi

# ------------------------------------------------------- 4. CSS GTK ---
step "Limpando CSS de usuário GTK"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
for f in "$CFG/gtk-3.0/gtk.css" "$CFG/gtk-4.0/gtk.css"; do
    if [[ -f "$f" ]]; then strip_block "$f"; ok "bloco b1n-dark removido de $f"; fi
done
rm -rf "$CFG/gtk-3.0/b1n-assets" "$CFG/gtk-4.0/b1n-assets"
for v in gtk-3.0 gtk-4.0; do
    if restore_backup "$CFG/$v/settings.ini" "${v/./}-settings"; then ok "$v/settings.ini restaurado"; fi
done
for v in gtksourceview-3.0 gtksourceview-4 gtksourceview-5; do
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/$v/styles/b1n-dark.xml"
done

step "Restaurando configuração Qt (qt5ct/qt6ct)"
for q in qt5ct qt6ct; do
    rm -f "$CFG/$q/colors/b1n-dark.conf" "$CFG/$q/qss/b1n-dark.qss" \
          "$CFG/$q/assets/check.svg" "$CFG/$q/assets/radio.svg" "$CFG/$q/assets/arrow-down.svg"
    rmdir "$CFG/$q/colors" "$CFG/$q/qss" "$CFG/$q/assets" 2>/dev/null || true
    if restore_backup "$CFG/$q/$q.conf" "$q-conf"; then ok "$q restaurado"; fi
    rmdir "$CFG/$q" 2>/dev/null || true
done

if [[ -f "$HOME/.xsessionrc" ]]; then strip_shell_block "$HOME/.xsessionrc"; ok "bloco b1n-dark removido de ~/.xsessionrc"; fi

# ------------------------------------------------------- 5. Flatpak ---
step "Restaurando overrides do Flatpak"
if restore_backup "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/overrides/global" flatpak-user-global; then
    ok "override --user restaurado"
else
    log "nenhum backup de override --user"
fi
if [[ $MODE == system ]]; then
    if restore_backup /var/lib/flatpak/overrides/global flatpak-system-global root; then
        ok "override --system restaurado"
    else
        log "nenhum backup de override --system"
    fi
fi

# -------------------------------------------------------- 6. estado ---
rm -f "$B1N_STATE_DIR/install.env"
rmdir "$B1N_STATE_DIR/backup" 2>/dev/null || true
rmdir "$B1N_STATE_DIR" 2>/dev/null || true

step "Concluído"
echo "  Tema b1n dark removido. Recarregue o Cinnamon com Ctrl+Alt+Esc."
