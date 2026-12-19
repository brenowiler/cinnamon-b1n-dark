#!/usr/bin/env bash
# ==========================================================================
# b1n dark — provisionamento pós-instalação do Debian 13 GNOME ou Cinnamon,
# do Linux Mint 22+ Cinnamon (e LMDE) e do Zorin OS 18 (Core ou Pro, baseado
# no Ubuntu 24.04)
# (idempotente; o desktop vem da sessão ou de B1N_DESKTOP=gnome|cinnamon).
#
#   1. apt update && apt full-upgrade + pacotes base, fontes e extensões do GNOME
#      (no Cinnamon: GNOME Terminal e Nemo no lugar das extensões)
#   2. Flatpak + Flathub + overrides de tema (system)
#   3. Aplicativos:
#        APT (Debian)          qbittorrent, wireshark, flameshot
#        .deb oficial          google-chrome (repo configurado pelo próprio .deb),
#                              hoptodesk (fallback: Flathub)
#        Repositório oficial   code (Microsoft), dbeaver-ce (dbeaver.io),
#                              claude-desktop (Anthropic)
#        .deb oficial          chatgpt (OpenAI; o pacote registra o repositório)
#        Flathub               Telegram, OBS Studio
#        Release oficial       opencode e opencode-desktop (.deb) (anomalyco/
#                              opencode no GitHub, SHA-256 conferido com o
#                              SHA256SUMS da release)
#      Versões nativas são o padrão: seguem o tema e a moldura do sistema. As
#      versões Electron (discord, spotify, teams, chatgpt, claude), que
#      desenham a própria barra, só entram com --with ou --only. ChatGPT,
#      Claude, Discord, WhatsApp, Outlook e Teams viram apps web (scripts/webapps.sh, sem root).
#   4. Navegadores: Firefox e Chrome seguem o tema do sistema (políticas)
#   5. Tela de login: GDM (GNOME) ou LightDM (Cinnamon) escura, com as fontes b1n
#   6. Energia: alto desempenho; fechar a tampa do notebook bloqueia a tela, sem suspender
#
# Cada etapa roda isolada: o primeiro comando que falha encerra só aquela
# etapa (com o comando e a linha no log) e as demais continuam. Toda a saída
# vai para o log (~/.local/state/b1n-dark/logs/ ou /var/log/b1n-dark/).
#
# Uso: sudo scripts/setup-apps.sh [opções]
#   --target-user NOME   usuário que entra no grupo wireshark (padrão: $SUDO_USER)
#   --no-upgrade         pula o apt full-upgrade
#   --only LISTA         executa só estas etapas (vírgula)
#   --with LISTA         inclui etapas opcionais (Electron) na instalação padrão
#   --skip LISTA         pula estas etapas (vírgula)
#   --remove LISTA       remove estes aplicativos (vírgula) em vez de instalar
#   --list               lista as etapas disponíveis
#
# Etapas: system base cli documentos flatpak qbittorrent wireshark flameshot chrome vscode
#         dbeaver hoptodesk opencode telegram notas obs obsoletos browsers login power
#         opcionais (Electron/Chromium): discord teams spotify chatgpt claude
#         opencode-desktop
#         cli (git, curl, wget, gh, whois) · browsers (Firefox e Chrome com o
#         tema do sistema) · login (GDM escuro, Adwaita Sans e toque para clicar) ·
#         power (alto desempenho; tampa fechada bloqueia sem suspender) ·
#         opencode (agente de código no terminal: /usr/local/bin/opencode;
#         rodar de novo atualiza para a última versão) ·
#         opencode-desktop (o OpenCode numa janela própria; .deb oficial) ·
#         notas (Sticky Notes: notas adesivas do GNOME, Flathub) ·
#         documentos (fontes da Microsoft e do Google para PDFs e
#         documentos do Office; no Debian liga a seção contrib) ·
#         obsoletos (remove o Dissent, o Whatsie e o Spot, que saíram da
#         instalação; --skip obsoletos mantém)
#
# Variáveis: HOPTODESK_DEB_URL, CHATGPT_DEB_URL (URLs dos .deb oficiais)
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ALL_STEPS=(system base cli documentos flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk opencode opencode-desktop discord teams spotify telegram notas obs chatgpt claude obsoletos browsers login power)
# Versões Electron: desenham a própria barra de título (cantos e botões
# próprios). Ficam fora da instalação padrão; entram com --with ou --only.
OPTIONAL_STEPS=" discord teams spotify chatgpt claude opencode-desktop "
WITH=""
TARGET_USER="${SUDO_USER:-}"
DO_UPGRADE=1
ONLY=""
SKIP=""
REMOVE=""
HOPTODESK_DEB_URL="${HOPTODESK_DEB_URL:-https://www.hoptodesk.com/hoptodesk.deb}"

usage() { awk 'NR > 2 && /^# ====/ { exit } NR > 2' "$0" | sed 's/^# \{0,1\}//'; }

ORIG_ARGS=("$@")
while [[ $# -gt 0 ]]; do
    case "$1" in
        --target-user) TARGET_USER="${2:?}"; shift ;;
        --no-upgrade)  DO_UPGRADE=0 ;;
        --only)        ONLY=",${2:?},"; shift ;;
        --skip)        SKIP=",${2:?},"; shift ;;
        --with)        WITH=",${2:?},"; shift ;;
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
    [[ -z "$ONLY" && "$OPTIONAL_STEPS" == *" $s "* && "$WITH" != *",$s,"* ]] && return 1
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
    if ! want "$name"; then
        if [[ "$OPTIONAL_STEPS" == *" $name "* && -z "$ONLY" && "$SKIP" != *",$name,"* ]]; then
            RESULT[$name]="opcional"
        else
            RESULT[$name]="pulado"
        fi
        return 0
    fi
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
    keyboard_system
}

# Teclado do sistema (tela de login e console): B1N_TECLADO, padrão "br"
# (ABNT2); "us+intl" para o americano internacional, "manter" não mexe.
keyboard_system() {
    local t="${B1N_TECLADO:-br}" f=/etc/default/keyboard lay var
    [[ "$t" != manter ]] || return 0
    lay="${t%%+*}"; var=""; [[ "$t" != *+* ]] || var="${t#*+}"
    if [[ -f "$f" ]] && grep -qx "XKBLAYOUT=\"$lay\"" "$f" && grep -qx "XKBVARIANT=\"$var\"" "$f"; then
        return 0
    fi
    [[ ! -f "$f" || -f "$f.b1n-orig" ]] || cp -a "$f" "$f.b1n-orig"
    if [[ -f "$f" ]]; then
        sed -i -E "s/^XKBLAYOUT=.*/XKBLAYOUT=\"$lay\"/; s/^XKBVARIANT=.*/XKBVARIANT=\"$var\"/" "$f"
        grep -q '^XKBLAYOUT=' "$f" || echo "XKBLAYOUT=\"$lay\"" >> "$f"
        grep -q '^XKBVARIANT=' "$f" || echo "XKBVARIANT=\"$var\"" >> "$f"
    else
        printf 'XKBMODEL="pc105"\nXKBLAYOUT="%s"\nXKBVARIANT="%s"\nXKBOPTIONS=""\nBACKSPACE="guess"\n' "$lay" "$var" > "$f"
    fi
    if have localectl; then
        localectl set-x11-keymap "$lay" pc105 "$var" >/dev/null 2>&1 || true
    fi
    have setupcon && setupcon -k --force >/dev/null 2>&1 || true
    ok "teclado do sistema: $t (tela de login e console)"
}

# Seção contrib do Debian (onde fica o ttf-mscorefonts-installer). O original
# de cada arquivo fica em ARQUIVO.b1n-orig; --remove contrib devolve o original.
contrib_enable() {
    local f changed=0
    for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do
        [[ -f "$f" ]] || continue
        if [[ "$f" == *.sources ]]; then
            # deb822: "Components: main ..." dos repositórios do Debian
            grep -qE '^URIs:.*(debian\.org|debian-security)' "$f" || continue
            grep -qE '^Components:.*\bmain\b' "$f" || continue
            ! grep -qE '^Components:.*\bcontrib\b' "$f" || continue
            [[ -f "$f.b1n-orig" ]] || cp -a "$f" "$f.b1n-orig"
            sed -i -E '/^Components:/{/\bcontrib\b/!s/\bmain\b/main contrib/}' "$f"
        else
            grep -qE '^deb(-src)?\s.*(debian\.org|debian-security)\S*\s+\S+\s+.*\bmain\b' "$f" || continue
            ! grep -qE '^deb\s.*(debian\.org|debian-security).*\bcontrib\b' "$f" || continue
            [[ -f "$f.b1n-orig" ]] || cp -a "$f" "$f.b1n-orig"
            sed -i -E '/^deb(-src)?\s.*(debian\.org|debian-security)/{/\bcontrib\b/!s/\bmain\b/main contrib/}' "$f"
        fi
        changed=1; ok "contrib ligada em $f"
    done
    [[ $changed -eq 0 ]] || apt_update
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
    local desk=(gnome-shell-extensions gnome-shell-extension-dashtodock
        gnome-shell-extension-appindicator gnome-shell-extension-prefs gnome-tweaks nautilus)
    local what="extensões do GNOME (User Themes, Dash to Dock, AppIndicator)"
    if [[ "$(b1n_desktop)" == cinnamon ]]; then
        desk=(nemo nemo-python cinnamon-l10n)
        what="Nemo"
    elif b1n_is_zorin; then
        # Zorin OS (Ubuntu 24.04): a bandeja já vem (Zorin AppIndicator); a
        # Dash to Dock vem do universe do Ubuntu, instalada à parte para um
        # conflito com pacotes do Zorin não derrubar a etapa inteira.
        desk=(gnome-shell-extensions gnome-shell-extension-prefs gnome-tweaks nautilus)
        what="extensões do GNOME (User Themes, Dash to Dock)"
        if ! pkg_installed gnome-shell-extension-dashtodock; then
            apt_install_available gnome-shell-extension-dashtodock \
                || warn "Dash to Dock não instalada pelo apt; instale pelo Gerenciador de Extensões"
        fi
    fi
    # Adwaita Sans: no Debian 13 o pacote é fonts-adwaita-sans; fonts-adwaita
    # (metapacote) só existe em versões mais novas. A Inter é a reserva.
    local adw=() a
    for a in fonts-adwaita-sans fonts-adwaita-mono fonts-adwaita; do pkg_available "$a" && adw+=("$a"); done
    [[ ${#adw[@]} -gt 0 ]] || adw=(fonts-inter)
    apt_install_available \
        curl wget gpg ca-certificates apt-transport-https \
        fontconfig libglib2.0-bin dconf-cli \
        fonts-jetbrains-mono "${adw[@]}" fonts-cantarell fonts-dejavu-core \
        papirus-icon-theme elementary-xfce-icon-theme adwaita-icon-theme dbus-bin python3 \
        "${desk[@]}" gnome-terminal qt5ct qt6ct
    local missing=() p
    for p in fonts-jetbrains-mono; do pkg_installed "$p" || missing+=("$p"); done
    if [[ ${#missing[@]} -gt 0 ]]; then
        warn "não instalados: ${missing[*]}"
        return 1
    fi
    fc-cache -f >/dev/null 2>&1 || true
    ok "pacotes base, fontes, $what, GNOME Terminal e qt5ct/qt6ct"
}

# Fontes para documentos: PDFs e arquivos do Office aparecem com as fontes
# certas (ou com substitutas de mesma métrica, que não mudam a paginação).
#   Microsoft: Arial, Times New Roman, Courier New, Verdana, Georgia, Trebuchet,
#              Tahoma (ttf-mscorefonts-installer; baixa do site original e
#              aceita a licença da Microsoft)
#   substitutas: Liberation (Arial/Times/Courier), Carlito (Calibri),
#              Caladea (Cambria)
#   Google:    Noto, Roboto, Open Sans, Lato, Montserrat
step_documentos() {
    apt_updated || apt_update
    if [[ "$(b1n_distro)" == debian ]] && ! pkg_available ttf-mscorefonts-installer; then
        contrib_enable
    fi
    apt_install_available fonts-liberation2 fonts-liberation fonts-crosextra-carlito fonts-crosextra-caladea \
        fonts-noto-core fonts-noto-mono fonts-noto-color-emoji fonts-roboto fonts-open-sans fonts-lato fonts-montserrat
    local ms=""
    if pkg_available ttf-mscorefonts-installer; then
        echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" | debconf-set-selections
        if apt-get install -y --no-install-recommends ttf-mscorefonts-installer \
           && fc-list : family 2>/dev/null | grep -qi '^Arial'; then
            ms="Microsoft (Arial, Times New Roman, Verdana…) · "
        else
            warn "fontes da Microsoft não baixadas (site fora do ar?): rode de novo depois com --only documentos"
        fi
    else
        warn "ttf-mscorefonts-installer indisponível: ficam as substitutas de mesma métrica (Liberation)"
    fi
    fc-cache -f >/dev/null 2>&1 || true
    ok "${ms}Liberation, Carlito (Calibri), Caladea (Cambria), Noto, Roboto, Open Sans, Lato e Montserrat"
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

# O HopToDesk desenha a própria interface (Sciter) e não segue o tema GTK;
# a moldura da janela já é a do sistema. O que dá para acertar é o tema
# escuro dele (allow-darktheme), ligado aqui na configuração do serviço (root,
# no .deb) e na do usuário. O serviço guarda a configuração na memória, então
# fica parado durante a troca.
hoptodesk_tema() {
    local tema="$B1N_PROJECT_ROOT/scripts/lib/hoptodesk_tema.py" home="" arqs=() a servico=0
    [[ -n "$TARGET_USER" && "$TARGET_USER" != root ]] && home="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    if pkg_installed hoptodesk; then
        arqs+=(/root/.config/hoptodesk/HopToDesk2.toml)
        [[ -n "$home" ]] && arqs+=("$home/.config/hoptodesk/HopToDesk2.toml")
    fi
    if [[ -n "$home" ]] && have flatpak && flatpak info --system com.hoptodesk.HopToDesk >/dev/null 2>&1; then
        arqs+=("$home/.var/app/com.hoptodesk.HopToDesk/config/hoptodesk/HopToDesk2.toml")
    fi
    (( ${#arqs[@]} )) || return 0
    if have systemctl && systemctl is-active --quiet hoptodesk 2>/dev/null; then
        systemctl stop hoptodesk && servico=1
    fi
    for a in "${arqs[@]}"; do
        # na pasta pessoal grava como o próprio usuário (nada fica do root)
        if [[ -n "$home" && "$a" == "$home"/* ]]; then
            runuser -u "$TARGET_USER" -- python3 "$tema" "$a" Y
        else
            python3 "$tema" "$a" Y
        fi || warn "não gravou o tema escuro em $a"
    done
    (( servico )) && systemctl start hoptodesk
    ok "HopToDesk com o tema escuro dele (a interface não segue o tema GTK)"
    if pgrep -x hoptodesk -u "${TARGET_USER:-root}" >/dev/null 2>&1; then
        log "  feche e abra o HopToDesk para ver o tema escuro"
    fi
}

step_hoptodesk() {
    if pkg_installed hoptodesk; then ok "hoptodesk já instalado (.deb)"; hoptodesk_tema; return 0; fi
    if have flatpak && flatpak info --system com.hoptodesk.HopToDesk >/dev/null 2>&1; then
        ok "HopToDesk já instalado (Flathub)"; hoptodesk_tema; return 0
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
    hoptodesk_tema
}

# OpenCode: agente de programação com IA no terminal. Binário oficial da
# release do GitHub (anomalyco/opencode, o antigo sst/opencode), conferido com
# o SHA256SUMS da mesma release, em /usr/local/bin. Rodar de novo atualiza.
OPENCODE_REPO="https://github.com/anomalyco/opencode"
OPENCODE_BIN=/usr/local/bin/opencode
# a última versão: o redirecionamento de latest/download aponta para download/vX.Y.Z/
opencode_tag() {
    local tag
    tag="$(curl -fsSI -o /dev/null -w '%{redirect_url}' "$OPENCODE_REPO/releases/latest/download/SHA256SUMS")"
    tag="${tag%/SHA256SUMS}"; tag="${tag##*/}"
    [[ "$tag" =~ ^v[0-9] ]] || return 1
    printf '%s' "$tag"
}
step_opencode() {
    local asset tag atual esperado obtido
    case "$ARCH" in
        amd64)
            asset=opencode-linux-x64.tar.gz
            # CPUs sem AVX2 precisam da build "baseline"
            grep -qw avx2 /proc/cpuinfo 2>/dev/null || asset=opencode-linux-x64-baseline.tar.gz ;;
        arm64) asset=opencode-linux-arm64.tar.gz ;;
        *) warn "OpenCode só tem build amd64/arm64 (arch: $ARCH)"; set_result "n/a"; return 0 ;;
    esac
    tag="$(opencode_tag)" || { warn "OpenCode: não achei a última versão no GitHub"; return 1; }
    if [[ -x "$OPENCODE_BIN" ]]; then
        # "opencode v2.6.4" (ou só "2.6.4", conforme a versão)
        atual="$("$OPENCODE_BIN" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
        if [[ -n "$atual" && "v$atual" == "$tag" ]]; then
            ok "OpenCode $atual já instalado e em dia"; return 0
        fi
    fi
    curl -fsSL -o "$WORKDIR/opencode.tar.gz" "$OPENCODE_REPO/releases/download/$tag/$asset"
    curl -fsSL -o "$WORKDIR/opencode.sums" "$OPENCODE_REPO/releases/download/$tag/SHA256SUMS"
    esperado="$(awk -v a="$asset" '$2 == a || $2 == "*" a { print $1; exit }' "$WORKDIR/opencode.sums")"
    obtido="$(sha256sum "$WORKDIR/opencode.tar.gz" | cut -d' ' -f1)"
    if [[ -z "$esperado" || "$esperado" != "$obtido" ]]; then
        warn "OpenCode: o SHA-256 do download não confere com o SHA256SUMS da release; nada instalado"
        return 1
    fi
    mkdir -p "$WORKDIR/opencode"
    tar -xzf "$WORKDIR/opencode.tar.gz" -C "$WORKDIR/opencode" opencode
    install -m 0755 "$WORKDIR/opencode/opencode" "$OPENCODE_BIN"
    ok "OpenCode $tag em $OPENCODE_BIN (SHA-256 conferido) · use: opencode"
}

# OpenCode Desktop: o mesmo agente numa janela própria (motor Chromium, com
# barra de título própria, por isso é opcional como os apps Electron). .deb
# oficial da mesma release, conferido com o SHA256SUMS. O pacote (nome
# "opencode") põe a janela em /usr/bin/opencode; no terminal, `opencode`
# continua sendo o agente de /usr/local/bin, que vem antes no PATH.
step_opencode-desktop() {
    local asset tag atual esperado obtido deb="$WORKDIR/opencode-desktop.deb"
    case "$ARCH" in
        amd64) asset=opencode-desktop-linux-amd64.deb ;;
        arm64) asset=opencode-desktop-linux-arm64.deb ;;
        *) warn "OpenCode Desktop só tem build amd64/arm64 (arch: $ARCH)"; set_result "n/a"; return 0 ;;
    esac
    tag="$(opencode_tag)" || { warn "OpenCode Desktop: não achei a última versão no GitHub"; return 1; }
    atual="$(dpkg-query -W -f='${Version}' opencode 2>/dev/null || true)"
    if [[ -n "$atual" && "v$atual" == "$tag" ]]; then
        ok "OpenCode Desktop $atual já instalado e em dia"; return 0
    fi
    curl -fsSL -o "$deb" "$OPENCODE_REPO/releases/download/$tag/$asset"
    curl -fsSL -o "$WORKDIR/opencode-desktop.sums" "$OPENCODE_REPO/releases/download/$tag/SHA256SUMS"
    esperado="$(awk -v a="$asset" '$2 == a || $2 == "*" a { print $1; exit }' "$WORKDIR/opencode-desktop.sums")"
    obtido="$(sha256sum "$deb" | cut -d' ' -f1)"
    if [[ -z "$esperado" || "$esperado" != "$obtido" ]]; then
        warn "OpenCode Desktop: o SHA-256 do download não confere com o SHA256SUMS da release; nada instalado"
        return 1
    fi
    apt-get install -y "$deb"
    ok "OpenCode Desktop $tag instalado (SHA-256 conferido) · abra pelo menu: OpenCode"
}

step_discord() { flatpak_app com.discordapp.Discord; }
step_teams()   { flatpak_app com.github.IsmaelMartinez.teams_for_linux; }
step_spotify() { flatpak_app com.spotify.Client; }

# Apps que saíram da instalação: o Discord e o WhatsApp agora são apps web
# (scripts/webapps.sh) e o Spot deixou de ser instalado. Se uma versão
# anterior os instalou, saem aqui.
B1N_OBSOLETOS=("so.libdb.dissent|Dissent" "com.ktechpit.whatsie|Whatsie" "dev.alextren.Spot|Spot")
step_obsoletos() {
    have flatpak || { set_result "nada a remover"; return 0; }
    local e id nome feitos=()
    for e in "${B1N_OBSOLETOS[@]}"; do
        id="${e%%|*}"; nome="${e#*|}"
        flatpak info --system "$id" >/dev/null 2>&1 || continue
        flatpak uninstall --system -y --noninteractive "$id"
        ok "$nome removido"
        feitos+=("$nome")
    done
    if [[ ${#feitos[@]} -gt 0 ]]; then set_result "removidos: ${feitos[*]}"; else set_result "nada a remover"; fi
}

# Telegram: o binário oficial (tarball em ~/.local/share/TelegramDesktop) ou o
# pacote telegram-desktop contam como já instalado.
step_telegram() {
    local home=""
    [[ -n "$TARGET_USER" ]] && home="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    if pkg_installed telegram-desktop || { [[ -n "$home" ]] && [[ -x "$home/.local/share/TelegramDesktop/Telegram" ]]; }; then
        ok "Telegram já instalado fora do Flathub; mantido"; return 0
    fi
    flatpak_app org.telegram.desktop
    # A opção fica nas configurações do próprio Telegram (arquivo binário):
    log "  Telegram: para a moldura reta do sistema, ative em Configurações › Avançado › \"Usar moldura de janela do sistema\""
}

# Notas adesivas: Sticky Notes (GTK4/libadwaita, feito para o GNOME; segue o
# modo escuro e guarda as notas sozinho). Pacote do Flathub.
step_notas() {
    flatpak_app com.vixalien.sticky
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
#     mudar): tema do sistema (GTK b1n-dark), abas na barra de título e
#     userChrome liberado. O Debian empacota o firefox-esr,
#     que lê /etc/firefox-esr/policies; o Firefox da Mozilla lê
#     /etc/firefox/policies. Grava nos dois.
#   Chrome: initial_preferences (vale para perfis novos): tema GTK (b1n-dark)
#     e abas na barra de título. Perfis existentes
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
# Cinnamon: Chrome e Firefox usam a barra de título do sistema, para o Muffin
# desenhar a mesma moldura reta de 1 px das outras janelas (as molduras
# próprias dos dois navegadores têm cantos arredondados).
b1n_cinnamon_frame() { # destino json-de-ajuste
    [[ "$(b1n_desktop)" == cinnamon ]] || return 0
    local tmp; tmp="$(mktemp)"
    printf '%s\n' "$2" > "$tmp"
    python3 "$B1N_PROJECT_ROOT/scripts/lib/profile_tools.py" json-merge "$1" "$tmp"
    rm -f "$tmp"
}
firefox_present() {
    pkg_installed firefox-esr || pkg_installed firefox || [[ -x /usr/lib/firefox-esr/firefox-esr || -x /usr/lib/firefox/firefox ]] \
        || [[ -x /snap/bin/firefox ]]
}
step_browsers() {
    local done_any=0 d
    if firefox_present; then
        for d in "${FF_POLICY_DIRS[@]}"; do
            b1n_json_merge_owned "$d/policies.json" "$B1N_PROJECT_ROOT/configs/apps/firefox-policies.json"
            b1n_cinnamon_frame "$d/policies.json" '{"policies":{"Preferences":{"browser.tabs.inTitlebar":{"Value":0,"Status":"default"}}}}'
        done
        ok "Firefox: tema do sistema e $([[ "$(b1n_desktop)" == cinnamon ]] && echo 'barra do sistema' || echo 'abas na barra de título') (${FF_POLICY_DIRS[*]})"
        done_any=1
    else
        log "Firefox não instalado"
    fi
    if pkg_installed google-chrome-stable; then
        b1n_json_merge_owned "$CHROME_INITIAL" "$B1N_PROJECT_ROOT/configs/apps/chrome-initial-preferences.json"
        b1n_cinnamon_frame "$CHROME_INITIAL" '{"browser":{"custom_chrome_frame":false}}'
        ok "Chrome: perfis novos com tema GTK (b1n-dark) e $([[ "$(b1n_desktop)" == cinnamon ]] && echo 'barra do sistema' || echo 'abas na barra de título')"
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
# de login e sem sessão aberta). Fechar a tampa BLOQUEIA a sessão, sem
# suspender, na tomada e na bateria; com monitor externo não faz nada (dá
# para trabalhar só no monitor). Não suspende por inatividade. Suspender pelo
# menu continua funcionando. Perfil de energia: alto desempenho
# (power-profiles-daemon, guardado entre reinícios). A parte da sessão (tela
# que não apaga, sem suspensão por inatividade) é do apply-gnome.sh.
# Remover: --remove power (volta a tampa e o perfil equilibrado)
LOGIND_CONF=/etc/systemd/logind.conf.d/90-b1n-lid.conf
step_power() {
    install -d -m 0755 "$(dirname "$LOGIND_CONF")"
    cat > "$LOGIND_CONF" <<'CONF'
# b1n-dark (gerado por setup-apps.sh; remova com --remove power)
# Fechar a tampa do notebook bloqueia a tela (não suspende, não hiberna e
# não desliga). Com monitor externo ligado, fechar a tampa não faz nada.
[Login]
HandleLidSwitch=lock
HandleLidSwitchExternalPower=lock
HandleLidSwitchDocked=ignore
IdleAction=ignore
CONF
    chmod 0644 "$LOGIND_CONF"
    # o logind relê a configuração com SIGHUP, sem derrubar as sessões
    systemctl kill -s HUP systemd-logind 2>/dev/null || true
    ok "tampa fechada: bloqueia a tela, sem suspender (na tomada e na bateria) · com monitor externo: nada"

    # alto desempenho: o power-profiles-daemon guarda o perfil e o repõe ao ligar
    if ! have powerprofilesctl; then
        apt_update
        apt_install_available power-profiles-daemon || true
        systemctl enable --now power-profiles-daemon 2>/dev/null || true
    fi
    if ! have powerprofilesctl; then
        warn "power-profiles-daemon indisponível: perfil de energia não mudou"
    elif powerprofilesctl list 2>/dev/null | grep -q 'performance:'; then
        if powerprofilesctl set performance 2>/dev/null; then
            ok "perfil de energia: alto desempenho (fica assim após reiniciar; troque no menu do canto)"
        else
            warn "não consegui ligar o alto desempenho (powerprofilesctl set performance)"
        fi
    else
        warn "este notebook não oferece o perfil de alto desempenho; fica o equilibrado"
    fi
}
power_restore() {
    rm -f "$LOGIND_CONF"
    systemctl kill -s HUP systemd-logind 2>/dev/null || true
    have powerprofilesctl && powerprofilesctl set balanced 2>/dev/null || true
}

# Instalações antigas (Xfce) gravavam o toque no Xorg; no GNOME ele vem do
# GSettings (apply-gnome.sh e a tela de login abaixo). --remove input apaga.
XORG_INPUT_CONF=/etc/X11/xorg.conf.d/40-b1n-touchpad.conf
input_restore() { rm -f "$XORG_INPUT_CONF"; }

# Tela de login (GDM): modo escuro, destaque branco-gelo, Adwaita Sans, relógio de
# 24 h e toque para clicar no touchpad, pelo banco de dados "gdm" do dconf.
# O fundo da tela de login faz parte do tema do Shell do GDM e não muda por
# aqui. Remover: --remove login
GDM_DB_DIR=/etc/dconf/db/gdm.d
GDM_CONF=$GDM_DB_DIR/90-b1n-dark
GDM_PROFILE=/etc/dconf/profile/gdm
# LightDM (Debian Cinnamon e Linux Mint): greeter GTK escuro e reto, Adwaita Sans, 24 h e o
# fundo Europa. O tema b1n fica na pasta do usuário, que o greeter não lê:
# usa o Adwaita-dark, e o fundo é copiado para /usr/share/backgrounds.
LIGHTDM_GTK_CONF=/etc/lightdm/lightdm-gtk-greeter.conf.d/90-b1n-dark.conf
LIGHTDM_BG=/usr/share/backgrounds/b1n-dark/b1n-dark-1920x1080.jpg
# slick-greeter (o greeter do Linux Mint e do Debian 13 com o Cinnamon): lê um só
# arquivo, /etc/lightdm/slick-greeter.conf. Um arquivo que já existia é
# guardado em .b1n-orig e volta no --remove login.
SLICK_CONF=/etc/lightdm/slick-greeter.conf
step_login_slick() {
    local font; font="$(b1n_ui_font) 11"
    if [[ -f "$SLICK_CONF" && ! -f "$SLICK_CONF.b1n-orig" ]] && ! grep -q 'b1n dark' "$SLICK_CONF"; then
        cp -a "$SLICK_CONF" "$SLICK_CONF.b1n-orig"
    fi
    cat > "$SLICK_CONF" <<CONF
# b1n dark (gerenciado por debian-cinnamon-b1n-dark; --remove login restaura)
[Greeter]
background=$LIGHTDM_BG
background-color=#161618
draw-user-backgrounds=false
draw-grid=false
theme-name=Adwaita-dark
icon-theme-name=Papirus-Dark
font-name=$font
clock-format=%a %d %b  %H:%M
show-hostname=false
xft-antialias=true
xft-hintstyle=hintslight
xft-rgba=rgb
CONF
    chmod 0644 "$SLICK_CONF"
    ok "tela de login (slick-greeter) escura, $font, 24 h e fundo Europa (vale no próximo login)"
}
step_login_lightdm() {
    if ! pkg_installed lightdm-gtk-greeter && ! pkg_installed slick-greeter; then
        log "nenhum greeter do LightDM instalado; tela de login mantida"
        set_result "n/a"; return 0
    fi
    install -D -m 0644 "$B1N_PROJECT_ROOT/gnome/wallpaper/b1n-dark-1920x1080.jpg" "$LIGHTDM_BG"
    if pkg_installed slick-greeter; then step_login_slick; fi
    pkg_installed lightdm-gtk-greeter || return 0
    install -d -m 0755 "$(dirname "$LIGHTDM_GTK_CONF")"
    cat > "$LIGHTDM_GTK_CONF" <<CONF
# b1n dark (gerenciado por debian-cinnamon-b1n-dark; --remove login apaga)
[greeter]
theme-name = Adwaita-dark
icon-theme-name = Papirus-Dark
font-name = $(b1n_ui_font) 11
background = $LIGHTDM_BG
user-background = false
clock-format = %a %d %b  %H:%M
indicators = ~host;~spacer;~clock;~spacer;~session;~a11y;~power
CONF
    chmod 0644 "$LIGHTDM_GTK_CONF"
    ok "tela de login (lightdm-gtk-greeter) escura, $(b1n_ui_font), 24 h e fundo Europa (vale no próximo login)"
}

step_login() {
    if [[ "$(b1n_desktop)" == cinnamon ]] && ! pkg_installed gdm3; then
        step_login_lightdm; return
    fi
    if ! pkg_installed gdm3; then
        log "GDM não instalado; tela de login mantida"; set_result "n/a"; return 0
    fi
    if [[ ! -f "$GDM_PROFILE" && ! -f /usr/share/dconf/profile/gdm ]]; then
        install -d -m 0755 "$(dirname "$GDM_PROFILE")"
        printf 'user-db:user\nsystem-db:gdm\nfile-db:/usr/share/gdm/greeter-dconf-defaults\n' > "$GDM_PROFILE"
        : > "$GDM_PROFILE.b1n-created"
    fi
    install -d -m 0755 "$GDM_DB_DIR"
    local gfont; gfont="$(b1n_ui_font) $(b1n_ui_size)"
    cat > "$GDM_CONF" <<CONF
# b1n-dark (gerado por setup-apps.sh; remova com --remove login)
[org/gnome/desktop/interface]
color-scheme='prefer-dark'
accent-color='slate'
font-name='$gfont'
clock-format='24h'
clock-show-weekday=true
show-battery-percentage=true

[org/gnome/desktop/peripherals/touchpad]
tap-to-click=true
tap-and-drag=true

[org/gnome/settings-daemon/plugins/power]
sleep-inactive-ac-type='nothing'
sleep-inactive-battery-type='nothing'
CONF
    chmod 0644 "$GDM_CONF"
    dconf update
    if [[ -f /etc/X11/default-display-manager ]] && ! grep -q gdm /etc/X11/default-display-manager; then
        warn "o gerenciador de login padrão é $(cat /etc/X11/default-display-manager); vale quando o GDM estiver em uso (sudo dpkg-reconfigure gdm3)"
    fi
    ok "tela de login GDM escura, $gfont, 24 h e toque para clicar (vale no próximo login)"
}
login_restore() {
    if [[ -f "$SLICK_CONF.b1n-orig" ]]; then mv -f "$SLICK_CONF.b1n-orig" "$SLICK_CONF"
    elif grep -qs 'b1n dark' "$SLICK_CONF"; then rm -f "$SLICK_CONF"; fi
    rm -f "$LIGHTDM_GTK_CONF" "$LIGHTDM_BG"
    rmdir "$(dirname "$LIGHTDM_BG")" "$(dirname "$LIGHTDM_GTK_CONF")" 2>/dev/null || true
    rm -f "$GDM_CONF"
    if [[ -f "$GDM_PROFILE.b1n-created" ]]; then rm -f "$GDM_PROFILE" "$GDM_PROFILE.b1n-created"; fi
    have dconf && dconf update 2>/dev/null || true
    # tela de login das instalações antigas (LightDM)
    rm -f /usr/share/lightdm/lightdm-gtk-greeter.conf.d/90-b1n-dark.conf
    rm -rf /usr/share/backgrounds/b1n-dark /usr/share/themes/b1n-dark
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
        # dissent e whatsie saíram da instalação (Discord e WhatsApp são apps
        # web); a remoção fica para quem os instalou numa versão anterior
        dissent)   flatpak uninstall --system -y --noninteractive so.libdb.dissent ;;
        spot)      flatpak uninstall --system -y --noninteractive dev.alextren.Spot ;;
        discord)   flatpak uninstall --system -y --noninteractive com.discordapp.Discord ;;
        teams)     flatpak uninstall --system -y --noninteractive com.github.IsmaelMartinez.teams_for_linux ;;
        whatsie)   flatpak uninstall --system -y --noninteractive com.ktechpit.whatsie ;;
        spotify)   flatpak uninstall --system -y --noninteractive com.spotify.Client ;;
        telegram)  flatpak uninstall --system -y --noninteractive org.telegram.desktop ;;
        notas)     flatpak uninstall --system -y --noninteractive com.vixalien.sticky ;;
        obs)       flatpak uninstall --system -y --noninteractive com.obsproject.Studio ;;
        chatgpt)   apt-get remove -y chatgpt ;;
        claude)    apt-get remove -y claude-desktop ;;   # o pacote remove o próprio repositório
        opencode)  rm -f /usr/local/bin/opencode ;;   # as configurações ficam em ~/.config/opencode
        opencode-desktop) apt-get remove -y opencode ;;
        login|sddm) login_restore ;;
        browsers)  browsers_restore ;;
        power)     power_restore ;;
        input)     input_restore ;;
        contrib)   contrib_restore ;;
        documentos) apt-get remove -y ttf-mscorefonts-installer ;;   # as outras são usadas por outros apps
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
# o aviso de sair e entrar só vale quando o Wireshark ou o Flatpak rodaram
if [[ ${RESULT[wireshark]:-} == ok || ${RESULT[flatpak]:-} == ok ]]; then
    echo "  Faça logout/login para aplicar o grupo wireshark e as permissões do Flatpak."
fi

exit $(( ${#FAILED[@]} > 0 ))
