#!/usr/bin/env bash
# ==========================================================================
# b1n dark — provisionamento pós-instalação do Debian 13 Xfce (idempotente).
#
#   1. apt update && apt full-upgrade + pacotes base, fontes e plugins do Xfce
#   2. Flatpak + Flathub + overrides de tema (system)
#   3. Aplicativos:
#        APT (Debian)          qbittorrent, wireshark, flameshot
#        .deb oficial          google-chrome (repo configurado pelo próprio .deb),
#                              hoptodesk (fallback: Flathub)
#        Repositório oficial   code (Microsoft), dbeaver-ce (dbeaver.io),
#                              claude-desktop (Anthropic)
#        .deb oficial          chatgpt (OpenAI; o pacote registra o repositório)
#        Flathub               Discord, Teams for Linux, Whatsie, Spotify,
#                              Telegram, OBS Studio
#   4. Navegadores: Firefox e Chrome seguem o tema do sistema (políticas)
#   5. Tela de login (LightDM GTK) com o tema e o papel de parede b1n
#   6. Energia: fechar a tampa do notebook não suspende nem desliga a tela
#
# Cada etapa roda isolada: o primeiro comando que falha encerra só aquela
# etapa (com o comando e a linha no log) e as demais continuam. Toda a saída
# vai para o log (~/.local/state/b1n-dark/logs/ ou /var/log/b1n-dark/).
#
# Uso: sudo scripts/setup-apps.sh [opções]
#   --target-user NOME   usuário que entra no grupo wireshark (padrão: $SUDO_USER)
#   --no-upgrade         pula o apt full-upgrade
#   --only LISTA         executa só estas etapas (vírgula)
#   --skip LISTA         pula estas etapas (vírgula)
#   --remove LISTA       remove estes aplicativos (vírgula) em vez de instalar
#   --list               lista as etapas disponíveis
#
# Etapas: system base flatpak qbittorrent wireshark flameshot chrome vscode
#         dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt
#         claude browsers login power input
#         cli (git, curl, wget, gh, whois) · browsers (Firefox e Chrome com o
#         tema do sistema) · login (LightDM com o tema b1n e o mapa tático) ·
#         power (tampa fechada não suspende: systemd-logind) ·
#         input (touchpad clica com um toque, inclusive no login)
#
# Variáveis: HOPTODESK_DEB_URL, CHATGPT_DEB_URL (URLs dos .deb oficiais)
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ALL_STEPS=(system base cli flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt claude browsers login power input)
TARGET_USER="${SUDO_USER:-}"
DO_UPGRADE=1
ONLY=""
SKIP=""
REMOVE=""
HOPTODESK_DEB_URL="${HOPTODESK_DEB_URL:-https://www.hoptodesk.com/hoptodesk.deb}"

usage() { sed -n '3,28p' "$0" | sed 's/^# \{0,1\}//'; }

ORIG_ARGS=("$@")
while [[ $# -gt 0 ]]; do
    case "$1" in
        --target-user) TARGET_USER="${2:?}"; shift ;;
        --no-upgrade)  DO_UPGRADE=0 ;;
        --only)        ONLY=",${2:?},"; shift ;;
        --skip)        SKIP=",${2:?},"; shift ;;
        --remove)      REMOVE="${2:?}"; shift ;;
        --list)        printf '%s\n' "${ALL_STEPS[@]}"; exit 0 ;;
        -h|--help)     usage; exit 0 ;;
        *) usage; die "Opção desconhecida: $1" ;;
    esac
    shift
done

b1n_log_start setup-apps "${ORIG_ARGS[@]}"

if [[ $EUID -ne 0 ]]; then
    log "Elevando privilégios com sudo…"
    exec sudo --preserve-env=HOPTODESK_DEB_URL,CHATGPT_DEB_URL,B1N_LOG_FILE,B1N_COLOR \
        bash "$0" "${ORIG_ARGS[@]}" --target-user "${TARGET_USER:-$USER}"
fi

check_debian
have apt-get || die "apt-get não encontrado: este script é para Debian."
export DEBIAN_FRONTEND=noninteractive
ARCH="$(dpkg --print-architecture)"
WORKDIR="$(mktemp -d /tmp/b1n-setup.XXXXXX)"
b1n_on_exit 'rm -rf "$WORKDIR"'

declare -A RESULT=() DURATION=()
APT_PROBLEMS="$WORKDIR/apt-problems"   # repositórios que falharam no apt update

# ------------------------------------------------------------- helpers ---
want() {
    local s="$1"
    [[ -n "$ONLY" && "$ONLY" != *",$s,"* ]] && return 1
    [[ -n "$SKIP" && "$SKIP" == *",$s,"* ]] && return 1
    return 0
}

# Espera o apt/dpkg de outro programa (Discover, atualização automática) em vez
# de falhar com "Could not get lock".
apt-get() { command apt-get -o DPkg::Lock::Timeout=600 "$@"; }

apt_updated() { [[ -f "$WORKDIR/apt-updated" ]]; }

# apt-get update que não derruba a etapa por causa de um repositório de
# terceiros quebrado: mostra os erros, guarda os repositórios com problema
# para o resumo e segue. Retorna 1 só se o próprio apt não rodou.
apt_update() {
    local out rc=0
    out="$(LC_ALL=C command apt-get -o DPkg::Lock::Timeout=600 update 2>&1)" || rc=$?
    touch "$WORKDIR/apt-updated"
    if [[ $rc -ne 0 ]] || grep -qE '^(E|W): ' <<<"$out"; then
        grep -E '^(E|W|N): |^Err:' <<<"$out" | sed 's/^/    /' || true
        grep -E '^(E|W): ' <<<"$out" | grep -oE 'https?://[^ ]+' | sort -u >> "$APT_PROBLEMS" || true
        [[ $rc -eq 0 ]] || warn "apt-get update terminou com erro ($rc); veja as linhas acima"
    fi
    return 0
}

# Atualiza a lista depois de adicionar um repositório. Se o apt recusar esse
# repositório (chave inválida, SHA-1 recusado pelo apt do Debian 13, 404…),
# remove os arquivos indicados para não quebrar as demais etapas e falha.
apt_update_repo() { # trecho-da-url arquivo...
    local frag="$1"; shift
    local out
    out="$(LC_ALL=C command apt-get -o DPkg::Lock::Timeout=600 update 2>&1)" || true
    touch "$WORKDIR/apt-updated"
    if grep -E '^E: |^Err:' <<<"$out" | grep -qF "$frag"; then
        grep -E '^(E|W): |^Err:' <<<"$out" | grep -F "$frag" | sed 's/^/    /' || true
        warn "o apt recusou o repositório $frag; removendo $* para não afetar o resto"
        rm -f "$@"
        command apt-get update -qq >/dev/null 2>&1 || true
        return 1
    fi
    return 0
}

# Resultado diferente de "ok" para o resumo (ex.: "ok (Flathub)", "n/a").
set_result() { printf '%s' "$1" > "$WORKDIR/result"; }

pkg_installed() { [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == "install ok installed" ]]; }

pkg_available() {
    local cand
    # LC_ALL=C: em pt_BR o apt escreve "Candidato:", e a checagem falhava
    cand="$(LC_ALL=C apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}')"
    [[ -n "$cand" && "$cand" != "(none)" ]]
}

# Instala apenas os pacotes que existem nos repositórios configurados.
apt_install_available() {
    local -a ok_pkgs=()
    local p
    for p in "$@"; do
        if pkg_available "$p"; then ok_pkgs+=("$p"); else warn "pacote indisponível nos repositórios configurados: $p"; fi
    done
    [[ ${#ok_pkgs[@]} -gt 0 ]] && apt-get install -y --no-install-recommends "${ok_pkgs[@]}"
    return 0
}

# Baixa uma chave OpenPGP e grava em formato binário (dearmor se preciso).
install_keyring() {
    local url="$1" dest="$2" raw="$WORKDIR/key.raw"
    curl -fsSL "$url" -o "$raw"
    install -d -m 0755 "$(dirname "$dest")"
    if grep -q "BEGIN PGP PUBLIC KEY BLOCK" "$raw"; then
        gpg --batch --yes --dearmor -o "$dest" "$raw"
    else
        install -m 0644 "$raw" "$dest"
    fi
    chmod 0644 "$dest"
}

# Repositório APT já configurado (em qualquer arquivo) para esta URL?
repo_configured() {
    grep -rqsF "$1" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null
}

flatpak_app() {
    local id="$1"
    have flatpak || { warn "flatpak ausente; rode a etapa 'flatpak' primeiro"; return 1; }
    if flatpak info --system "$id" >/dev/null 2>&1; then
        ok "$id já instalado (Flathub)"
    else
        flatpak install --system -y --noninteractive --or-update flathub "$id"
        ok "$id instalado (Flathub)"
    fi
}

# Cada etapa roda num subshell com errexit de verdade (dentro de um "if" o
# bash ignoraria o set -e e um apt-get com erro passaria como "ok"). O
# primeiro comando que falha encerra a etapa e fica registrado no log.
run_step() {
    local name="$1" rc t0=$SECONDS
    want "$name" || { RESULT[$name]="pulado"; return 0; }
    step "Etapa: $name"
    rm -f "$WORKDIR/result"
    set +e
    (
        set -eE
        trap 'printf "%s  ✗ falhou: %s (código %s, %s linha %s)%s\n" "$_c_red" "$BASH_COMMAND" "$?" "${FUNCNAME[0]:-main}" "$LINENO" "$_c_off" >&2' ERR
        "step_$name"
    )
    rc=$?
    set -e
    DURATION[$name]=$((SECONDS - t0))
    if [[ $rc -eq 0 ]]; then
        RESULT[$name]="$(cat "$WORKDIR/result" 2>/dev/null || echo ok)"
    else
        RESULT[$name]="FALHOU"
        warn "etapa '$name' falhou (código $rc); continuando com as demais."
    fi
}

# --------------------------------------------------------------- etapas ---
step_system() {
    # conserta instalações interrompidas antes de qualquer coisa
    dpkg --configure -a
    apt-get install -f -y
    apt_update
    if [[ $DO_UPGRADE -eq 1 ]]; then
        apt-get full-upgrade -y
        ok "sistema atualizado"
    else
        log "full-upgrade pulado (--no-upgrade)"
    fi
}

# O Debian empacota a IBM Plex (fonts-ibm-plex) na seção contrib, que a
# instalação padrão não habilita (só main e non-free-firmware). Acrescenta
# "contrib" às fontes oficiais do Debian; o arquivo original fica em
# ARQUIVO.b1n-orig e volta com --remove contrib.
enable_debian_contrib() {
    [[ "$(. /etc/os-release 2>/dev/null; echo "${ID:-}")" == debian ]] || return 1
    python3 - /etc/apt/sources.list /etc/apt/sources.list.d/*.sources <<'PY'
import os, re, shutil, sys
OFFICIAL = re.compile(r"https?://([a-z0-9.-]*\.)?debian\.org/debian(-security)?/?(\s|$)")
changed = []
for path in sys.argv[1:]:
    if not os.path.isfile(path):
        continue
    text = open(path, encoding="utf-8").read()
    out = []
    if path.endswith(".sources"):        # formato deb822: uma estrofe por bloco
        for block in re.split(r"(\n\s*\n)", text):
            uris = re.search(r"^URIs:\s*(.+)$", block, re.M)
            comp = re.search(r"^(Components:)(.*)$", block, re.M)
            enabled = not re.search(r"^Enabled:\s*no", block, re.M | re.I)
            if uris and comp and enabled and OFFICIAL.search(uris.group(1) + " ") \
                    and "contrib" not in comp.group(2).split() and "main" in comp.group(2).split():
                parts = comp.group(2).split()
                parts.insert(parts.index("main") + 1, "contrib")
                block = block[:comp.start()] + "Components: " + " ".join(parts) + block[comp.end():]
            out.append(block)
    else:                                 # sources.list clássico
        for line in text.splitlines(keepends=True):
            m = re.match(r"^(\s*deb(-src)?\s+(\[[^\]]*\]\s+)?)(\S+)(\s+\S+)(.*)$", line)
            if m and OFFICIAL.search(m.group(4) + " "):
                comps = m.group(6).split()
                if "main" in comps and "contrib" not in comps:
                    comps.insert(comps.index("main") + 1, "contrib")
                    line = m.group(1) + m.group(4) + m.group(5) + " " + " ".join(comps) + "\n"
            out.append(line)
    new = "".join(out)
    if new != text:
        if not os.path.exists(path + ".b1n-orig"):
            shutil.copy2(path, path + ".b1n-orig")
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        changed.append(path)
for p in changed:
    print(f"  contrib habilitado em {p} (original: {p}.b1n-orig)")
sys.exit(0 if changed else 1)
PY
}

contrib_restore() {
    local f
    for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources; do
        [[ -f "$f.b1n-orig" ]] && mv -f "$f.b1n-orig" "$f" && ok "restaurado $f"
    done
    apt_update
}

step_base() {
    apt_updated || apt_update
    if ! pkg_available fonts-ibm-plex; then
        log "fonts-ibm-plex fica na seção contrib do Debian; habilitando contrib"
        if enable_debian_contrib; then apt_update; else warn "não encontrei as fontes oficiais do Debian para habilitar contrib"; fi
    fi
    apt_install_available \
        curl wget gpg ca-certificates apt-transport-https \
        fontconfig libglib2.0-bin dconf-cli \
        fonts-jetbrains-mono fonts-ibm-plex fonts-inter fonts-dejavu-core \
        papirus-icon-theme adwaita-icon-theme dbus-bin x11-xserver-utils xdotool \
        xfconf xfce4-panel xfwm4 xfdesktop4 xfce4-settings xfce4-notifyd xfce4-terminal thunar \
        xfce4-whiskermenu-plugin xfce4-docklike-plugin xfce4-pulseaudio-plugin xfce4-genmon-plugin \
        xfce4-power-manager xfce4-power-manager-plugins xfce4-screenshooter xfce4-taskmanager wmctrl \
        qt5ct qt6ct lightdm-gtk-greeter xinput xserver-xorg-input-libinput
    local missing=() p
    for p in fonts-ibm-plex fonts-jetbrains-mono; do pkg_installed "$p" || missing+=("$p"); done
    if [[ ${#missing[@]} -gt 0 ]]; then
        warn "não instalados: ${missing[*]}"
        return 1
    fi
    fc-cache -f >/dev/null 2>&1 || true
    ok "pacotes base, fontes, plugins do Xfce (menu Whisker, docklike) e qt5ct/qt6ct"
}

step_cli() {
    apt_updated || apt_update
    apt_install_available git curl wget gh whois
    local missing=() p
    for p in git curl wget gh whois; do pkg_installed "$p" || missing+=("$p"); done
    if [[ ${#missing[@]} -gt 0 ]]; then warn "não instalados: ${missing[*]}"; return 1; fi
    ok "git, curl, wget, gh e whois"
}

step_flatpak() {
    apt_updated || apt_update
    apt_install_available flatpak xdg-desktop-portal xdg-desktop-portal-gtk
    flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    ok "Flathub configurado"
    local -a fp_args
    mapfile -t fp_args < <(b1n_flatpak_override_args)
    flatpak override --system "${fp_args[@]}"
    ok "override --system de tema/cantos aplicado"
}

step_qbittorrent() { apt_install_available qbittorrent; pkg_installed qbittorrent; }
step_flameshot()   { apt_install_available flameshot;   pkg_installed flameshot; }

step_wireshark() {
    # Permite captura sem root: dumpcap com capabilities para o grupo wireshark.
    echo "wireshark-common wireshark-common/install-setuid boolean true" | debconf-set-selections
    apt-get install -y wireshark
    dpkg-reconfigure -f noninteractive wireshark-common
    if [[ -n "$TARGET_USER" && "$TARGET_USER" != root ]]; then
        if id -nG "$TARGET_USER" | tr ' ' '\n' | grep -qx wireshark; then
            ok "$TARGET_USER já pertence ao grupo wireshark"
        else
            usermod -aG wireshark "$TARGET_USER"
            ok "$TARGET_USER adicionado ao grupo wireshark (vale após novo login)"
        fi
    else
        warn "usuário-alvo não definido; adicione-se ao grupo: sudo usermod -aG wireshark \$USER"
    fi
}

step_chrome() {
    if [[ "$ARCH" != amd64 ]]; then warn "Google Chrome só tem build amd64 (arch: $ARCH)"; set_result "n/a"; return 0; fi
    if pkg_installed google-chrome-stable; then
        ok "google-chrome-stable já instalado (atualiza pelo repositório do Google)"
        return 0
    fi
    local deb="$WORKDIR/google-chrome-stable_current_amd64.deb"
    curl -fL --retry 3 -o "$deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
    dpkg-deb --info "$deb" >/dev/null
    apt-get install -y "$deb"
    rm -f "$deb"
    ok "Google Chrome instalado (o pacote adiciona o repositório oficial)"
}

step_vscode() {
    if ! repo_configured "packages.microsoft.com/repos/code"; then
        install_keyring https://packages.microsoft.com/keys/microsoft.asc /usr/share/keyrings/microsoft.gpg
        cat > /etc/apt/sources.list.d/vscode.sources <<SRC
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg
SRC
        ok "repositório Microsoft configurado"
    fi
    # evita que o postinst do pacote crie um segundo arquivo de repositório
    echo "code code/add-microsoft-repo boolean false" | debconf-set-selections
    apt_update_repo packages.microsoft.com/repos/code \
        /etc/apt/sources.list.d/vscode.sources /usr/share/keyrings/microsoft.gpg
    apt-get install -y code
}

step_dbeaver() {
    if ! repo_configured "dbeaver.io/debs/dbeaver-ce"; then
        install_keyring https://dbeaver.io/debs/dbeaver.gpg.key /usr/share/keyrings/dbeaver.gpg
        echo "deb [signed-by=/usr/share/keyrings/dbeaver.gpg] https://dbeaver.io/debs/dbeaver-ce /" \
            > /etc/apt/sources.list.d/dbeaver.list
        ok "repositório DBeaver configurado"
    fi
    apt_update_repo dbeaver.io/debs/dbeaver-ce \
        /etc/apt/sources.list.d/dbeaver.list /usr/share/keyrings/dbeaver.gpg
    apt-get install -y dbeaver-ce
}

step_hoptodesk() {
    if pkg_installed hoptodesk; then ok "hoptodesk já instalado (.deb)"; return 0; fi
    if have flatpak && flatpak info --system com.hoptodesk.HopToDesk >/dev/null 2>&1; then
        ok "HopToDesk já instalado (Flathub)"; return 0
    fi
    local deb="$WORKDIR/hoptodesk.deb"
    if [[ "$ARCH" == amd64 ]] \
        && curl -fL --retry 3 -o "$deb" "$HOPTODESK_DEB_URL" \
        && dpkg-deb --info "$deb" >/dev/null 2>&1; then
        apt-get install -y "$deb"
        rm -f "$deb"
        ok "HopToDesk instalado (.deb oficial)"
    else
        warn "não foi possível obter um .deb válido em $HOPTODESK_DEB_URL; usando Flathub"
        flatpak_app com.hoptodesk.HopToDesk
        set_result "ok (Flathub)"
    fi
}

step_discord() { flatpak_app com.discordapp.Discord; }
step_teams()   { flatpak_app com.github.IsmaelMartinez.teams_for_linux; }
step_whatsie() { flatpak_app com.ktechpit.whatsie; }
step_spotify() { flatpak_app com.spotify.Client; }

# Telegram: o binário oficial (tarball em ~/.local/share/TelegramDesktop) ou o
# pacote telegram-desktop contam como já instalado.
step_telegram() {
    local home=""
    [[ -n "$TARGET_USER" ]] && home="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    if pkg_installed telegram-desktop || { [[ -n "$home" ]] && [[ -x "$home/.local/share/TelegramDesktop/Telegram" ]]; }; then
        ok "Telegram já instalado fora do Flathub; mantido"; return 0
    fi
    flatpak_app org.telegram.desktop
}

# OBS Studio: o Flathub é a distribuição Linux oficial recomendada pelo projeto
step_obs() {
    if pkg_installed obs-studio; then ok "obs-studio já instalado (apt); mantido"; return 0; fi
    flatpak_app com.obsproject.Studio
}

# ChatGPT (OpenAI): .deb oficial, que registra o próprio repositório de atualização.
# Suporte oficial: Debian 13+ (e Ubuntu 24.04+), amd64/arm64.
step_chatgpt() {
    if pkg_installed chatgpt; then ok "ChatGPT já instalado (atualiza pelo apt)"; return 0; fi
    case "$ARCH" in amd64|arm64) ;; *) warn "ChatGPT só tem build amd64/arm64 (arch: $ARCH)"; set_result "n/a"; return 0 ;; esac
    local url="${CHATGPT_DEB_URL:-https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_${ARCH}.deb}"
    local deb="$WORKDIR/chatgpt_${ARCH}.deb" pkg
    curl -fL --retry 3 -o "$deb" "$url"
    pkg="$(dpkg-deb -f "$deb" Package 2>/dev/null)" || { warn "o arquivo baixado não é um .deb válido"; return 1; }
    [[ "$pkg" == chatgpt* ]] || { warn "pacote inesperado no download: $pkg"; return 1; }
    apt-get install -y "$deb"
    rm -f "$deb"
    ok "ChatGPT instalado (.deb oficial; atualizações pelo apt)"
}

# Claude (Anthropic): repositório apt oficial, com a chave conferida pela
# impressão digital publicada em code.claude.com/docs/pt/desktop-linux.
CLAUDE_KEY_FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE
step_claude() {
    if pkg_installed claude-desktop; then ok "Claude já instalado (atualiza pelo apt)"; return 0; fi
    case "$ARCH" in amd64|arm64) ;; *) warn "Claude só tem build amd64/arm64 (arch: $ARCH)"; set_result "n/a"; return 0 ;; esac
    local key=/usr/share/keyrings/claude-desktop-archive-keyring.asc got
    if ! repo_configured "downloads.claude.ai/claude-desktop/apt"; then
        curl -fsSL -o "$WORKDIR/claude.asc" https://downloads.claude.ai/claude-desktop/key.asc
        got="$(GNUPGHOME="$WORKDIR" gpg --batch --show-keys --with-colons "$WORKDIR/claude.asc" 2>/dev/null \
               | awk -F: '/^fpr/ {print $10; exit}')"
        if [[ "$got" != "$CLAUDE_KEY_FPR" ]]; then
            warn "chave do Claude com impressão digital inesperada (${got:-vazia}); nada instalado"; return 1
        fi
        install -m 0644 "$WORKDIR/claude.asc" "$key"
        echo "deb [arch=amd64,arm64 signed-by=$key] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
            > /etc/apt/sources.list.d/claude-desktop.list
        ok "repositório Anthropic configurado (chave $CLAUDE_KEY_FPR)"
    fi
    apt_update_repo downloads.claude.ai/claude-desktop \
        /etc/apt/sources.list.d/claude-desktop.list "$key"
    apt-get install -y claude-desktop
}

# Navegadores: Firefox e Chrome seguem o tema do sistema sozinhos, inclusive
# em perfis novos.
#   Firefox: políticas do sistema (valores padrão, que o usuário ainda pode
#     mudar): tema do sistema (GTK b1n-dark), barra de título do xfwm4,
#     diálogos GTK e userChrome liberado. O Debian empacota o firefox-esr,
#     que lê /etc/firefox-esr/policies; o Firefox da Mozilla lê
#     /etc/firefox/policies. Grava nos dois.
#   Chrome: initial_preferences (vale para perfis novos): tema GTK (b1n-dark)
#     e moldura do xfwm4. Perfis existentes
#     são ajustados pelo apply-app-profiles.sh.
# Um arquivo que já existia é mesclado e o original volta no --remove.
FF_POLICY_DIRS=(/etc/firefox-esr/policies /etc/firefox/policies)
CHROME_INITIAL=/opt/google/chrome/initial_preferences
b1n_json_merge_owned() { # destino fonte
    local dst="$1" src="$2"
    install -d -m 0755 "$(dirname "$dst")"
    if [[ -f "$dst" && ! -f "$dst.b1n-orig" && ! -f "$dst.b1n-created" ]]; then
        cp -a "$dst" "$dst.b1n-orig"
    elif [[ ! -f "$dst" ]]; then
        : > "$dst.b1n-created"
    fi
    python3 "$B1N_PROJECT_ROOT/scripts/lib/profile_tools.py" json-merge "$dst" "$src"
    chmod 0644 "$dst"
}
b1n_json_restore_owned() { # destino
    local dst="$1"
    if [[ -f "$dst.b1n-orig" ]]; then
        mv -f "$dst.b1n-orig" "$dst"
    elif [[ -f "$dst.b1n-created" ]]; then
        rm -f "$dst" "$dst.b1n-created"
        # tira as pastas criadas para isso (ex.: /etc/firefox/policies), se vazias
        rmdir "$(dirname "$dst")" 2>/dev/null && rmdir "$(dirname "$(dirname "$dst")")" 2>/dev/null || true
    fi
}
firefox_present() {
    pkg_installed firefox-esr || pkg_installed firefox || [[ -x /usr/lib/firefox-esr/firefox-esr || -x /usr/lib/firefox/firefox ]]
}
step_browsers() {
    local done_any=0 d
    if firefox_present; then
        for d in "${FF_POLICY_DIRS[@]}"; do
            b1n_json_merge_owned "$d/policies.json" "$B1N_PROJECT_ROOT/configs/apps/firefox-policies.json"
        done
        ok "Firefox: tema do sistema, barra do xfwm4 e diálogos GTK (${FF_POLICY_DIRS[*]})"
        done_any=1
    else
        log "Firefox não instalado"
    fi
    if pkg_installed google-chrome-stable; then
        b1n_json_merge_owned "$CHROME_INITIAL" "$B1N_PROJECT_ROOT/configs/apps/chrome-initial-preferences.json"
        ok "Chrome: perfis novos com tema GTK (b1n-dark) e moldura do xfwm4"
        done_any=1
    else
        log "Google Chrome não instalado"
    fi
    [[ $done_any -eq 1 ]] || set_result "n/a"
}
browsers_restore() {
    local d
    for d in "${FF_POLICY_DIRS[@]}"; do b1n_json_restore_owned "$d/policies.json"; done
    b1n_json_restore_owned "$CHROME_INITIAL"
}

# Energia: quem age na tampa do notebook é o systemd-logind (também na tela
# de login e sem sessão aberta). Aqui ele passa a ignorar a tampa, na tomada,
# na bateria e com monitor externo; e não suspende por inatividade. Suspender
# pelo menu continua funcionando. A parte da sessão (tela que não apaga,
# Xfce sem ação na tampa) é do apply-xfce.sh. Remover: --remove power
LOGIND_CONF=/etc/systemd/logind.conf.d/90-b1n-lid.conf
step_power() {
    install -d -m 0755 "$(dirname "$LOGIND_CONF")"
    cat > "$LOGIND_CONF" <<'CONF'
# b1n-dark (gerado por setup-apps.sh; remova com --remove power)
# Fechar a tampa do notebook não suspende, não hiberna e não desliga.
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
IdleAction=ignore
CONF
    chmod 0644 "$LOGIND_CONF"
    # o logind relê a configuração com SIGHUP, sem derrubar as sessões
    systemctl kill -s HUP systemd-logind 2>/dev/null || true
    ok "tampa fechada: nada acontece (na tomada, na bateria e com monitor externo) · vale por completo após reiniciar"
}
power_restore() {
    rm -f "$LOGIND_CONF"
    systemctl kill -s HUP systemd-logind 2>/dev/null || true
}

# Toque: o libinput do Debian vem com tap-to-click desligado, então tocar no
# touchpad não clica (só apertando). Este arquivo liga o toque para todo
# touchpad (libinput e, se instalado, synaptics), valendo na tela de login e
# em qualquer sessão; a sessão atual recebe o mesmo pelo apply-xfce.sh.
# Remover: --remove input
XORG_INPUT_CONF=/etc/X11/xorg.conf.d/40-b1n-touchpad.conf
step_input() {
    install -d -m 0755 "$(dirname "$XORG_INPUT_CONF")"
    cat > "$XORG_INPUT_CONF" <<'CONF'
# b1n-dark (gerado por setup-apps.sh; remova com --remove input)
# Touchpad: tocar = clicar, toque duplo arrasta, 2 dedos = botão direito,
# ignora a palma enquanto digita. Vale no próximo login.
Section "InputClass"
    Identifier "b1n touchpad tap-to-click"
    MatchIsTouchpad "on"
    MatchDevicePath "/dev/input/event*"
    Option "Tapping" "on"
    Option "TappingDrag" "on"
    Option "TappingButtonMap" "lrm"
    Option "DisableWhileTyping" "on"
    Option "TapButton1" "1"
    Option "TapButton2" "3"
    Option "TapButton3" "2"
EndSection
CONF
    chmod 0644 "$XORG_INPUT_CONF"
    ok "touchpad: tocar clica (vale no próximo login; a sessão atual recebe pelo tema)"
}
input_restore() { rm -f "$XORG_INPUT_CONF"; }

# Tela de login: LightDM GTK Greeter com o tema b1n-dark, ícones Papirus-Dark,
# IBM Plex Sans e o mapa tático. O greeter roda como o usuário lightdm, então
# tema e imagem vão para pastas do sistema. Remover: --remove login
LOGIN_WALL_DIR=/usr/share/backgrounds/b1n-dark
LOGIN_THEME_DIR=/usr/share/themes/b1n-dark
LOGIN_CONF=/usr/share/lightdm/lightdm-gtk-greeter.conf.d/90-b1n-dark.conf
step_login() {
    if ! pkg_installed lightdm-gtk-greeter; then
        apt_updated || apt_update
        apt_install_available lightdm-gtk-greeter
    fi
    if ! pkg_installed lightdm-gtk-greeter; then
        log "LightDM GTK Greeter indisponível; tela de login mantida"; set_result "n/a"; return 0
    fi
    install -d -m 0755 "$LOGIN_WALL_DIR"
    install -m 0644 "$B1N_PROJECT_ROOT"/xfce/wallpaper/*.jpg "$LOGIN_WALL_DIR/"
    rm -rf "$LOGIN_THEME_DIR"
    cp -r "$B1N_PROJECT_ROOT/themes/b1n-dark" "$LOGIN_THEME_DIR"
    chmod -R u=rwX,go=rX "$LOGIN_THEME_DIR"
    install -d -m 0755 "$(dirname "$LOGIN_CONF")"
    cat > "$LOGIN_CONF" <<CONF
# b1n-dark (gerado por setup-apps.sh; remova com --remove login)
[greeter]
background=$LOGIN_WALL_DIR/b1n-dark-3840x2160.jpg
user-background=false
theme-name=b1n-dark
icon-theme-name=Papirus-Dark
font-name=IBM Plex Sans 11
xft-antialias=true
xft-hintstyle=hintslight
xft-rgba=rgb
clock-format=%a %-d %b   %H:%M
indicators=~host;~spacer;~clock;~spacer;~session;~language;~a11y;~power
position=50%,center 50%,center
CONF
    chmod 0644 "$LOGIN_CONF"
    if grep -qsE '^[[:space:]]*(theme-name|background)[[:space:]]*=' /etc/lightdm/lightdm-gtk-greeter.conf; then
        warn "/etc/lightdm/lightdm-gtk-greeter.conf define tema/fundo e vence este arquivo; comente essas linhas para usar o b1n"
    fi
    if [[ -f /etc/X11/default-display-manager ]] && ! grep -q lightdm /etc/X11/default-display-manager; then
        warn "o gerenciador de login padrão é $(cat /etc/X11/default-display-manager); o tema vale quando o LightDM estiver em uso (sudo dpkg-reconfigure lightdm)"
    fi
    ok "tela de login LightDM com o tema b1n e o mapa tático (vale no próximo login)"
}
login_restore() {
    rm -f "$LOGIN_CONF"
    rm -rf "$LOGIN_WALL_DIR" "$LOGIN_THEME_DIR"
}

# ------------------------------------------------------------- remoção ---
# Remove só o aplicativo; repositórios e chaves ficam (reinstalar é rápido).
remove_app() {
    local app="$1"
    case "$app" in
        qbittorrent|wireshark|flameshot) apt-get remove -y "$app" ;;
        chrome)    apt-get remove -y google-chrome-stable ;;
        vscode)    apt-get remove -y code ;;
        dbeaver)   apt-get remove -y dbeaver-ce ;;
        hoptodesk)
            if pkg_installed hoptodesk; then apt-get remove -y hoptodesk; fi
            if have flatpak && flatpak info --system com.hoptodesk.HopToDesk >/dev/null 2>&1; then
                flatpak uninstall --system -y --noninteractive com.hoptodesk.HopToDesk
            fi ;;
        discord)   flatpak uninstall --system -y --noninteractive com.discordapp.Discord ;;
        teams)     flatpak uninstall --system -y --noninteractive com.github.IsmaelMartinez.teams_for_linux ;;
        whatsie)   flatpak uninstall --system -y --noninteractive com.ktechpit.whatsie ;;
        spotify)   flatpak uninstall --system -y --noninteractive com.spotify.Client ;;
        telegram)  flatpak uninstall --system -y --noninteractive org.telegram.desktop ;;
        obs)       flatpak uninstall --system -y --noninteractive com.obsproject.Studio ;;
        chatgpt)   apt-get remove -y chatgpt ;;
        claude)    apt-get remove -y claude-desktop ;;   # o pacote remove o próprio repositório
        login|sddm) login_restore ;;
        browsers)  browsers_restore ;;
        power)     power_restore ;;
        input)     input_restore ;;
        contrib)   contrib_restore ;;
        *) warn "não é um aplicativo removível: $app"; return 1 ;;
    esac
}

if [[ -n "$REMOVE" ]]; then
    IFS=',' read -r -a TO_REMOVE <<< "$REMOVE"
    for app in "${TO_REMOVE[@]}"; do
        step "Removendo: $app"
        if remove_app "$app"; then RESULT["rm:$app"]="removido"; else RESULT["rm:$app"]="FALHOU"; fi
    done
    # Sem --only explícito, --remove não instala nada.
    [[ -n "$ONLY" ]] || ONLY=",nenhuma,"
fi

# ------------------------------------------------------------ execução ---
for s in "${ALL_STEPS[@]}"; do run_step "$s"; done

if [[ -n "$REMOVE" ]] || want system || want base; then
    apt-get autoremove -y >/dev/null 2>&1 || true
fi

step "Resumo"
FAILED=()
for s in "${ALL_STEPS[@]}"; do
    [[ "${RESULT[$s]:-}" == pulado && -n "$REMOVE" ]] && continue
    [[ "${RESULT[$s]:-}" == FALHOU ]] && FAILED+=("$s")
    if [[ -n "${DURATION[$s]:-}" ]]; then
        printf '  %-12s %-14s %4ss\n' "$s" "${RESULT[$s]:-?}" "${DURATION[$s]}"
    else
        printf '  %-12s %s\n' "$s" "${RESULT[$s]:-?}"
    fi
done
for k in "${!RESULT[@]}"; do
    [[ $k == rm:* ]] || continue
    printf '  %-12s %s\n' "${k#rm:}" "${RESULT[$k]}"
    [[ "${RESULT[$k]}" == FALHOU ]] && FAILED+=("${k#rm:}")
done
if [[ -s "$APT_PROBLEMS" ]]; then
    echo
    warn "repositórios com erro no apt update (os demais pacotes não foram afetados):"
    sort -u "$APT_PROBLEMS" | sed 's/^/      /' >&2
fi
echo
if [[ ${#FAILED[@]} -gt 0 ]]; then
    warn "etapas com falha: ${FAILED[*]}"
    warn "o motivo está no log (procure por '✗ falhou'): ${B1N_LOG_FILE:-saída acima}"
    echo "  Para tentar só essas de novo: sudo scripts/setup-apps.sh --only $(IFS=,; echo "${FAILED[*]}") --no-upgrade"
fi
echo "  Faça logout/login para aplicar o grupo wireshark e as permissões do Flatpak."

exit $(( ${#FAILED[@]} > 0 ))
