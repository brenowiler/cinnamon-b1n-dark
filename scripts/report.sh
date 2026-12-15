#!/usr/bin/env bash
# ==========================================================================
# b1n dark — relatório de diagnóstico em um único arquivo de texto.
#
# Uso: scripts/report.sh        (ou: ./b1n-dark-installer --report)
#
# Junta: dados do sistema e da sessão, a conferência (verify.sh), os logs
# das últimas execuções (seus e os da parte root), o log da Central e as
# configuração do GNOME (dconf, extensões) e erros do Shell. Grava em ~/b1n-dark-relatorio-*.txt.
# Não envia nada: confira o arquivo e mande-o por onde preferir.
# ==========================================================================
set -uo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."

ROOT="$B1N_PROJECT_ROOT"
OUT="$HOME/b1n-dark-relatorio-$(date +%Y%m%d-%H%M%S).txt"
MAX_LINES=2500

strip() { sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g'; }
title() { printf '\n\n######## %s ########\n' "$1"; }
dump_log() { # arquivo
    local f="$1" n
    n="$(wc -l < "$f")"
    printf '\n----- %s (%s linhas) -----\n' "$f" "$n"
    if [[ $n -gt $MAX_LINES ]]; then
        head -n 40 "$f"
        printf '\n[... %s linhas omitidas ...]\n\n' "$((n - MAX_LINES))"
        tail -n "$((MAX_LINES - 40))" "$f"
    else
        cat "$f"
    fi
}

{
    printf 'b1n dark — relatório de diagnóstico\n'
    title "Sistema"
    b1n_sysinfo

    title "Conferência (verify.sh)"
    B1N_COLOR=0 bash "$ROOT/scripts/verify.sh" 2>&1 | strip

    title "Logs das últimas execuções (usuário)"
    mapfile -t logs < <(ls -1t "$B1N_STATE_DIR"/logs/*.log 2>/dev/null | head -n 6)
    if [[ ${#logs[@]} -eq 0 ]]; then echo "(nenhum log em $B1N_STATE_DIR/logs)"; fi
    for f in "${logs[@]}"; do dump_log "$f"; done

    title "Logs da parte root (/var/log/b1n-dark)"
    mapfile -t rlogs < <(ls -1t /var/log/b1n-dark/*.log 2>/dev/null | head -n 3)
    if [[ ${#rlogs[@]} -eq 0 ]]; then echo "(nenhum)"; fi
    for f in "${rlogs[@]}"; do [[ -r "$f" ]] && dump_log "$f"; done

    title "Central de Instalação (installer.log)"
    if [[ -f "$B1N_STATE_DIR/installer.log" ]]; then tail -n 400 "$B1N_STATE_DIR/installer.log"; else echo "(não usada)"; fi

    title "Estado do b1n"
    cat "$B1N_STATE_DIR/install.env" 2>/dev/null || echo "install.env ausente"
    ls -la "$B1N_STATE_DIR" "$B1N_STATE_DIR/backup" 2>/dev/null

    title "GNOME: aparência, Shell, dock e energia (dconf)"
    if have dconf; then
        for t in /org/gnome/desktop/interface/ /org/gnome/desktop/wm/preferences/ /org/gnome/shell/ \
                 /org/gnome/mutter/ /org/gnome/desktop/background/ /org/gnome/settings-daemon/plugins/power/ \
                 /org/gnome/desktop/peripherals/touchpad/; do
            echo "--- $t"; dconf dump "$t" 2>/dev/null | grep -v '^app-picker-layout=' | head -n 150
        done
    else
        echo "(dconf ausente)"
    fi
    if have cinnamon; then
        title "Cinnamon: aparência, janelas, painel e energia (dconf)"
        for t in /org/cinnamon/desktop/interface/ /org/cinnamon/desktop/wm/preferences/ /org/cinnamon/theme/ \
                 /org/cinnamon/muffin/ /org/cinnamon/desktop/background/ /org/cinnamon/settings-daemon/plugins/power/; do
            echo "--- $t"; dconf dump "$t" 2>/dev/null | head -n 150
        done
        echo; echo "tema do Cinnamon:"; ls -la "$HOME/.themes/b1n-dark/cinnamon" 2>/dev/null
        echo; echo "erros do Cinnamon (~/.xsession-errors):"; grep -iE 'cinnamon|muffin|error' "$HOME/.xsession-errors" 2>/dev/null | tail -n 80
    fi
    echo; echo "extensões:"; gnome-extensions list --details 2>/dev/null | head -n 120 || echo "(gnome-extensions ausente)"
    echo; echo "tema do Shell:"; ls -la "$HOME/.themes/b1n-dark/gnome-shell" 2>/dev/null

    title "Erros do GNOME Shell (journal, última hora)"
    journalctl --user -b --since "-1h" --no-pager 2>/dev/null | grep -iE 'gnome-shell|JS ERROR|extension' | tail -n 150 \
        || echo "(journal indisponível)"

    title "Apps web e Flatpaks"
    bash "$ROOT/scripts/webapps.sh" --list 2>/dev/null || echo "(nenhum app web)"
    flatpak list --app --columns=application,version 2>/dev/null || echo "(flatpak ausente)"

    title "Repositórios APT configurados"
    ls -1 /etc/apt/sources.list.d/ 2>/dev/null
    title "Pacotes relevantes"
    dpkg-query -W -f='${Package} ${Version} ${Status}\n' gnome-shell gnome-shell-extensions mutter gdm3 cinnamon muffin nemo lightdm lightdm-gtk-greeter \
        gnome-shell-extension-dashtodock gnome-shell-extension-appindicator gnome-terminal dconf-cli \
        qt5ct qt6ct firefox-esr google-chrome-stable flatpak \
        fonts-jetbrains-mono fonts-adwaita papirus-icon-theme elementary-xfce-icon-theme python3-gi 2>/dev/null
} > "$OUT" 2>&1

chmod 0600 "$OUT"
ok "relatório gravado em $OUT ($(du -h "$OUT" | cut -f1))"
echo "  Ele traz caminhos do seu HOME e nomes de pacotes, nada de senhas."
echo "  Confira e envie esse arquivo para analisarmos os erros."
