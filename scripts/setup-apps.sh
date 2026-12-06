#!/usr/bin/env bash
# ==========================================================================
# b1n dark — provisionamento pós-instalação do Debian (idempotente).
#
#   1. apt update && apt full-upgrade + pacotes base e fontes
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
#        Repositório oficial   plank-reloaded (dock; fallback: plank do APT)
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
#         claude dock
#         cli (git, curl, wget, gh, whois) · mint (tela de login do Linux Mint)
#
# Variáveis: HOPTODESK_DEB_URL, CHATGPT_DEB_URL (URLs dos .deb oficiais)
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ALL_STEPS=(system base cli flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt claude dock mint)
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

if [[ $EUID -ne 0 ]]; then
    log "Elevando privilégios com sudo…"
    exec sudo --preserve-env=HOPTODESK_DEB_URL,CHATGPT_DEB_URL bash "$0" "${ORIG_ARGS[@]}" --target-user "${TARGET_USER:-$USER}"
fi

check_debian
have apt-get || die "apt-get não encontrado: este script é para Debian."
export DEBIAN_FRONTEND=noninteractive
ARCH="$(dpkg --print-architecture)"
WORKDIR="$(mktemp -d /tmp/b1n-setup.XXXXXX)"
trap 'rm -rf "$WORKDIR"' EXIT

declare -A RESULT=()
APT_UPDATED=0

# ------------------------------------------------------------- helpers ---
want() {
    local s="$1"
    [[ -n "$ONLY" && "$ONLY" != *",$s,"* ]] && return 1
    [[ -n "$SKIP" && "$SKIP" == *",$s,"* ]] && return 1
    return 0
}

apt_update() { apt-get update -qq; APT_UPDATED=1; }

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
        flatpak install --system -y --noninteractive flathub "$id"
        ok "$id instalado (Flathub)"
    fi
}

run_step() {
    local name="$1"
    want "$name" || { RESULT[$name]="pulado"; return 0; }
    step "Etapa: $name"
    if "step_$name"; then
        RESULT[$name]="${RESULT[$name]:-ok}"
    else
        RESULT[$name]="FALHOU"
        warn "etapa '$name' falhou; continuando com as demais."
    fi
}

# --------------------------------------------------------------- etapas ---
step_system() {
    apt_update
    if [[ $DO_UPGRADE -eq 1 ]]; then
        apt-get full-upgrade -y
        ok "sistema atualizado"
    else
        log "full-upgrade pulado (--no-upgrade)"
    fi
}

step_base() {
    [[ $APT_UPDATED -eq 1 ]] || apt_update
    apt_install_available \
        curl wget gpg ca-certificates apt-transport-https software-properties-common \
        fontconfig libglib2.0-bin dconf-cli \
        fonts-jetbrains-mono fonts-ibm-plex fonts-inter fonts-dejavu-core \
        papirus-icon-theme breeze-icon-theme qt5ct qt6ct
    local missing=() p
    for p in fonts-ibm-plex fonts-jetbrains-mono qt5ct; do pkg_installed "$p" || missing+=("$p"); done
    if [[ ${#missing[@]} -gt 0 ]]; then
        warn "não instalados: ${missing[*]}"
        return 1
    fi
    fc-cache -f >/dev/null 2>&1 || true
    ok "pacotes base, fontes e integração Qt (qt5ct/qt6ct)"
}

step_cli() {
    [[ $APT_UPDATED -eq 1 ]] || apt_update
    apt_install_available git curl wget gh whois
    local missing=() p
    for p in git curl wget gh whois; do pkg_installed "$p" || missing+=("$p"); done
    if [[ ${#missing[@]} -gt 0 ]]; then warn "não instalados: ${missing[*]}"; return 1; fi
    ok "git, curl, wget, gh e whois"
}

step_flatpak() {
    [[ $APT_UPDATED -eq 1 ]] || apt_update
    apt_install_available flatpak xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-xapp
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
    if [[ "$ARCH" != amd64 ]]; then warn "Google Chrome só tem build amd64 (arch: $ARCH)"; RESULT[chrome]="n/a"; return 0; fi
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
    apt_update
    apt-get install -y code
}

step_dbeaver() {
    if ! repo_configured "dbeaver.io/debs/dbeaver-ce"; then
        install_keyring https://dbeaver.io/debs/dbeaver.gpg.key /usr/share/keyrings/dbeaver.gpg
        echo "deb [signed-by=/usr/share/keyrings/dbeaver.gpg] https://dbeaver.io/debs/dbeaver-ce /" \
            > /etc/apt/sources.list.d/dbeaver.list
        ok "repositório DBeaver configurado"
    fi
    apt_update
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
        flatpak_app com.hoptodesk.HopToDesk && RESULT[hoptodesk]="ok (Flathub)"
    fi
}

step_discord() { flatpak_app com.discordapp.Discord; }
step_teams()   { flatpak_app com.github.IsmaelMartinez.teams_for_linux; }
step_whatsie() { flatpak_app com.ktechpit.whatsie; }
step_spotify() { flatpak_app com.spotify.Client; }

# Dock: Plank Reloaded (continuação mantida do Plank, foco no Cinnamon), pelo
# repositório APT do mantenedor (zquestz). Chave conferida pela impressão
# digital antes de ser gravada. Só amd64; em outras arquiteturas ou se o
# repositório falhar, cai para o plank original da distribuição. O layout
# (barra superior + dock) é aplicado por usuário com apply-layout.sh --mac.
PLANK_RELOADED_FPR=B6DE3514E07E30BB5F408D74E49B7E0000228DDD
PLANK_RELOADED_URL="${PLANK_RELOADED_URL:-https://zquestz.github.io/ppa}"
step_dock() {
    if pkg_installed plank-reloaded; then ok "Plank Reloaded já instalado (atualiza pelo apt)"; return 0; fi
    if [[ "$ARCH" == amd64 ]] && dock_reloaded_repo; then
        apt_update
        # conflita com o plank original: o apt troca um pelo outro
        if apt-get install -y plank-reloaded; then
            ok "Plank Reloaded instalado"; return 0
        fi
        warn "falha ao instalar plank-reloaded; usando o plank da distribuição"
    elif [[ "$ARCH" != amd64 ]]; then
        log "Plank Reloaded só tem build amd64 (arch: $ARCH); usando o plank da distribuição"
    fi
    apt_install_available plank
    pkg_installed plank && RESULT[dock]="ok (plank original)"
    pkg_installed plank
}

dock_reloaded_repo() {
    local flavor=debian key=/usr/share/keyrings/zquestz-archive-keyring.gpg got
    # Linux Mint e Ubuntu usam os pacotes ubuntu; Debian puro, os debian
    if [[ -r /etc/os-release ]] && grep -qE '^(ID=ubuntu|ID_LIKE=.*ubuntu|UBUNTU_CODENAME=.+)' /etc/os-release; then
        flavor=ubuntu
    fi
    repo_configured "$PLANK_RELOADED_URL/$flavor" && return 0
    if ! curl -fsSL -o "$WORKDIR/zquestz.asc" "$PLANK_RELOADED_URL/$flavor/KEY.gpg"; then
        warn "não foi possível baixar a chave do Plank Reloaded"; return 1
    fi
    got="$(GNUPGHOME="$WORKDIR" gpg --batch --show-keys --with-colons "$WORKDIR/zquestz.asc" 2>/dev/null \
           | awk -F: '/^fpr/ {print $10; exit}')"
    if [[ "$got" != "$PLANK_RELOADED_FPR" ]]; then
        warn "chave do Plank Reloaded com impressão digital inesperada (${got:-vazia}); repositório não configurado"
        return 1
    fi
    install -d -m 0755 /usr/share/keyrings
    gpg --batch --yes --dearmor -o "$key" "$WORKDIR/zquestz.asc"
    chmod 0644 "$key"
    echo "deb [arch=amd64 signed-by=$key] $PLANK_RELOADED_URL/$flavor ./" > /etc/apt/sources.list.d/zquestz.list
    APT_UPDATED=0
    ok "repositório do Plank Reloaded configurado ($flavor, chave $PLANK_RELOADED_FPR)"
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
}

# OBS Studio: o Flathub é a distribuição Linux oficial recomendada pelo projeto
step_obs() {
    if pkg_installed obs-studio; then ok "obs-studio já instalado (apt); mantido"; return 0; fi
    flatpak_app com.obsproject.Studio
}

# ChatGPT (OpenAI): .deb oficial, que registra o próprio repositório de atualização.
# Suporte oficial: Ubuntu 24.04+ (Linux Mint 22+) e Debian 13+, amd64/arm64.
step_chatgpt() {
    if pkg_installed chatgpt; then ok "ChatGPT já instalado (atualiza pelo apt)"; return 0; fi
    case "$ARCH" in amd64|arm64) ;; *) warn "ChatGPT só tem build amd64/arm64 (arch: $ARCH)"; RESULT[chatgpt]="n/a"; return 0 ;; esac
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
    case "$ARCH" in amd64|arm64) ;; *) warn "Claude só tem build amd64/arm64 (arch: $ARCH)"; RESULT[claude]="n/a"; return 0 ;; esac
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
    apt_update
    apt-get install -y claude-desktop
}

# Linux Mint / LightDM: tela de login (slick-greeter) com o tema b1n.
SLICK_CONF=/etc/lightdm/slick-greeter.conf
step_mint() {
    if [[ ! -e /usr/sbin/slick-greeter && ! -e /usr/share/xgreeters/slick-greeter.desktop ]]; then
        log "slick-greeter não encontrado (não é Linux Mint/LightDM); tela de login mantida"
        RESULT[mint]="n/a"; return 0
    fi
    # o greeter roda como usuário lightdm e só enxerga temas do sistema
    rm -rf /usr/share/themes/b1n-dark.new
    cp -a "$B1N_PROJECT_ROOT/themes/b1n-dark" /usr/share/themes/b1n-dark.new
    touch /usr/share/themes/b1n-dark.new/.b1n-greeter
    rm -rf /usr/share/themes/b1n-dark
    mv /usr/share/themes/b1n-dark.new /usr/share/themes/b1n-dark
    [[ -f "$SLICK_CONF.b1n-orig" || ! -f "$SLICK_CONF" ]] || cp -a "$SLICK_CONF" "$SLICK_CONF.b1n-orig"
    [[ -f "$SLICK_CONF" ]] || : > "$SLICK_CONF.b1n-absent"
    local icons=Papirus-Dark kv
    [[ -d /usr/share/icons/Papirus-Dark ]] || icons=Adwaita
    for kv in "theme-name=b1n-dark" "icon-theme-name=$icons" "font-name=IBM Plex Sans 10" \
              "background-color=#121619" "background=" "draw-grid=false" "draw-user-backgrounds=false"; do
        python3 "$B1N_PROJECT_ROOT/scripts/lib/profile_tools.py" ini-set "$SLICK_CONF" Greeter "${kv%%=*}" "${kv#*=}"
    done
    ok "tela de login do Linux Mint com o tema b1n (vale no próximo login)"
}

mint_restore() {
    if [[ -f "$SLICK_CONF.b1n-orig" ]]; then mv -f "$SLICK_CONF.b1n-orig" "$SLICK_CONF"
    elif [[ -f "$SLICK_CONF.b1n-absent" ]]; then rm -f "$SLICK_CONF" "$SLICK_CONF.b1n-absent"
    fi
    [[ -f /usr/share/themes/b1n-dark/.b1n-greeter ]] && rm -rf /usr/share/themes/b1n-dark
    return 0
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
        dock)
            if pkg_installed plank-reloaded; then apt-get remove -y plank-reloaded; fi
            if pkg_installed plank; then apt-get remove -y plank; fi ;;
        mint)      mint_restore ;;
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
for s in "${ALL_STEPS[@]}"; do
    [[ "${RESULT[$s]:-}" == pulado && -n "$REMOVE" ]] && continue
    printf '  %-12s %s\n' "$s" "${RESULT[$s]:-?}"
done
for k in "${!RESULT[@]}"; do [[ $k == rm:* ]] && printf '  %-12s %s\n' "${k#rm:}" "${RESULT[$k]}"; done
echo
echo "  Faça logout/login para aplicar o grupo wireshark e as permissões do Flatpak."

for k in "${!RESULT[@]}"; do [[ "${RESULT[$k]}" == FALHOU ]] && exit 1; done
exit 0
