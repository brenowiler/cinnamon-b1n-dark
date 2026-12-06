# b1n dark para KDE Plasma

Tema **b1n dark** (`b1n-dark`) para o **Debian 13 (trixie) com KDE Plasma 6** (Wayland ou X11), com
provisionamento pós-instalação automatizado. Não gera ISO: roda sobre um sistema já instalado.

Interface técnica, escura e de alta legibilidade, inspirada em centros de comando,
análise forense, monitoramento de feeds/CCTV, biometria, logs e geolocalização. Layout no estilo
macOS: barra fina no topo e dock flutuante embaixo, só com recursos nativos do Plasma.

![Área de trabalho](docs/img/preview-plasma-desktop.png)

| Menu (Kickoff) | Calendário |
|---|---|
| ![Menu](docs/img/preview-plasma-menu.png) | ![Calendário](docs/img/preview-plasma-calendar.png) |

| Decoração KWin + Konsole | GTK 3 |
|---|---|
| ![KWin e Konsole](docs/img/preview-kwin-konsole.png) | ![GTK 3](docs/img/preview-gtk3.png) |

> Capturas feitas numa sessão Plasma real em Xvfb. A versão anterior, para Cinnamon/Linux Mint,
> continua no branch [`cinnamon-final`](../../tree/cinnamon-final).

---

## Instalação rápida

```bash
git clone https://github.com/brenowiler/cinnamon-b1n-dark.git
```

```bash
cd cinnamon-b1n-dark && ./b1n-dark-installer --full
```

O `--full` roda a instalação completa em **fases** (detalhes em
[Instalação completa](#instalação-completa-em-fases)): pré-verificação, sistema e aplicativos, tema,
perfis dos apps e uma conferência final com OK / AVISO / FALHA por item. A senha é pedida uma vez, no
começo. Para só o tema, use `./b1n-dark-installer --theme` (ou `./scripts/install.sh`). Sem argumentos,
o lançador abre a **Central b1n** (loja gráfica).

Ao final, saia e entre de novo na sessão para que os apps já abertos, o grupo `wireshark` e as
permissões do Flatpak passem a valer.

**Se algo der errado:**

```bash
./b1n-dark-installer --report
```

O comando gera `~/b1n-dark-relatorio-*.txt` com os dados do sistema, a conferência e os logs. Veja
[Logs e diagnóstico](#logs-e-diagnóstico).

> Rode como **seu usuário**, dentro da sessão Plasma. O `sudo` é pedido só quando necessário.

**Reverter tudo:**

```bash
./scripts/uninstall.sh
```

## Instalação completa em fases

`./b1n-dark-installer --full` (o mesmo que `scripts/full-install.sh`):

| Fase | O que faz | Se falhar |
|---|---|---|
| 0 · Pré-verificação | Debian 13, sessão Plasma 6 rodando, `python3`, `kwriteconfig6`, espaço em disco, acesso a deb.debian.org e ao Flathub, `sudo` (pede a senha aqui, uma vez) | **para antes de mudar qualquer coisa** e diz o que resolver |
| 1 · Sistema e aplicativos | conserta instalações interrompidas do dpkg, `apt update` + `full-upgrade`, pacotes base e fontes, Flatpak + Flathub, aplicativos, políticas dos navegadores, tela de login | cada etapa é isolada: a que falha para no primeiro erro (o comando e a linha vão para o log) e as outras continuam |
| 2 · Tema | GTK, fontes, ícones, Flatpak e o KDE Plasma (cores, estilo, decoração, layout) | um erro no Plasma não impede o resto |
| 3 · Perfis dos apps | Firefox, Chrome, VS Code, Flameshot, Wireshark, DBeaver | apps não instalados são pulados |
| 4 · Conferência | `verify.sh`: cada item com OK / AVISO / FALHA e o comando para corrigir | — |

No fim aparece o resumo por fase, com o tempo de cada uma e o caminho do log. Rodar de novo é seguro:
o instalador refaz só o que falta.

| Opção | Efeito |
|---|---|
| `--skip-apps` | pula a fase 1 (só tema e perfis) |
| `--skip LISTA` | pula etapas da fase 1, ex.: `--skip spotify,hoptodesk` |
| `--no-upgrade` | não roda o `apt full-upgrade` |
| `--layout mac\|keep` · `--icons TEMA` | repassadas ao tema |
| `--yes` | não pede confirmação do plano |
| `--force` | segue mesmo com bloqueios na pré-verificação |

Outras robustezes da fase 1:

- **Repositório de terceiros recusado:** se o apt do Debian 13 recusar a chave de um repositório
  adicionado (VS Code, DBeaver, Claude), esse repositório é removido na hora e só aquele app falha.
  Assim um repositório quebrado não derruba o `apt update` das outras etapas. Os repositórios com erro
  aparecem no resumo.
- **apt ocupado:** se o Discover ou a atualização automática estiverem usando o apt, o instalador
  espera até 10 minutos em vez de falhar.

## Logs e diagnóstico

| Comando | Para quê |
|---|---|
| `./b1n-dark-installer --check` | confere a instalação item por item (tema KDE, GTK, fontes, Flatpak, navegadores, apps), sem alterar nada |
| `./b1n-dark-installer --report` | gera `~/b1n-dark-relatorio-AAAAMMDD-HHMMSS.txt` com o sistema, a conferência, os últimos logs, o log da Central e as mensagens do plasmashell. Não envia nada: confira e mande o arquivo |
| `./b1n-dark-installer --logs` | mostra onde ficam os logs |

- Cada execução de `full-install`, `install`, `setup-apps`, `apply-plasma`, `apply-app-profiles` e
  `uninstall` grava **toda a saída** (inclusive apt, flatpak e curl) em
  `~/.local/state/b1n-dark/logs/AAAAMMDD-HHMMSS-NOME.log`. O link `ultimo.log` aponta para o mais
  recente, e os 40 mais recentes são mantidos.
- O cabeçalho de cada log traz a versão do b1n, o Debian, a versão do Plasma, do KWin e do Qt, o tipo de
  sessão (Wayland/X11), as versões dos navegadores e as ferramentas do KDE que faltam.
- Quando um comando falha, o log mostra `✗ falhou: COMANDO (código N, script linha L)`.
- Um script chamado por outro escreve no mesmo log, então a instalação completa fica num arquivo só.
  A parte root disparada pela Central vai para `/var/log/b1n-dark/`.

## Central b1n: o instalador

A **Central b1n** é uma loja no estilo Discover que instala ou remove o tema, os perfis visuais, a tela
de login e cada aplicativo individualmente. O botão **Instalar tudo** faz a instalação completa. A parte
de sistema roda em uma única autorização `pkexec`, com plano de execução e log ao vivo.

![Central b1n: início](docs/img/central-inicio.png)

| Categoria e fila | Detalhe | Aplicando |
|---|---|---|
| ![Categoria](docs/img/central-categoria.png) | ![Detalhe](docs/img/central-detalhe.png) | ![Progresso](docs/img/central-progresso.png) |

| Comando | Efeito |
|---|---|
| `./b1n-dark-installer` | abre a Central |
| `./b1n-dark-installer --full` | instalação completa no terminal, em fases (veja acima) |
| `./b1n-dark-installer --theme` | só o tema, os perfis e o layout (sem apps) |
| `./b1n-dark-installer --check` | conferência item por item |
| `./b1n-dark-installer --report` | relatório de diagnóstico para enviar |
| `./b1n-dark-installer --uninstall` | remove o tema (os apps continuam instalados) |
| `./b1n-dark-installer --dry-run` | abre a Central em modo simulação, sem executar nada |

### Executáveis

`scripts/build-dist.sh` gera dois executáveis em `dist/`:

| Arquivo | Como usar |
|---|---|
| `b1n-dark-installer_VERSÃO_all.deb` | `sudo apt install ./b1n-dark-installer_*_all.deb`. Instala em `/opt/b1n-dark`, cria o comando `b1n-dark-installer` e o atalho **Central b1n** no menu do Plasma |
| `b1n-dark-installer-VERSÃO.run` | `chmod +x` e dois cliques (ou `./b1n-dark-installer-*.run`). Não instala nada: extrai em um diretório temporário e abre a Central |

```bash
./scripts/build-dist.sh
```

## Opções

### `scripts/install.sh`

| Flag | Efeito |
|---|---|
| `--with-apps` | executa `scripts/setup-apps.sh` antes de instalar o tema |
| `--layout MODO` | `mac` *(padrão: barra fina no topo + dock flutuante embaixo)* ou `keep` (mantém os painéis atuais) |
| `--no-layout` | o mesmo que `--layout keep` |
| `--icons TEMA` | `nordzy-teal` *(padrão: Nordzy escuro, pastas petróleo)*, `nordzy` (pastas azul Nord) ou `papirus` |
| `--no-plasma` | não mexe no Plasma (cores, estilo, decoração, layout); instala só GTK, fontes e ícones |
| `--no-wallpaper` | mantém o papel de parede e a tela de bloqueio atuais |
| `--no-flatpak` | não aplica overrides do Flatpak |
| `--no-gtk-env` | não define `GTK_THEME=b1n-dark` nos apps Flatpak |
| `--no-profiles` | não aplica os perfis visuais dos apps |
| `--no-root` | nunca pede privilégios (a Central faz a parte de sistema via `pkexec`) |

### `scripts/apply-plasma.sh` (tema do Plasma e layout macOS)

```bash
./scripts/apply-plasma.sh
```

```bash
./scripts/apply-plasma.sh --layout keep
```

```bash
./scripts/apply-plasma.sh --restore
```

Aplica só a parte do KDE: esquema de cores, Plasma Style, decoração do KWin, fontes, ícones, Konsole,
Dolphin, papel de parede, tela de bloqueio e o layout. O `install.sh` já o chama.

**Layout macOS** (feito com os painéis nativos do Plasma, por script DBus do `plasmashell`):

- **Barra superior** de 28 px: menu (Kickoff) à esquerda, relógio com data no centro
  (IBM Plex Sans 500) e bandeja do sistema à direita.
- **Dock** embaixo, flutuante, centralizada, do tamanho do conteúdo, só com ícones e um indicador
  discreto de app aberto. Ela se afasta quando uma janela a cobre. Recebe os apps instalados que
  existirem: Dolphin, Konsole, Chrome, VS Code, DBeaver, Discord, Teams, Telegram, Spotify e outros.
- Os painéis anteriores ficam no backup do `plasma-org.kde.plasma.desktop-appletsrc` e voltam com
  `--restore` ou `uninstall.sh`.

### `scripts/setup-apps.sh`

```bash
sudo ./scripts/setup-apps.sh --list
```

```bash
sudo ./scripts/setup-apps.sh --skip hoptodesk,spotify
```

```bash
sudo ./scripts/setup-apps.sh --only system,base,flatpak --no-upgrade
```

```bash
sudo ./scripts/setup-apps.sh --remove discord,spotify
```

Etapas: `system base cli flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt claude browsers sddm`.
Uma etapa que falha não interrompe as demais, e um resumo é exibido no final. `--remove` desinstala
os apps indicados (os repositórios configurados são mantidos).

A etapa `browsers` grava as políticas dos navegadores (veja [Firefox e Chrome](#firefox-e-chrome-seguem-o-tema)).
`--remove browsers` devolve os arquivos originais.

A IBM Plex (`fonts-ibm-plex`) fica na seção **contrib** do Debian, que a instalação padrão não habilita.
A etapa `base` acrescenta `contrib` às fontes oficiais do Debian (cópia do original em `*.b1n-orig`);
`--remove contrib` desfaz.

A etapa `sddm` coloca o mapa tático na **tela de login**: copia o papel de parede para
`/usr/share/wallpapers/b1n-dark` e grava um `theme.conf.user` no tema atual do SDDM (o tema e a
configuração originais ficam intactos). `--remove sddm` desfaz.

### `scripts/apply-app-profiles.sh`

```bash
./scripts/apply-app-profiles.sh --only vscode,flameshot
```

```bash
./scripts/apply-app-profiles.sh --restore
```

Mescla os ajustes b1n nas configurações de Firefox, Chrome, VS Code, Flameshot, Wireshark e DBeaver sem
apagar as suas. O original de cada arquivo é salvo uma vez e restaurado com `--restore`.

### Firefox e Chrome seguem o tema

Os navegadores pegam o tema sozinhos, em duas camadas:

| | Sistema (etapa `browsers`, vale para perfis novos) | Seus perfis (perfil `firefox` / `chrome`) |
|---|---|---|
| **Firefox** | políticas em `/etc/firefox-esr/policies/` e `/etc/firefox/policies/`: tema do sistema, barra de título do KWin, diálogos de arquivo do KDE, userChrome liberado. São valores **padrão**: você ainda pode mudar no Firefox | `user.js` com as mesmas opções e as fontes IBM Plex Sans / JetBrains Mono, mais um `userChrome.css` com cantos retos e o marcador âmbar na aba atual. Em todos os perfis; se o Firefox nunca foi aberto, o perfil padrão é criado |
| **Chrome** | `/opt/google/chrome/initial_preferences`: tema **Qt**, que usa as cores do esquema B1nDark do Plasma, e moldura do KWin | os mesmos ajustes nas `Preferences` de cada perfil (Chrome e Chromium), com o navegador fechado |

- **Cores:** o Firefox, no tema "Sistema", desenha com as cores do GTK b1n-dark (grafite, acento
  âmbar, modo escuro). O Chrome, no tema Qt, usa a paleta do Plasma. Se você mudar o esquema de cores do
  KDE, o Chrome acompanha.
- **Reverter:** `uninstall.sh` tira o `user.js`, o `userChrome.css` e só as chaves do b1n no `prefs.js`,
  e devolve as `Preferences` do Chrome. As políticas de sistema saem com
  `sudo scripts/setup-apps.sh --remove browsers`.
- Se o Firefox estiver com outro tema (ex.: "Escuro"), a conferência avisa. Volte para **Sistema** em
  *Extensões e temas → Temas*.

### `scripts/uninstall.sh`

```bash
./scripts/uninstall.sh
```

```bash
./scripts/uninstall.sh --keep-plasma
```

Devolve ao estado anterior:

- os arquivos do KDE: `kdeglobals`, `kwinrc`, `plasmarc`, painéis, Konsole, Dolphin e tela de bloqueio;
- o GTK: `settings.ini`, `gtk.css` e GSettings;
- os perfis dos apps e os overrides do Flatpak.

Também remove o tema, os ícones b1n e o fontconfig. Os logs continuam em
`~/.local/state/b1n-dark/logs/`, para diagnóstico; apague a pasta se não quiser mantê-los. Em teste numa sessão Plasma, o HOME voltou ao estado
de antes; só sobraram arquivos gerados pelo próprio KDE, sem nada do b1n. `--keep-plasma` mantém o visual
do Plasma e reverte o resto. **Os aplicativos instalados não são removidos.**

## O que é instalado

```
b1n-dark-installer                   lançador (Central, --full, --theme, --uninstall)
installer/                           Central b1n (Python + GTK 3), catálogo e estilo
kde/                                 gerado por tools/gen_kde_theme.py
├── color-schemes/B1nDark.colors     esquema de cores (Qt/KDE e, via kde-gtk-config, GTK)
├── desktoptheme/b1n-dark/           Plasma Style: painéis, popups, dicas e menus retos com borda 1px
├── aurorae/b1n-dark/                decoração KWin: barra de 26 px, borda 1px, — □ × à direita
├── konsole/                         esquema b1n-dark e perfil b1n (JetBrains Mono, cursor âmbar)
└── wallpaper/b1n-dark/              pacote de papel de parede (3840×2160 e 1920×1080)
themes/b1n-dark/                     tema GTK 3/4 (apps GTK, Flatpak e libadwaita)
configs/
├── fontconfig/99-b1n-typography.conf
├── gtk/                             cantos retos, variáveis libadwaita e botões de janela
├── gtksourceview/b1n-dark.xml       esquema de cores dos editores GtkSourceView
├── wallpaper/b1n-dark-map.svg       papel de parede vetorial (origem)
└── apps/                            perfis: VS Code, Flameshot, Firefox (políticas, user.js,
                                     userChrome.css) e Chrome (initial_preferences)
scripts/
├── full-install.sh                  instalação completa em fases (--full)
├── install.sh · uninstall.sh · apply-plasma.sh · setup-apps.sh · apply-app-profiles.sh
├── verify.sh · report.sh            conferência (--check) e relatório de diagnóstico (--report)
├── build-dist.sh                    gera o .deb e o .run em dist/
└── lib/common.sh · lib/profile_tools.py
tools/                               geradores (tema KDE, botões GTK, papel de parede)
docs/app-overrides.md                Chrome, VS Code, Discord, Spotify, DBeaver…
```

### Idempotência e reversão

- Cada arquivo de configuração tocado é salvo **uma única vez** em `~/.local/state/b1n-dark/backup/`
  (ou marcado como ausente) e restaurado pelo `uninstall.sh`.
- Arquivos do usuário (`gtk.css`) recebem **blocos delimitados** (`>>> b1n-dark >>>` …
  `<<< b1n-dark <<<`). Reinstalar substitui o bloco, e o resto é preservado.
- Rodar o instalador de novo sempre converge para o mesmo estado.

## Direção visual

| Papel | Cor | Uso |
|---|---|---|
| `bg0` | `#121619` | fundo principal (grafite) |
| `bg1` | `#181d22` | painéis, barras de título, listas (azul-petróleo escuro) |
| `bg2` / `bg3` | `#1e252b` / `#252d34` | hover, campos, pressionado |
| `border` | `#2a323a` | divisórias de 1px |
| `fg` / `fg-dim` | `#d5dbe0` / `#8b97a2` | texto principal / secundário |
| **ciano** | `#2ec4b6` | ativo, hover de decoração, progresso |
| **âmbar** | `#e0a23a` | seleção, foco, item corrente |
| **vermelho** | `#d0505a` | bloqueio, alerta, fechar |
| **verde** | `#8fcf4f` | ok, online, sucesso |
| **amarelo** | `#e3c84a` | aviso, sem resultado |

- **Geometria:** cantos retos em janelas, painéis, popups, menus, dicas e no GTK (`border-radius: 0`).
  Popups do Plasma têm uma única borda de 1px, sem moldura dupla.
- **Seleção:** âmbar em texto e listas Qt/GTK. Nos menus do Plasma, grafite com marcador âmbar.
- **Barra de título fina:** 26 px, título à esquerda e botões — □ × de traço fino à direita. O fechar
  fica vermelho no hover.
- **Tipografia:** *IBM Plex Sans* 10 na interface e *JetBrains Mono* 10 no terminal e em campos de largura fixa,
  aplicadas no `kdeglobals` (Qt/KDE), no GTK e no fontconfig. Algarismos tabulares e zero cortado via
  fontconfig.
- **Dolphin:** visão em detalhes, pastas expansíveis em árvore, ícones de 16 px.

### Ícones

**[Nordzy](https://github.com/alvatip/Nordzy-icon) escuro com pastas petróleo** (`b1n-Nordzy`, padrão).
Traço limpo e paleta Nord dessaturada, inclusive nos ícones de apps. A versão é fixa (GPL-3.0) e é
montada no seu HOME, sem root e sem executar código baixado. O que o Nordzy não desenha vem do Breeze
Dark e do Papirus. Vale para Qt/KDE, GTK e Flatpak.

```bash
./scripts/install.sh --icons nordzy
```

### Estados e papel de parede

![Estados](docs/img/preview-estados.png)

O papel de parede é um **mapa tático vetorial** (`tools/gen_wallpaper.py`, rasterizado em 4K por
`tools/raster-wallpaper.js`): malha de ruas, rio, curvas de nível, geofence em ciano e marcadores, com
contraste baixo para não competir com os ícones. Vale na área de trabalho, na tela de bloqueio e, com a
etapa `sddm`, na tela de login.

![Papel de parede](docs/img/preview-wallpaper.jpg)

## Padronização entre toolkits e formatos

| Tipo de app | Como recebe o tema |
|---|---|
| Qt/KDE (`.deb`): Dolphin, Konsole, qBittorrent, Wireshark, Flameshot | nativo: esquema de cores `B1nDark` e fontes do `kdeglobals`, decoração do KWin |
| GTK 3/4 (`.deb`) | tema `b1n-dark` em `settings.ini` e GSettings (o kde-gtk-config sincroniza fontes, ícones e cores) + `gtk.css` |
| libadwaita | `~/.config/gtk-4.0/gtk.css` (cores nomeadas) e `color-scheme=prefer-dark` |
| Flatpak | `flatpak override --user` com acesso a `~/.themes`, ícones, `gtk-{3.0,4.0}` e fontconfig, mais `GTK_THEME=b1n-dark`. Apps Qt no Flatpak (como o OBS) seguem o Plasma pelo portal `xdg-desktop-portal-kde` |
| Firefox | tema "Sistema" com as cores do GTK b1n-dark, barra do KWin, cantos retos ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Chrome / Chromium | tema Qt com a paleta B1nDark do Plasma e moldura do KWin ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Electron (VS Code, Discord, Teams, ChatGPT, Claude) | barra de título do KWin quando o app usa a do sistema (o perfil do VS Code já ativa); ajustes em [`docs/app-overrides.md`](docs/app-overrides.md) |

> Apps Electron que desenham a própria barra de título (Discord, Spotify, ChatGPT, Claude) mantêm os
> botões deles: o sistema não consegue trocá-los.

## Aplicativos e método de instalação

| App | Método | Por quê |
|---|---|---|
| qBittorrent | APT (Debian) | pacote oficial da distribuição, atualizado pelo `apt` |
| Wireshark | APT (Debian) | `dumpcap` com capabilities e usuário no grupo `wireshark` para capturar sem root |
| Flameshot | APT (Debian) | pacote oficial da distribuição. Capturas em `~/Imagens/Capturas`; no Plasma, associe o Print Screen em *Configurações do Sistema → Atalhos* |
| Google Chrome | `.deb` oficial do Google | o pacote registra o repositório do Google e passa a atualizar pelo `apt` |
| Visual Studio Code | repositório oficial Microsoft | `vscode.sources` + `/usr/share/keyrings/microsoft.gpg`, os mesmos caminhos da documentação da Microsoft |
| DBeaver CE | repositório oficial `dbeaver.io` | atualiza pelo `apt`. O JRE vem embutido no pacote |
| HopToDesk | `.deb` oficial, com fallback para o Flathub | o arquivo é validado com `dpkg-deb` antes da instalação |
| Discord | Flathub (`com.discordapp.Discord`) | o `.deb` oficial não tem repositório e não se atualiza sozinho |
| [Teams for Linux](https://flathub.org/en/apps/com.github.IsmaelMartinez.teams_for_linux) | Flathub | cliente não oficial do Microsoft Teams, de código aberto |
| Whatsie | Flathub (`com.ktechpit.whatsie`) | distribuição oficial do projeto |
| Spotify | Flathub (`com.spotify.Client`) | evita a rotação frequente da chave do repositório APT do Spotify |
| Telegram | Flathub (`org.telegram.desktop`) | atualiza sozinho |
| OBS Studio | Flathub (`com.obsproject.Studio`) | distribuição Linux oficial do projeto, com codecs e plugins incluídos |
| ChatGPT | `.deb` oficial da OpenAI | registra o repositório da OpenAI e passa a atualizar pelo `apt`. amd64/arm64 |
| Claude | repositório APT oficial da Anthropic | chave verificada pela impressão digital antes de ser gravada. amd64/arm64 |
| git, curl, wget, gh, whois | APT (etapa `cli`) | ferramentas de linha de comando |

## Requisitos

- **Debian 13 (trixie)** com KDE Plasma 6 (`task-kde-desktop`), em sessão Wayland (padrão) ou X11
- Outras distribuições com Plasma 6 e base Debian devem funcionar, pois os comandos são os do próprio KDE
  (`plasma-apply-*`, `kwriteconfig6` e o script DBus do `plasmashell`)
- `sudo` configurado para o seu usuário (modo terminal) ou `pkexec` (Central)
- Central: `python3-gi` e `gir1.2-gtk-3.0` (o lançador oferece instalar)

## Licença

MIT
