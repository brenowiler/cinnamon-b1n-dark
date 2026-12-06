#!/usr/bin/env bash
# ==========================================================================
# b1n dark — aplica (ou restaura) as configurações do Cinnamon via gsettings.
#
#   apply-settings.sh            aplica o tema, fontes, botões e cores
#   apply-settings.sh --restore  restaura os valores salvos antes da 1ª aplicação
#
# Opções:
#   --no-wallpaper   não troca o fundo da área de trabalho
#   --solid-wallpaper  fundo sólido grafite em vez do mapa tático (SVG)
#   --no-terminal    não altera o perfil padrão do GNOME Terminal
#
# Variáveis: ICON_THEME (padrão: Papirus-Dark se instalado), FONT_SANS,
#            FONT_MONO, FONT_SIZE.
# Precisa rodar como o usuário da sessão gráfica (DBus de sessão ativo).
# ==========================================================================
set -euo pipefail

# shellcheck source=../../scripts/lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../scripts/lib/common.sh"

THEME="$B1N_THEME_NAME"
# Primeira família instalada da lista. Uma família ausente no gsettings faz o
# terminal cair numa fonte proporcional, e o texto fica com letras espaçadas.
first_font() {
    local f list
    list="$(fc-list : family 2>/dev/null || true)"
    for f in "$@"; do
        if grep -qiF "$f" <<<"$list"; then echo "$f"; return; fi
    done
    echo "${@: -1}"
}
FONT_SANS="${FONT_SANS:-$(first_font "IBM Plex Sans" "Inter" "Ubuntu" "Noto Sans" "DejaVu Sans")}"
FONT_MONO="${FONT_MONO:-$(first_font "JetBrains Mono" "IBM Plex Mono" "Ubuntu Mono" "Noto Sans Mono" "DejaVu Sans Mono")}"
if [[ "$FONT_SANS" == "IBM Plex Sans" || "$FONT_SANS" == "Inter" ]]; then
    FONT_TITLE="$FONT_SANS Medium"
else
    FONT_TITLE="$FONT_SANS Bold"
fi
FONT_SIZE="${FONT_SIZE:-10}"
BUTTONS="menu:minimize,maximize,close"
BACKUP_FILE="$B1N_STATE_DIR/gsettings.backup"

ACTION=apply
DO_WALLPAPER=1
WALLPAPER_MODE=map
WALLPAPER_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../wallpaper/b1n-dark-map.svg"
WALLPAPER_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/backgrounds/b1n-dark"
DO_TERMINAL=1
for arg in "$@"; do
    case "$arg" in
        --restore)      ACTION=restore ;;
        --no-wallpaper) DO_WALLPAPER=0 ;;
        --solid-wallpaper) WALLPAPER_MODE=solid ;;
        --no-terminal)  DO_TERMINAL=0 ;;
        -h|--help)      sed -n '3,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $arg" ;;
    esac
done

have gsettings || die "gsettings não encontrado (pacote libglib2.0-bin)."
[[ $EUID -ne 0 ]] || die "Execute como seu usuário, não como root."
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
    warn "Sem DBus de sessão: rode dentro da sessão Cinnamon para as mudanças valerem."
fi

# ------------------------------------------------------------- helpers ---
# Schema pode ser "schema" ou "schema:/caminho/" (schemas relocáveis).
key_exists() {
    local schema="$1" key="$2"
    gsettings list-keys "$schema" 2>/dev/null | grep -qx "$key"
}

declare -A SAVED=()
load_backup() {
    [[ -f "$BACKUP_FILE" ]] || return 0
    while IFS=$'\t' read -r s k _; do SAVED["$s|$k"]=1; done < "$BACKUP_FILE"
}

# gset SCHEMA KEY VALOR — salva o valor original (uma vez) e aplica.
gset() {
    local schema="$1" key="$2" value="$3"
    if ! key_exists "$schema" "$key"; then
        log "  (ignorado: $schema $key não existe nesta versão)"
        return 0
    fi
    if [[ -z "${SAVED["$schema|$key"]:-}" ]]; then
        # valor no padrão do sistema vira "@padrao": a restauração usa reset e
        # não grava nada no dconf (o reset é momentâneo; o set logo abaixo vale)
        local cur def
        cur="$(gsettings get "$schema" "$key")"
        gsettings reset "$schema" "$key"
        def="$(gsettings get "$schema" "$key")"
        [[ "$cur" == "$def" ]] && cur="@padrao"
        printf '%s\t%s\t%s\n' "$schema" "$key" "$cur" >> "$BACKUP_FILE"
        SAVED["$schema|$key"]=1
    fi
    gsettings set "$schema" "$key" "$value"
}

restore() {
    [[ -f "$BACKUP_FILE" ]] || { warn "Nenhum backup de gsettings encontrado; nada a restaurar."; return 0; }
    step "Restaurando gsettings originais"
    while IFS=$'\t' read -r schema key value; do
        [[ -n "$schema" ]] || continue
        if ! key_exists "$schema" "$key"; then continue; fi
        if [[ "$value" == "@padrao" ]]; then
            gsettings reset "$schema" "$key" && ok "$schema $key"
        else
            gsettings set "$schema" "$key" "$value" && ok "$schema $key"
        fi
    done < "$BACKUP_FILE"
    rm -f "$BACKUP_FILE"
    if [[ -d "$WALLPAPER_DIR" ]]; then rm -rf "$WALLPAPER_DIR"; ok "papel de parede b1n removido"; fi
}

apply() {
    mkdir -p "$B1N_STATE_DIR"
    load_backup

    step "Tema e decoração (Cinnamon / Muffin / GTK)"
    gset org.cinnamon.desktop.interface      gtk-theme    "'$THEME'"
    gset org.cinnamon.desktop.wm.preferences theme        "'$THEME'"
    gset org.cinnamon.theme                  name         "'$THEME'"
    gset org.gnome.desktop.interface         gtk-theme    "'$THEME'"
    gset org.gnome.desktop.interface         color-scheme "'prefer-dark'"
    gset org.x.apps.portal                   color-scheme "'prefer-dark'"
    gset org.cinnamon.desktop.wm.preferences button-layout "'$BUTTONS'"
    gset org.gnome.desktop.wm.preferences    button-layout "'$BUTTONS'"
    ok "tema $THEME, botões $BUTTONS, esquema escuro preferido"

    local icons="${ICON_THEME:-}"
    if [[ -z "$icons" ]]; then
        for cand in Papirus-Dark Adwaita; do
            if [[ -d "/usr/share/icons/$cand" || -d "$HOME/.icons/$cand" || -d "$HOME/.local/share/icons/$cand" ]]; then
                icons="$cand"; break
            fi
        done
    fi
    if [[ -n "$icons" ]]; then
        gset org.cinnamon.desktop.interface icon-theme "'$icons'"
        gset org.gnome.desktop.interface    icon-theme "'$icons'"
        ok "ícones: $icons"
    fi

    step "Tipografia"
    gset org.cinnamon.desktop.interface      font-name           "'$FONT_SANS $FONT_SIZE'"
    gset org.gnome.desktop.interface         font-name           "'$FONT_SANS $FONT_SIZE'"
    gset org.gnome.desktop.interface         document-font-name  "'$FONT_SANS $FONT_SIZE'"
    gset org.gnome.desktop.interface         monospace-font-name "'$FONT_MONO $FONT_SIZE'"
    gset org.cinnamon.desktop.wm.preferences titlebar-uses-system-font false
    gset org.cinnamon.desktop.wm.preferences titlebar-font       "'$FONT_TITLE $FONT_SIZE'"
    gset org.gnome.desktop.wm.preferences    titlebar-font       "'$FONT_TITLE $FONT_SIZE'"
    gset org.nemo.desktop                    font                "'$FONT_SANS $FONT_SIZE'"
    gset org.cinnamon.settings-daemon.plugins.xsettings antialiasing "'rgba'"
    gset org.cinnamon.settings-daemon.plugins.xsettings hinting      "'slight'"
    gset org.cinnamon.settings-daemon.plugins.xsettings rgba-order   "'rgb'"
    gset org.cinnamon.desktop.interface clock-use-24h true
    ok "sans: $FONT_SANS · mono: $FONT_MONO · ${FONT_SIZE}pt · subpixel RGB + hinting leve"

    step "Nemo e apps do Linux Mint"
    # Nemo: pastas em lista (detalhes) por padrão, tamanho compacto
    gset org.nemo.preferences default-folder-viewer "'list-view'"
    # 'smaller' é o tamanho 1:1 da lista do Nemo ('small' aumenta o texto em 20%)
    gset org.nemo.list-view   default-zoom-level    "'smaller'"
    # mesmo padrão em todas as pastas, inclusive as que guardaram outro zoom
    gset org.nemo.preferences ignore-view-metadata  true
    # datas na fonte da interface (algarismos tabulares já alinham as colunas)
    gset org.nemo.preferences date-font-choice      "'no-mono'"
    gset org.nemo.window-state sidebar-width        200
    # barra lateral em árvore (pasta pessoal e sistema de arquivos expandidos)
    gset org.nemo.window-state side-pane-view       "'tree'"
    gset org.nemo.window-state start-with-sidebar   true
    # xed (editor do Mint): esquema b1n-dark e a fonte monoespaçada do sistema
    gset org.x.editor.preferences.editor scheme           "'b1n-dark'"
    gset org.x.editor.preferences.editor use-default-font true
    gset org.x.editor.preferences.ui     minimap-visible  false
    ok "Nemo em lista (tamanho 1:1, igual em todas as pastas) · xed com esquema b1n-dark"

    if [[ $DO_WALLPAPER -eq 1 ]]; then
        gset org.cinnamon.desktop.background color-shading-type "'solid'"
        gset org.cinnamon.desktop.background primary-color      "'#121619'"
        gset org.cinnamon.desktop.background secondary-color    "'#181d22'"
        if [[ $WALLPAPER_MODE == map && -f "$WALLPAPER_SRC" ]]; then
            step "Papel de parede (mapa tático vetorial)"
            mkdir -p "$WALLPAPER_DIR"
            install -m 0644 "$WALLPAPER_SRC" "$WALLPAPER_DIR/b1n-dark-map.svg"
            gset org.cinnamon.desktop.background picture-uri     "'file://$WALLPAPER_DIR/b1n-dark-map.svg'"
            gset org.cinnamon.desktop.background picture-options "'zoom'"
            ok "fundo: mapa tático (SVG, nítido em qualquer resolução)"
        else
            step "Fundo sólido grafite"
            gset org.cinnamon.desktop.background picture-options "'none'"
            rm -rf "$WALLPAPER_DIR"
            ok "fundo #121619"
        fi
    fi

    if [[ $DO_TERMINAL -eq 1 ]] && gsettings list-schemas 2>/dev/null | grep -qx org.gnome.Terminal.ProfilesList; then
        local uuid
        uuid="$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d "'")"
        if [[ -n "$uuid" ]]; then
            step "GNOME Terminal (perfil padrão)"
            local p="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$uuid/"
            gset "$p" use-system-font      true
            gset "$p" use-theme-colors     false
            gset "$p" background-color     "'#121619'"
            gset "$p" foreground-color     "'#d5dbe0'"
            gset "$p" bold-color-same-as-fg true
            gset "$p" cursor-colors-set    true
            gset "$p" cursor-background-color "'#e0a23a'"
            gset "$p" cursor-foreground-color "'#121619'"
            gset "$p" highlight-colors-set true
            gset "$p" highlight-background-color "'#e0a23a'"
            gset "$p" highlight-foreground-color "'#121619'"
            gset "$p" cursor-shape         "'block'"
            gset "$p" audible-bell         false
            gset "$p" palette "['#181d22', '#d0505a', '#8fcf4f', '#e3c84a', '#4f8fc0', '#a77fc2', '#2ec4b6', '#c4ccd3', '#3a4550', '#e8707a', '#a9e06c', '#f0da74', '#79b0dc', '#c4a0dc', '#5fe0d2', '#f2f5f7']"
            ok "paleta b1n aplicada"
        fi
    fi

    log "Backup dos valores originais: $BACKUP_FILE"
}

case "$ACTION" in
    apply)   apply ;;
    restore) restore ;;
esac
