# b1n dark para Xfce

Tema **b1n dark** (`b1n-dark`) para o **Debian 13 (trixie) com Xfce 4.20** (sessão X11), com
provisionamento pós-instalação automatizado. Não gera ISO: roda sobre um sistema já instalado.

Interface técnica, escura e de alta legibilidade, inspirada em centros de comando,
análise forense, monitoramento de feeds/CCTV, biometria, logs e geolocalização. Layout no estilo
macOS: barra suspensa no topo e dock translúcido embaixo, montados com os painéis do próprio Xfce.

![Área de trabalho](docs/img/preview-xfce-desktop.png)

| Menu (Whisker) | Janelas (xfwm4) + terminal |
|---|---|
| ![Menu](docs/img/preview-xfce-menu.png) | ![xfwm4 e terminal](docs/img/preview-xfwm4-terminal.png) |

> Capturas feitas numa sessão Xfce real em Xvfb. As versões anteriores continuam nos branches
> [`kde-final`](../../tree/kde-final) (KDE Plasma 6) e [`cinnamon-final`](../../tree/cinnamon-final)
> (Cinnamon/Linux Mint).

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

> Rode como **seu usuário**, dentro da sessão Xfce. O `sudo` é pedido só quando necessário.

**Reverter tudo:**

```bash
./scripts/uninstall.sh
```

## Instalação completa em fases

`./b1n-dark-installer --full` (o mesmo que `scripts/full-install.sh`):

| Fase | O que faz | Se falhar |
|---|---|---|
| 0 · Pré-verificação | Debian 13, sessão Xfce rodando (xfconf respondendo), `python3`, `xfconf-query`, plugin docklike, espaço em disco, acesso a deb.debian.org e ao Flathub, `sudo` (pede a senha aqui, uma vez) | **para antes de mudar qualquer coisa** e diz o que resolver |
| 1 · Sistema e aplicativos | conserta instalações interrompidas do dpkg, `apt update` + `full-upgrade`, pacotes base, fontes e plugins do Xfce, Flatpak + Flathub, aplicativos, políticas dos navegadores, tela de login (LightDM) | cada etapa é isolada: a que falha para no primeiro erro (o comando e a linha vão para o log) e as outras continuam |
| 2 · Tema | GTK, fontes, ícones, Qt, Flatpak e o Xfce (janelas, painéis, terminal, fundo, layout) | um erro no Xfce não impede o resto |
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
- **apt ocupado:** se outro programa (Synaptic, atualização automática) estiver usando o apt, o instalador
  espera até 10 minutos em vez de falhar.

## Logs e diagnóstico

| Comando | Para quê |
|---|---|
| `./b1n-dark-installer --check` | confere a instalação item por item (Xfce, GTK, Qt, fontes, Flatpak, navegadores, apps), sem alterar nada |
| `./b1n-dark-installer --report` | gera `~/b1n-dark-relatorio-AAAAMMDD-HHMMSS.txt` com o sistema, a conferência, os últimos logs, o log da Central, a configuração dos painéis e o `~/.xsession-errors`. Não envia nada: confira e mande o arquivo |
| `./b1n-dark-installer --logs` | mostra onde ficam os logs |

- Cada execução de `full-install`, `install`, `setup-apps`, `apply-xfce`, `apply-app-profiles` e
  `uninstall` grava **toda a saída** (inclusive apt, flatpak e curl) em
  `~/.local/state/b1n-dark/logs/AAAAMMDD-HHMMSS-NOME.log`. O link `ultimo.log` aponta para o mais
  recente, e os 40 mais recentes são mantidos.
- O cabeçalho de cada log traz a versão do b1n, o Debian, as versões do Xfce (sessão, painel, xfwm4) e do
  Qt, o tipo de sessão, as versões dos navegadores e as ferramentas que faltam.
- Quando um comando falha, o log mostra `✗ falhou: COMANDO (código N, script linha L)`.
- Um script chamado por outro escreve no mesmo log, então a instalação completa fica num arquivo só.
  A parte root disparada pela Central vai para `/var/log/b1n-dark/`.

## Central b1n: o instalador

A **Central b1n** é uma loja gráfica que instala ou remove o tema, os perfis visuais, a tela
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
| `b1n-dark-installer_VERSÃO_all.deb` | `sudo apt install ./b1n-dark-installer_*_all.deb`. Instala em `/opt/b1n-dark`, cria o comando `b1n-dark-installer` e o atalho **Central b1n** no menu do Xfce |
| `b1n-dark-installer-VERSÃO.run` | `chmod +x` e dois cliques (ou `./b1n-dark-installer-*.run`). Não instala nada: extrai em um diretório temporário e abre a Central |

```bash
./scripts/build-dist.sh
```

## Opções

### `scripts/install.sh`

| Flag | Efeito |
|---|---|
| `--with-apps` | executa `scripts/setup-apps.sh` antes de instalar o tema |
| `--layout MODO` | `mac` *(padrão: barra suspensa no topo + dock embaixo)* ou `keep` (mantém os painéis atuais) |
| `--no-layout` | o mesmo que `--layout keep` |
| `--icons TEMA` | `kora` *(padrão: Kora, pastas azuis)*, `kora-grey` (pastas cinza), `nordzy-teal`, `nordzy` ou `papirus` |
| `--no-xfce` | não mexe no Xfce (janelas, painéis, terminal, fundo); instala só GTK, Qt, fontes e ícones |
| `--no-wallpaper` | mantém o papel de parede atual |
| `--keep-power` | não mexe na energia (suspensão, tampa, tela) |
| `--no-flatpak` | não aplica overrides do Flatpak |
| `--no-gtk-env` | não define `GTK_THEME=b1n-dark` nos apps Flatpak |
| `--no-profiles` | não aplica os perfis visuais dos apps |
| `--no-root` | nunca pede privilégios (a Central faz a parte de sistema via `pkexec`) |

### `scripts/apply-xfce.sh` (tema do Xfce e layout macOS)

```bash
./scripts/apply-xfce.sh
```

```bash
./scripts/apply-xfce.sh --layout keep
```

```bash
./scripts/apply-xfce.sh --restore
```

Aplica só a parte do Xfce, toda pelo `xfconf` (o mesmo caminho das Configurações do Xfce): tema GTK,
ícones e fontes (xsettings), janelas b1n-dark (xfwm4), notificações, xfce4-terminal com a paleta b1n,
Thunar em detalhes, papel de parede em todos os monitores e áreas de trabalho, energia e o layout.
Na energia, o notebook nunca suspende por inatividade, a tela não apaga nem bloqueia sozinha e o Xfce
não age na tampa (quem decide é o logind, etapa `power`); `--keep-power` deixa a energia como está. O
touchpad passa a **clicar com um toque** (tap-to-click, arrastar com toque duplo, palma ignorada ao
digitar) na hora e nas próximas sessões. No fim, painel, janelas, área de trabalho, notificações e
Thunar são recarregados, então o visual vale **sem reiniciar** (apps Qt e o toque no Firefox pedem só
sair e entrar). O `install.sh` já o chama.

**Layout macOS** (painéis nativos do Xfce):

- **Barra superior suspensa** de 32 px, solta 8 px do topo e das laterais, translúcida, com contorno de
  1 px e cantos retos. À esquerda: desligar/sair (⏻), menu Whisker em âmbar e as áreas de trabalho
  1 2 3 4 (a atual em âmbar). No centro: data e hora (IBM Plex Sans SemiBold). À direita: indicadores em
  texto (CPU, RAM, temperatura e bateria em JetBrains Mono, âmbar acima de 75% e vermelho acima de 90%;
  clique abre o gerenciador de tarefas), bandeja, som, energia e notificações. O Xfce só solta um painel
  da borda em modo livre, então a posição é calculada pelo monitor principal e o xfwm4 reserva a faixa
  de cima (janelas maximizadas ficam abaixo da barra). Ao entrar na sessão, a conta é refeita (monitor
  externo, outra resolução): `~/.local/share/b1n-dark/bin/b1n-fit-bar`.
- **Dock** de 48 px embaixo, centralizada, do tamanho do conteúdo, com fundo bem translúcido, ícones de
  38 px juntos (pouco espaço entre eles) e um traço âmbar no app em foco. Ela se esconde quando uma janela encosta. Usa o plugin **docklike** (apps fixados e janelas
  abertas no mesmo ícone); sem ele, lançadores + lista de tarefas. Recebe os apps instalados que
  existirem: Thunar, Chrome/Firefox, terminal, VS Code, Telegram, Discord, Teams, Spotify, OBS, DBeaver e
  outros.
- Os canais do xfconf (`xfce4-panel`, `xfwm4`, `xsettings`, `xfce4-desktop`…) e a pasta
  `~/.config/xfce4/panel` ficam no backup e voltam com `--restore` ou `uninstall.sh`.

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

Etapas: `system base cli flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt claude browsers login power input`.
Uma etapa que falha não interrompe as demais, e um resumo é exibido no final. `--remove` desinstala
os apps indicados (os repositórios configurados são mantidos).

A etapa `browsers` grava as políticas dos navegadores (veja [Firefox e Chrome](#firefox-e-chrome-seguem-o-tema)).
`--remove browsers` devolve os arquivos originais.

A IBM Plex (`fonts-ibm-plex`) fica na seção **contrib** do Debian, que a instalação padrão não habilita.
A etapa `base` acrescenta `contrib` às fontes oficiais do Debian (cópia do original em `*.b1n-orig`);
`--remove contrib` desfaz.

A etapa `base` instala também os plugins do painel (menu Whisker, docklike, som, energia), o
`xfce4-screenshooter` e o `qt5ct`/`qt6ct`.

A etapa `login` deixa a **tela de login** (LightDM GTK Greeter) no tema b1n: tema GTK e ícones no sistema,
IBM Plex Sans e o mapa tático de fundo, por um arquivo próprio em
`/usr/share/lightdm/lightdm-gtk-greeter.conf.d/90-b1n-dark.conf` (a configuração original fica intacta).
`--remove login` desfaz.

A etapa `power` é para notebook: **fechar a tampa não faz nada** (não suspende, não hiberna, não
desliga), na tomada, na bateria e com monitor externo, e o sistema não suspende por inatividade. Fica em
`/etc/systemd/logind.conf.d/90-b1n-lid.conf`, que vale também na tela de login. Suspender pelo menu de
sair continua funcionando. `--remove power` desfaz.

A etapa `input` liga o **toque no touchpad** para todo o sistema (o Debian vem com tap-to-click
desligado, por isso só apertar clicava): um toque clica, dois dedos dão o botão direito, toque duplo
arrasta e a palma é ignorada enquanto você digita, inclusive na tela de login. Fica em
`/etc/X11/xorg.conf.d/40-b1n-touchpad.conf` (vale para libinput e synaptics). Telas sensíveis ao toque
já clicam com o libinput; o Firefox ganha toque com `MOZ_USE_XINPUT2=1` no `~/.xsessionrc`.
`--remove input` desfaz.

### `scripts/apply-app-profiles.sh`

```bash
./scripts/apply-app-profiles.sh --only vscode,flameshot
```

```bash
./scripts/apply-app-profiles.sh --restore
```

Mescla os ajustes b1n nas configurações de Firefox, Chrome, VS Code, Flameshot, Wireshark e DBeaver sem
apagar as suas. O perfil do Flameshot põe o **Print Screen** nele (atalhos do teclado do Xfce). O original de cada arquivo é salvo uma vez e restaurado com `--restore`.

### Firefox e Chrome seguem o tema

Os navegadores pegam o tema sozinhos, em duas camadas:

| | Sistema (etapa `browsers`, vale para perfis novos) | Seus perfis (perfil `firefox` / `chrome`) |
|---|---|---|
| **Firefox** | políticas em `/etc/firefox-esr/policies/` e `/etc/firefox/policies/`: tema do sistema, barra de título do xfwm4, diálogos de arquivo GTK, userChrome liberado. São valores **padrão**: você ainda pode mudar no Firefox | `user.js` com as mesmas opções e as fontes IBM Plex Sans / JetBrains Mono, mais um `userChrome.css` com cantos retos e o marcador âmbar na aba atual. Em todos os perfis; se o Firefox nunca foi aberto, o perfil padrão é criado |
| **Chrome** | `/opt/google/chrome/initial_preferences`: tema **GTK**, que usa as cores do tema b1n-dark, e moldura do xfwm4 | os mesmos ajustes nas `Preferences` de cada perfil (Chrome e Chromium), com o navegador fechado |

- **Cores:** o Firefox, no tema "Sistema", e o Chrome, no tema GTK, desenham com as cores do GTK
  b1n-dark (grafite, acento âmbar, modo escuro).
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
./scripts/uninstall.sh --keep-xfce
```

Devolve ao estado anterior:

- o Xfce: canais do xfconf (aparência, janelas, painéis, fundo, terminal, Thunar, notificações) e
  `~/.config/xfce4/panel`;
- o GTK: `settings.ini`, `gtk.css` e GSettings; o Qt: `qt5ct`/`qt6ct` e o bloco do `~/.xsessionrc`;
- os perfis dos apps e os overrides do Flatpak.

Também remove o tema, os ícones b1n e o fontconfig. Os logs continuam em
`~/.local/state/b1n-dark/logs/`, para diagnóstico; apague a pasta se não quiser mantê-los. Em teste numa sessão Xfce, os painéis voltaram ao
padrão do Xfce. `--keep-xfce` mantém o visual do Xfce e reverte o resto. **Os aplicativos instalados não são removidos.**

## O que é instalado

```
b1n-dark-installer                   lançador (Central, --full, --theme, --uninstall)
installer/                           Central b1n (Python + GTK 3), catálogo e estilo
themes/b1n-dark/                     tema GTK 3/4 + xfwm4 + notificações (gerados por tools/gen_xfce_theme.py)
├── gtk-3.0/ · gtk-4.0/              apps GTK, Flatpak e libadwaita
├── xfwm4/                           janelas: barra de 24 px, contorno de 1px, — □ × à direita
└── xfce-notify-4.0/                 bolhas de notificação com marcador ciano
xfce/
├── terminal/b1n-dark.theme          esquema de cores do xfce4-terminal
└── wallpaper/                       mapa tático (3840×2160 e 1920×1080)
configs/
├── fontconfig/99-b1n-typography.conf
├── gtk/                             cantos retos, variáveis libadwaita, painel do Xfce e botões de janela
├── qt/ · session/                   paleta e QSS do qt5ct/qt6ct, QT_QPA_PLATFORMTHEME no ~/.xsessionrc
├── gtksourceview/b1n-dark.xml       esquema de cores dos editores GtkSourceView
├── wallpaper/b1n-dark-map.svg       papel de parede vetorial (origem)
└── apps/                            perfis: VS Code, Flameshot, Firefox (políticas, user.js,
                                     userChrome.css) e Chrome (initial_preferences)
scripts/
├── full-install.sh                  instalação completa em fases (--full)
├── install.sh · uninstall.sh · apply-xfce.sh · setup-apps.sh · apply-app-profiles.sh
├── verify.sh · report.sh            conferência (--check) e relatório de diagnóstico (--report)
├── build-dist.sh                    gera o .deb e o .run em dist/
└── lib/common.sh · lib/profile_tools.py
tools/                               geradores (tema Xfce, botões GTK, papel de parede)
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
  Painéis e menus têm uma única borda de 1px.
- **Seleção:** âmbar em texto e listas Qt/GTK. No menu Whisker, grafite com marcador âmbar; na barra e
  na dock, traço âmbar embaixo do item ativo.
- **Barra de título fina:** 24 px, título à esquerda e botões — □ × de traço fino à direita. O fechar
  fica vermelho no hover. Bordas de 3 px (contorno de 1px) para dar onde segurar ao redimensionar.
- **Tipografia:** *IBM Plex Sans* 10 na interface e *JetBrains Mono* 10 no terminal e em campos de largura fixa,
  aplicadas nas xsettings (GTK), no xfwm4, no qt5ct/qt6ct e no fontconfig. Algarismos tabulares e zero cortado via
  fontconfig.
- **Thunar:** visão em detalhes com pastas expansíveis; terminal com JetBrains Mono 11 e cursor âmbar.

### Ícones

**[Kora](https://github.com/bikass/kora)** (`b1n-Kora`, padrão): ícones de apps arredondados e
coloridos, pastas azuis e glifos claros na bandeja, que combinam com o painel escuro. A versão é fixa
(v2.0.6, GPL-3.0), baixada do GitHub e montada no seu HOME, sem root e sem executar código baixado
(se você já tem um clone em `~/kora`, ele é usado). O que o Kora não desenha vem do Papirus-Dark. Vale
para GTK, Qt e Flatpak. Se o download falhar, o instalador cai no Papirus-Dark com pastas petróleo.

```bash
./scripts/install.sh --icons kora-grey     # Kora com pastas cinza
./scripts/install.sh --icons nordzy-teal   # Nordzy escuro, pastas petróleo
```

### Estados e papel de parede

![Estados](docs/img/preview-estados.png)

O papel de parede é um **mapa tático vetorial** (`tools/gen_wallpaper.py`, rasterizado em 4K por
`tools/raster-wallpaper.js`): malha de ruas, rio, curvas de nível, geofence em ciano e marcadores, com
contraste baixo para não competir com as janelas. Vale na área de trabalho e, com a etapa `login`, na
tela de login.

![Papel de parede](docs/img/preview-wallpaper.jpg)

## Padronização entre toolkits e formatos

| Tipo de app | Como recebe o tema |
|---|---|
| Qt (`.deb`): qBittorrent, Wireshark, Flameshot | `qt5ct`/`qt6ct` com a paleta b1n (21 papéis), fontes b1n e QSS de cantos retos; `QT_QPA_PLATFORMTHEME=qt5ct` no `~/.xsessionrc` |
| GTK 3/4 (`.deb`) | tema `b1n-dark` pelas xsettings do Xfce, `settings.ini` e GSettings + `gtk.css` |
| libadwaita | `~/.config/gtk-4.0/gtk.css` (cores nomeadas) e `color-scheme=prefer-dark` |
| Flatpak | `flatpak override --user` com acesso a `~/.themes`, ícones, `gtk-{3.0,4.0}` e fontconfig, mais `GTK_THEME=b1n-dark` |
| Firefox | tema "Sistema" com as cores do GTK b1n-dark, barra do xfwm4, cantos retos ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Chrome / Chromium | tema GTK com as cores do b1n-dark e moldura do xfwm4 ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Electron (VS Code, Discord, Teams, ChatGPT, Claude) | barra de título do xfwm4 quando o app usa a do sistema (o perfil do VS Code já ativa); ajustes em [`docs/app-overrides.md`](docs/app-overrides.md) |

> Apps Electron que desenham a própria barra de título (Discord, Spotify, ChatGPT, Claude) mantêm os
> botões deles: o sistema não consegue trocá-los.

## Aplicativos e método de instalação

| App | Método | Por quê |
|---|---|---|
| qBittorrent | APT (Debian) | pacote oficial da distribuição, atualizado pelo `apt` |
| Wireshark | APT (Debian) | `dumpcap` com capabilities e usuário no grupo `wireshark` para capturar sem root |
| Flameshot | APT (Debian) | pacote oficial da distribuição. Capturas em `~/Imagens/Capturas`; o perfil põe o Print Screen no Flameshot |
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

- **Debian 13 (trixie)** com Xfce 4.20 (`task-xfce-desktop`), na sessão X11 (a de Wayland do Xfce ainda
  é experimental)
- Outras distribuições com Xfce 4.18+ e base Debian devem funcionar, pois tudo passa pelo `xfconf`
- Para quem vem da versão KDE na mesma máquina: rode antes `git checkout kde-final && ./scripts/uninstall.sh`
  e depois `git checkout main`
- `sudo` configurado para o seu usuário (modo terminal) ou `pkexec` (Central)
- Central: `python3-gi` e `gir1.2-gtk-3.0` (o lançador oferece instalar)

## Licença

MIT
