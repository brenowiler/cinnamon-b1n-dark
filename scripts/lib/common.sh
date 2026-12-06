#!/usr/bin/env bash
# shellcheck shell=bash
# ==========================================================================
# b1n dark — funções compartilhadas pelos scripts de instalação.
# Uso: source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# ==========================================================================

[[ -n "${B1N_COMMON_LOADED:-}" ]] && return 0
B1N_COMMON_LOADED=1

B1N_THEME_NAME="b1n-dark"
# shellcheck disable=SC2034  # usado pelos scripts que fazem source
B1N_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
B1N_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/b1n-dark"
B1N_MARK_BEGIN="/* >>> b1n-dark (gerenciado por debian-cinnamon-b1n-dark) >>> */"
B1N_MARK_END="/* <<< b1n-dark <<< */"
B1N_SH_MARK_BEGIN="# >>> b1n-dark (gerenciado por debian-cinnamon-b1n-dark) >>>"
B1N_SH_MARK_END="# <<< b1n-dark <<<"

# ---------------------------------------------------------------- saída ---
if [[ -t 1 ]]; then
    _c_dim=$'\e[2m'; _c_cyan=$'\e[36m'; _c_amber=$'\e[33m'; _c_red=$'\e[31m'
    _c_green=$'\e[32m'; _c_bold=$'\e[1m'; _c_off=$'\e[0m'
else
    _c_dim=""; _c_cyan=""; _c_amber=""; _c_red=""; _c_green=""; _c_bold=""; _c_off=""
fi

log()   { printf '%s[b1n]%s %s\n' "$_c_dim" "$_c_off" "$*"; }
step()  { printf '\n%s%s::%s %s%s\n' "$_c_bold" "$_c_cyan" "$_c_off$_c_bold" "$*" "$_c_off"; }
ok()    { printf '%s  ✓%s %s\n' "$_c_green" "$_c_off" "$*"; }
warn()  { printf '%s  !%s %s\n' "$_c_amber" "$_c_off" "$*" >&2; }
die()   { printf '%s  ✗%s %s\n' "$_c_red" "$_c_off" "$*" >&2; exit 1; }

have()  { command -v "$1" >/dev/null 2>&1; }

# Executa como root (direto se já for root, senão via sudo).
as_root() {
    if [[ $EUID -eq 0 ]]; then "$@"; else sudo "$@"; fi
}

# ------------------------------------------------- blocos gerenciados ---
# Remove o bloco b1n-dark de um arquivo (se existir). Apaga o arquivo se
# ele ficar vazio. Marcadores opcionais em $2/$3 (padrão: comentários CSS).
strip_block() {
    local file="$1" b="${2:-$B1N_MARK_BEGIN}" e="${3:-$B1N_MARK_END}"
    [[ -f "$file" ]] || return 0
    local tmp
    tmp="$(mktemp)"
    awk -v b="$b" -v e="$e" '
        $0 == b { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip   { print }
    ' "$file" > "$tmp"
    # remove linhas em branco no fim
    sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$tmp"
    if [[ -s "$tmp" ]] && grep -q '[^[:space:]]' "$tmp"; then
        cat "$tmp" > "$file"
    else
        rm -f "$file"
    fi
    rm -f "$tmp"
}

# Substitui (idempotente) o bloco b1n-dark de um arquivo pelo conteúdo dos
# arquivos-fonte informados.
write_block() {
    local file="$1"; shift
    _write_block "$file" "$B1N_MARK_BEGIN" "$B1N_MARK_END" "$@"
}

# Idem, com marcadores de shell (# ...), para ~/.xsessionrc e afins.
write_shell_block() {
    local file="$1"; shift
    _write_block "$file" "$B1N_SH_MARK_BEGIN" "$B1N_SH_MARK_END" "$@"
}
strip_shell_block() { strip_block "$1" "$B1N_SH_MARK_BEGIN" "$B1N_SH_MARK_END"; }

_write_block() {
    local file="$1" b="$2" e="$3"; shift 3
    mkdir -p "$(dirname "$file")"
    strip_block "$file" "$b" "$e"
    local sep=""
    [[ -s "$file" ]] && sep=$'\n'
    {
        printf '%s' "$sep"
        printf '%s\n' "$b"
        cat "$@"
        printf '%s\n' "$e"
    } >> "$file"
}

# ------------------------------------------------------------- backups ---
# Guarda o estado original de um arquivo UMA vez (primeira instalação).
# Se o arquivo não existia, registra um marcador ".absent".
backup_once() {
    local src="$1" name="$2" root="${3:-}"
    mkdir -p "$B1N_STATE_DIR/backup"
    local dst="$B1N_STATE_DIR/backup/$name"
    [[ -e "$dst" || -e "$dst.absent" ]] && return 0
    if [[ -n "$root" ]]; then
        if as_root test -f "$src"; then as_root cat "$src" > "$dst"; else : > "$dst.absent"; fi
    else
        if [[ -f "$src" ]]; then cp -a "$src" "$dst"; else : > "$dst.absent"; fi
    fi
}

# Restaura o que backup_once guardou.
restore_backup() {
    local dst="$1" name="$2" root="${3:-}"
    local bk="$B1N_STATE_DIR/backup/$name"
    if [[ -e "$bk" ]]; then
        if [[ -n "$root" ]]; then as_root install -D -m 0644 "$bk" "$dst"; else install -D -m 0644 "$bk" "$dst"; fi
        rm -f "$bk"; return 0
    elif [[ -e "$bk.absent" ]]; then
        if [[ -n "$root" ]]; then as_root rm -f "$dst"; else rm -f "$dst"; fi
        rm -f "$bk.absent"; return 0
    fi
    return 1
}

# ------------------------------------------------------------- Flatpak ---
# Permissões e variáveis que fazem apps Flatpak seguirem o b1n dark.
# Observação: caminhos sob /usr são reservados pelo Flatpak e não podem ser
# expostos ao sandbox; por isso o tema também é copiado para ~/.themes.
b1n_flatpak_override_args() {
    local -a args=(
        --filesystem="~/.themes:ro"
        --filesystem="~/.icons:ro"
        --filesystem="xdg-data/themes:ro"
        --filesystem="xdg-data/icons:ro"
        --filesystem="xdg-config/gtk-3.0:ro"
        --filesystem="xdg-config/gtk-4.0:ro"
        --filesystem="xdg-config/fontconfig:ro"
        # Qt em sandbox (OBS, Telegram…) segue a escala do Cinnamon, como no host
        --env=QT_ENABLE_HIGHDPI_SCALING=1
        --env=QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
        --env=QT_AUTO_SCREEN_SCALE_FACTOR=0
    )
    if [[ "${B1N_FLATPAK_GTK_THEME_ENV:-1}" == "1" ]]; then
        args+=(--env=GTK_THEME="$B1N_THEME_NAME")
    fi
    printf '%s\n' "${args[@]}"
}

# Verifica sistema Debian (ou derivado); só avisa se não for.
check_debian() {
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        if [[ "${ID:-}" != "debian" && "${ID_LIKE:-}" != *debian* ]]; then
            warn "Sistema '${PRETTY_NAME:-desconhecido}' não é Debian; prosseguindo mesmo assim."
        fi
    fi
}
