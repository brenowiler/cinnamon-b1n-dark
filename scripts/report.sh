#!/usr/bin/env bash
# ==========================================================================
# b1n dark — relatório de diagnóstico em um único arquivo de texto.
#
# Uso: scripts/report.sh        (ou: ./b1n-dark-installer --report)
#
# Junta: dados do sistema e da sessão, a conferência (verify.sh), os logs
# das últimas execuções (seus e os da parte root), o log da Central e as
# mensagens recentes do plasmashell. Grava em ~/b1n-dark-relatorio-*.txt.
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
    echo; echo "script do layout:"; cat "$B1N_STATE_DIR/plasma-layout/last-layout.js" 2>/dev/null || echo "(não gerado)"

    title "Painéis do Plasma (appletsrc, trecho)"
    grep -E '^\[|^plugin=|^formfactor=|^location=' "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | head -n 80

    title "plasmashell e kwin (journal desta sessão, últimas linhas)"
    if have journalctl; then
        journalctl --user -b --no-pager -o short-monotonic -n 150 \
            -u plasma-plasmashell.service -u plasma-kwin_wayland.service -u plasma-kwin_x11.service 2>/dev/null \
            || echo "(journal indisponível)"
    fi

    title "Repositórios APT configurados"
    ls -1 /etc/apt/sources.list.d/ 2>/dev/null
    title "Pacotes relevantes"
    dpkg-query -W -f='${Package} ${Version} ${Status}\n' plasma-desktop plasma-workspace kwin-wayland \
        libkf6config-bin kde-config-gtk-style firefox-esr google-chrome-stable flatpak \
        fonts-ibm-plex fonts-jetbrains-mono papirus-icon-theme python3-gi 2>/dev/null
} > "$OUT" 2>&1

chmod 0600 "$OUT"
ok "relatório gravado em $OUT ($(du -h "$OUT" | cut -f1))"
echo "  Ele traz caminhos do seu HOME e nomes de pacotes, nada de senhas."
echo "  Confira e envie esse arquivo para analisarmos os erros."
