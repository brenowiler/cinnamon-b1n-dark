#!/usr/bin/env bash
# ==========================================================================
# b1n dark — instalação completa (aplicativos + tema), em fases.
#
#   Fase 0  Pré-verificação   Debian 13, Linux Mint 22+ ou Zorin OS 18, sessão GNOME ou Cinnamon,
#                             sudo, internet,
#                             disco. Para aqui se algo impedir a instalação.
#   Fase 1  Sistema e apps    apt update/full-upgrade, pacotes base, Flatpak,
#                             aplicativos, políticas dos navegadores, login
#   Fase 2  Apps web          ChatGPT, Claude e Outlook/Teams de cada empresa
#                             no Chrome, com a moldura do sistema (webapps.sh)
#   Fase 3  Tema              GTK, fontes, ícones, Qt, Flatpak, GNOME Shell
#                             ou Cinnamon (moldura do Muffin, painel, terminal)
#   Fase 4  Perfis dos apps   Firefox, Chrome, VS Code, Flameshot…
#   Fase 5  Conferência       verify.sh: cada item com OK / AVISO / FALHA
#
# Por padrão entram as versões que seguem o tema e a moldura do sistema
# (Dissent, Spot e apps web); as versões Electron entram com --with.
#
# Uma fase que falha não impede as seguintes (exceto a 0). No fim aparece o
# resumo por fase e o caminho do log com toda a saída.
#
# Uso: scripts/full-install.sh [opções]   (ou: ./b1n-dark-installer --full)
#   --skip-apps        pula a fase 1 (só tema e perfis)
#   --skip LISTA       pula estas etapas da fase 1 (ex.: spot,hoptodesk)
#   --with LISTA       inclui versões Electron (discord,teams,spotify,chatgpt,claude)
#   --contas LISTA     empresas do Microsoft 365 (padrão: Teknisa,Sodexo)
#   --sem-webapps      pula a fase 2
#   --no-upgrade       não roda apt full-upgrade
#   --estilo ESTILO    b1n (padrão) ou omarchy (padrão no Linux Mint): cores
#                      Europa, JetBrainsMono Nerd Font em tudo, barra reta no
#                      topo como a Waybar e dock embaixo (GNOME e Cinnamon)
#   --layout MODO      mac (padrão), omarchy (Cinnamon: topo + dock) ou keep
#   --icons TEMA       elementary-grey (padrão: formato livre, pastas cinza),
#                      papirus-grey, colloid-grey, papirus, kora, kora-grey,
#                      nordzy-teal ou nordzy
#   --yes              não pede confirmação
#   --force            continua mesmo com bloqueios na pré-verificação
# ==========================================================================
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ROOT="$B1N_PROJECT_ROOT"
B1N_ARGS=("$@")
DO_APPS=1 DO_WEB=1 WITH="" CONTAS="" SKIP="" NO_UPGRADE=0 LAYOUT=mac ICONS=elementary-grey YES=0 FORCE=0 ESTILO=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-apps)  DO_APPS=0 ;;
        --skip)       SKIP="${2:?informe a lista}"; shift ;;
        --with)       WITH="${2:?informe a lista}"; shift ;;
        --contas)     CONTAS="${2:?informe a lista}"; shift ;;
        --sem-webapps) DO_WEB=0 ;;
        --no-upgrade) NO_UPGRADE=1 ;;
        --estilo)     ESTILO="${2:?informe b1n ou omarchy}"; shift ;;
        --layout)     LAYOUT="${2:?informe mac, omarchy ou keep}"; shift ;;
        --icons)      ICONS="${2:?informe o tema}"; shift ;;
        --yes|-y)     YES=1 ;;
        --force)      FORCE=1 ;;
        -h|--help)    awk 'NR > 2 && /^# ====/ { exit } NR > 2' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Opção desconhecida: $1 (veja --help)" ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "Execute como seu usuário (sem sudo): a senha é pedida uma vez, no início."
[[ -z "$ESTILO" || $ESTILO == b1n || $ESTILO == omarchy ]] || die "--estilo aceita b1n ou omarchy."
# vale para todas as fases (a tela de login, na fase 1, já usa a fonte do estilo)
[[ -z "$ESTILO" ]] || export B1N_ESTILO="$ESTILO"

b1n_log_start full-install "${B1N_ARGS[@]}"

declare -A PH=() PT=()
PH_ORDER=()
phase() { # número título comando...
    local n="$1" title="$2" t0=$SECONDS rc=0; shift 2
    PH_ORDER+=("$title")
    printf '\n%s%s════ Fase %s · %s ════%s\n' "$_c_bold" "$_c_cyan" "$n" "$title" "$_c_off"
    "$@" || rc=$?
    PT[$title]=$((SECONDS - t0))
    if [[ $rc -eq 0 ]]; then PH[$title]=ok; else PH[$title]="FALHOU ($rc)"; fi
    return 0
}

# ------------------------------------------------- fase 0: pré-verificação ---
BLOCKERS=()
pre_ok()    { ok "$1"; }
pre_warn()  { warn "$1"; }
pre_block() { printf '%s  ✗%s %s\n' "$_c_red" "$_c_off" "$1" >&2; BLOCKERS+=("$1"); }

# URLs do arquivo Release dos repositórios configurados no apt (até 6)
apt_release_urls() {
    local f
    {
        for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.list; do
            [[ -r "$f" ]] || continue
            awk '$1=="deb" { i=2; if ($2 ~ /^\[/) { while (i<=NF && $i !~ /\]$/) i++; i++ }
                 if ($i ~ /^https?:/) print $i "/dists/" $(i+1) "/Release" }' "$f"
        done
        for f in /etc/apt/sources.list.d/*.sources; do
            [[ -r "$f" ]] || continue
            awk 'tolower($1)=="uris:" { split("", u); for (i=2;i<=NF;i++) u[i-1]=$i; n=NF-1 }
                 tolower($1)=="suites:" { for (j=1;j<=n;j++) if (u[j] ~ /^https?:/) print u[j] "/dists/" $2 "/Release" }' "$f"
        done
    } 2>/dev/null | sed 's|/*/dists/|/dists/|' | awk '!seen[$0]++' | head -n 6
}

preflight() {
    local id="" ver="" pv
    if [[ -r /etc/os-release ]]; then id="$(. /etc/os-release; echo "${ID:-}")"; ver="$(. /etc/os-release; echo "${VERSION_ID:-}")"; fi
    if [[ "$id" == debian && "$ver" == 13 ]]; then pre_ok "Debian 13 (trixie)"
    elif [[ "$id" == linuxmint ]]; then
        local mname; mname="$(. /etc/os-release; echo "${PRETTY_NAME:-Linux Mint}")"
        if [[ "$(b1n_desktop)" == cinnamon ]]; then pre_ok "$mname (edição Cinnamon)"
        else pre_warn "$mname: o b1n é feito para a edição Cinnamon (MATE e Xfce não são cobertos)"; fi
    elif [[ "$id" == zorin && "${ver%%.*}" == 18 ]]; then pre_ok "Zorin OS $ver (Ubuntu 24.04): painel do Zorin vira barra + dock do b1n, fontes do Zorin"
    elif [[ "$id" == zorin ]]; then pre_warn "Zorin OS ${ver:-?}: o projeto é testado no 18"
    elif [[ "$id" == debian ]]; then pre_warn "Debian ${ver:-testing/sid}: o projeto é testado no 13"
    else pre_warn "sistema '${id:-?}': o projeto é feito para o Debian 13"; fi

    if [[ "$(b1n_desktop)" == cinnamon ]]; then
        if [[ "${XDG_CURRENT_DESKTOP:-}" == *Cinnamon* ]] && have dconf && dconf read /org/cinnamon/desktop/interface/gtk-theme >/dev/null 2>&1; then
            pv="$(timeout 5 cinnamon --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)?' | head -1)"
            case "$pv" in
                [6-9]*) pre_ok "sessão Cinnamon $pv (${XDG_SESSION_TYPE:-?})" ;;
                *) pre_warn "Cinnamon ${pv:-?}: o tema foi feito para o Cinnamon 6" ;;
            esac
        elif [[ "${XDG_CURRENT_DESKTOP:-}" == *Cinnamon* ]]; then
            pre_block "dconf não respondeu: sudo apt install dconf-cli"
        else
            pre_block "rode dentro da sessão Cinnamon (agora: ${XDG_CURRENT_DESKTOP:-sem sessão gráfica})"
        fi
    elif [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]] && have dconf && dconf read /org/gnome/desktop/interface/gtk-theme >/dev/null 2>&1; then
        pv="$(timeout 5 gnome-shell --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)?' | head -1)"
        case "$pv" in
            4[6-9]*|5*) pre_ok "sessão GNOME $pv (${XDG_SESSION_TYPE:-?})" ;;
            *) pre_warn "GNOME ${pv:-?}: o tema foi feito para o GNOME 46–48" ;;
        esac
    elif [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]]; then
        pre_block "dconf não respondeu: sudo apt install dconf-cli"
    else
        pre_block "rode dentro de uma sessão GNOME (agora: ${XDG_CURRENT_DESKTOP:-sem sessão gráfica}); barra e dock precisam do GNOME Shell em execução"
    fi

    have python3 && pre_ok "python3" || pre_block "python3 ausente: sudo apt install python3"
    have curl && pre_ok "curl" || { [[ $DO_APPS -eq 1 ]] && pre_warn "curl ausente: será instalado na fase 1" || pre_block "curl ausente: sudo apt install curl"; }
    if [[ "$(b1n_desktop)" == cinnamon ]]; then :
    elif [[ -f /usr/share/gnome-shell/extensions/dash-to-dock@micxgx.gmail.com/metadata.json ]]; then pre_ok "dock (Dash to Dock)"
    elif [[ $DO_APPS -eq 1 ]]; then pre_warn "Dash to Dock ausente: será instalado na fase 1"
    else pre_warn "Dash to Dock ausente: sudo apt install gnome-shell-extension-dashtodock"; fi

    local avail
    avail="$(df -BG --output=avail / 2>/dev/null | tail -1 | tr -dc 0-9)"
    if [[ -n "$avail" && "$avail" -lt 4 && $DO_APPS -eq 1 ]]; then pre_warn "só ${avail} GB livres em /: os aplicativos ocupam ~3 GB"
    else pre_ok "espaço em disco (${avail:-?} GB livres em /)"; fi

    if [[ $DO_APPS -eq 1 ]]; then
        # internet: o arquivo Release de um dos repositórios do apt deste sistema
        # (os espelhos escolhidos no Mint/Ubuntu/Debian); a raiz dos servidores
        # pode recusar listagem (ex.: packages.linuxmint.com/dists/ dá 403)
        local url mhost="" urls=()
        mapfile -t urls < <(apt_release_urls)
        urls+=("https://deb.debian.org/debian/dists/stable/Release")
        for url in "${urls[@]}"; do
            if curl -fsSL --max-time 15 -o /dev/null "$url" 2>/dev/null; then
                mhost="${url#*://}"; mhost="${mhost%%/*}"; break
            fi
        done
        if [[ -n "$mhost" ]]; then pre_ok "internet ($mhost)"
        else
            mhost="${urls[0]#*://}"; mhost="${mhost%%/*}"
            pre_block "sem acesso a $mhost: confira a rede"
        fi
        if curl -fsS --max-time 15 -o /dev/null https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null; then pre_ok "Flathub acessível"
        else pre_warn "dl.flathub.org inacessível: os apps do Flathub vão falhar"; fi
        log "a senha de administrador é pedida agora, uma vez só"
        if sudo -v; then
            pre_ok "sudo"
            # mantém o sudo válido durante a instalação (sem prender a saída do log)
            ( while sleep 50; do sudo -n true 2>/dev/null || exit 0; kill -0 "$$" 2>/dev/null || exit 0; done ) >/dev/null 2>&1 &
            local keep=$!
            b1n_on_exit "kill $keep 2>/dev/null"
        else
            pre_block "sudo indisponível: seu usuário precisa estar no grupo sudo (su -c 'usermod -aG sudo ${USER:-$(id -un)}')"
        fi
    fi

    if [[ ${#BLOCKERS[@]} -gt 0 ]]; then
        if [[ $FORCE -eq 1 ]]; then warn "seguindo apesar dos bloqueios (--force)"; return 0; fi
        return 1
    fi
}

plan() {
    step "Plano"
    if [[ $DO_APPS -eq 1 ]]; then
        echo "  1. Sistema e apps: apt$([[ $NO_UPGRADE -eq 1 ]] || echo ' + full-upgrade'), base, Flatpak, aplicativos, navegadores, tela de login${WITH:+ (com: $WITH)}${SKIP:+ (pulando: $SKIP)}"
    else
        echo "  1. Sistema e apps: pulada (--skip-apps)"
    fi
    if [[ $DO_WEB -eq 1 ]]; then
        echo "  2. Apps web: ChatGPT, Claude, Outlook e Teams de ${CONTAS:-Teknisa,Sodexo} (moldura do sistema)"
    else
        echo "  2. Apps web: pulada (--sem-webapps)"
    fi
    if [[ "$(b1n_desktop)" == cinnamon ]]; then
        echo "  3. Tema: GTK, fontes, ícones ($ICONS), Qt, Cinnamon (moldura reta do Muffin, painel, terminal)"
    else
        echo "  3. Tema: GTK, fontes, ícones ($ICONS), Qt, GNOME Shell, layout $LAYOUT${ESTILO:+, estilo $ESTILO}"
    fi
    echo "  4. Perfis: Firefox, Chrome, VS Code, Flameshot, Wireshark, DBeaver"
    echo "  5. Conferência"
    echo "  Log completo: $B1N_LOG_FILE"
    if [[ $YES -eq 0 && -t 0 ]]; then
        local ans
        read -r -p "  Continuar? [S/n] " ans
        [[ "${ans:-s}" =~ ^[SsYy]$ ]] || { log "cancelado"; exit 0; }
    fi
}

printf '\n%s%s════ Fase 0 · Pré-verificação ════%s\n' "$_c_bold" "$_c_cyan" "$_c_off"
if ! preflight; then
    echo
    warn "a instalação não começou: resolva o que está marcado com ✗ e rode de novo"
    warn "(ou use --force para tentar mesmo assim)"
    exit 2
fi
plan

# ------------------------------------------------------------- fases 1–5 ---
apps_args=(--target-user "${USER:-$(id -un)}")
[[ $NO_UPGRADE -eq 1 ]] && apps_args+=(--no-upgrade)
[[ -n "$SKIP" ]] && apps_args+=(--skip "$SKIP")
[[ -n "$WITH" ]] && apps_args+=(--with "$WITH")
web_args=()
[[ -n "$CONTAS" ]] && web_args+=(--contas "$CONTAS")

if [[ $DO_APPS -eq 1 ]]; then
    phase 1 "Sistema e aplicativos" sudo env B1N_DESKTOP="$(b1n_desktop)" B1N_LOG_FILE="$B1N_LOG_FILE" B1N_COLOR="${B1N_COLOR:-}" \
        bash "$ROOT/scripts/setup-apps.sh" "${apps_args[@]}"
    hash -r   # comandos recém-instalados (gnome-extensions, flatpak…)
fi
[[ $DO_WEB -eq 1 ]] && phase 2 "Apps web" bash "$ROOT/scripts/webapps.sh" "${web_args[@]}"
phase 3 "Tema" bash "$ROOT/scripts/install.sh" --no-root --no-profiles --layout "$LAYOUT" --icons "$ICONS" ${ESTILO:+--estilo "$ESTILO"}
phase 4 "Perfis dos apps" bash "$ROOT/scripts/apply-app-profiles.sh"
phase 5 "Conferência" bash "$ROOT/scripts/verify.sh"

# ----------------------------------------------------------------- resumo ---
printf '\n%s%s════ Resumo da instalação completa ════%s\n' "$_c_bold" "$_c_cyan" "$_c_off"
failed=()
for t in "${PH_ORDER[@]}"; do
    if [[ "${PH[$t]}" == ok ]]; then c="$_c_green"; else c="$_c_red"; failed+=("$t"); fi
    printf '  %s %s%-12s%s %5ss\n' "$(b1n_pad "$t" 24)" "$c" "${PH[$t]}" "$_c_off" "${PT[$t]}"
done
echo
if [[ ${#failed[@]} -eq 0 ]]; then
    ok "tudo instalado."
    log "para concluir (painel, apps Qt, grupos, Flatpak), saia e entre de novo."
    quit=gnome-session-quit
    [[ "$(b1n_desktop)" == cinnamon ]] && quit=cinnamon-session-quit
    if [[ $YES -eq 0 && -t 0 ]] && have "$quit" && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        read -r -p "  Sair da sessão agora? Salve o que estiver aberto antes. [s/N] " ans || ans=""
        case "${ans,,}" in
            s|sim|y|yes) "$quit" --logout --no-prompt >/dev/null 2>&1 || warn "não deu para sair: use o menu → Sair" ;;
        esac
    fi
    exit 0
fi
warn "fases com problema: ${failed[*]}"
echo "  • o motivo de cada falha está no log (procure por '✗ falhou'): $B1N_LOG_FILE"
echo "  • gere o relatório para enviar: ./b1n-dark-installer --report"
echo "  • dá para repetir: o instalador é idempotente (refaz só o que falta)"
exit 1
