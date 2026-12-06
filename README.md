# cinnamon-b1n-dark

Tema **b1n dark** (`b1n-dark`) para o desktop **Cinnamon** no **Debian, Linux Mint e derivados**, com
provisionamento pós-instalação automatizado. Não gera ISO: roda sobre um sistema já instalado.

Interface técnica, escura e de alta legibilidade, inspirada em centros de comando,
análise forense, monitoramento de feeds/CCTV, biometria, logs e geolocalização.

**Render real:** apps GTK 3 com decoração do Metacity/Muffin usando o tema:

![Desktop real](docs/img/preview-desktop-real.png)

**Simulação** do painel, menu, calendário, alt-tab, OSD e notificação, feita a partir do `cinnamon.css`
(o shell do Cinnamon não pode ser renderizado fora de uma sessão real):

![Simulação Cinnamon](docs/img/preview-cinnamon-mockup.png)

| Muffin (decoração de janelas) | GTK 3 |
|---|---|
| ![Prévia Muffin](docs/img/preview-muffin.png) | ![Prévia GTK 3](docs/img/preview-gtk3.png) |

---

## Central b1n: o instalador

A **Central b1n** é uma loja no estilo Discover que instala ou remove o tema, os perfis visuais e
cada aplicativo individualmente. O botão **Instalar tudo** faz a instalação completa, incluindo o layout macOS (barra superior + dock). A parte de
sistema roda em uma única autorização `pkexec`, com plano de execução e log ao vivo. A Central já
abre com a aparência b1n, mesmo antes de o tema ser instalado.

![Central b1n: início](docs/img/central-inicio.png)

| Categoria e fila | Detalhe | Aplicando |
|---|---|---|
| ![Categoria](docs/img/central-categoria.png) | ![Detalhe](docs/img/central-detalhe.png) | ![Progresso](docs/img/central-progresso.png) |

### Executáveis

`scripts/build-dist.sh` gera dois executáveis em `dist/`:

| Arquivo | Como usar |
|---|---|
| `b1n-dark-installer_VERSÃO_all.deb` | `sudo apt install ./b1n-dark-installer_*_all.deb`. Instala em `/opt/b1n-dark`, cria o comando `b1n-dark-installer` e o atalho **Central b1n** no menu do Cinnamon |
| `b1n-dark-installer-VERSÃO.run` | `chmod +x` e dois cliques (ou `./b1n-dark-installer-*.run`). Não instala nada: extrai em um diretório temporário e abre a Central |

```bash
./scripts/build-dist.sh
```

```bash
sudo apt install ./dist/b1n-dark-installer_1.0.0_all.deb
```

### Pelo repositório

```bash
git clone https://github.com/brenowiler/cinnamon-b1n-dark.git
```

```bash
cd cinnamon-b1n-dark && ./b1n-dark-installer
```

O lançador também funciona sem interface gráfica:

| Comando | Efeito |
|---|---|
| `./b1n-dark-installer` | abre a Central |
| `./b1n-dark-installer --full` | instalação completa no terminal: Debian atualizado, apps, tema, perfis e layout macOS (barra superior + dock) |
| `./b1n-dark-installer --theme` | só o tema, os perfis e o layout macOS (sem apps) |
| `./b1n-dark-installer --uninstall` | remove o tema (os apps continuam instalados) |
| `./b1n-dark-installer --dry-run` | abre a Central em modo simulação, sem executar nada |

Depois, recarregue o Cinnamon com **Ctrl+Alt+Esc**. O login seguinte aplica as variáveis de sessão
(apps Qt, grupo `wireshark`, permissões do Flatpak).

> Rode os scripts como **seu usuário**, não como root. O `sudo` é pedido só quando necessário.

## Opções

### `scripts/install.sh`

| Flag | Efeito |
|---|---|
| `--user` | *(padrão)* tema em `~/.themes`, fontconfig em `~/.config/fontconfig/conf.d` |
| `--system` | tema em `/usr/share/themes`, fontconfig em `/etc/fonts/conf.d`, override Flatpak `--system` (o tema também é espelhado em `~/.themes` para o sandbox Flatpak) |
| `--with-apps` | executa `scripts/setup-apps.sh` antes de instalar o tema |
| `--no-settings` | não aplica gsettings |
| `--no-flatpak` | não aplica overrides do Flatpak |
| `--no-gtk-env` | não define `GTK_THEME=b1n-dark` nos apps Flatpak |
| `--no-wallpaper` | mantém o papel de parede atual |
| `--solid-wallpaper` | fundo sólido grafite em vez do mapa tático |
| `--no-profiles` | não aplica os perfis visuais dos apps |
| `--layout MODO` | `mac` *(padrão: painel no topo + dock Plank Reloaded, instalado se faltar)* ou `classic` (não mexe no painel) |
| `--no-layout` | o mesmo que `--layout classic` |
| `--no-root` | nunca pede privilégios (a Central faz a parte de sistema via `pkexec`) |
| `--icons TEMA` | `nordzy-teal` *(padrão: Nordzy escuro, pastas petróleo)*, `nordzy` (pastas azul Nord), `kora-teal`, `kora-pgrey`, `kora` ou `papirus` |
| `--icon-folders COR` | com `--icons papirus`: `grey` *(padrão)*, `darkcyan`, `paleorange`, `bluegrey` ou `blue` (Papirus original) |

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

Etapas: `system base cli flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams whatsie spotify telegram obs chatgpt claude dock mint`.
Uma etapa que falha não interrompe as demais, e um resumo é exibido no final. `--remove` desinstala
os apps indicados (os repositórios configurados são mantidos).

### `scripts/apply-app-profiles.sh`

```bash
./scripts/apply-app-profiles.sh --only vscode,flameshot
```

```bash
./scripts/apply-app-profiles.sh --restore
```

Mescla os ajustes b1n nas configurações de VS Code, Chrome, Flameshot, Wireshark e DBeaver sem apagar
as suas. O original de cada arquivo é salvo uma vez e restaurado com `--restore`.

### `scripts/apply-layout.sh` (barra superior + dock, estilo macOS)

![Layout macOS](docs/img/preview-layout-mac.png)

Faz parte da instalação do zero (`--full`, `install.sh` e **Instalar tudo** na Central). Para ficar
com o painel clássico, use `--layout classic`. Para aplicar ou reaplicar só o layout:

```bash
sudo ./scripts/setup-apps.sh --only dock --no-upgrade
```

```bash
./scripts/apply-layout.sh --mac
```

Para voltar exatamente ao painel anterior:

```bash
./scripts/apply-layout.sh --restore
```

- **Barra superior:** o painel do Cinnamon vai para o topo com 28 px. O menu fica à esquerda, o relógio
  no centro, e bandeja, notificações, rede, som e energia à direita. A lista de janelas sai do painel,
  porque o dock faz esse papel. Os applets que você já tinha mantêm as configurações (formato do
  relógio etc.). Outros painéis e monitores não são alterados.
- **Dock:** [Plank Reloaded](https://github.com/zquestz/plank-reloaded) centralizado embaixo, com o tema `b1n-dark` (grafite, borda de 1px, cantos retos, sem
  sombra, fundo translúcido, sublinhado petróleo nos apps abertos), ícones de 36 px, zoom leve e ocultação inteligente (some só quando uma janela encosta nele).
  Os lançadores são os apps instalados: Nemo, navegador, terminal, VS Code, Telegram, Discord, Teams,
  Whatsie, ChatGPT, Claude, Spotify, OBS, DBeaver e Configurações. Para fixar outro app, arraste-o do
  menu para o dock; para tirar, arraste para fora. O dock inicia junto com a sessão.
- **Reversão:** painéis, applets, a configuração do Plank e os lançadores anteriores são salvos em
  `~/.local/state/b1n-dark/layout/` antes de qualquer mudança. O `--restore`, o `uninstall.sh` e o
  item "Layout macOS" da Central restauram tudo.

Se a barra não se reposicionar na hora, reinicie o Cinnamon com **Ctrl+Alt+Esc**. Na prévia, o dock é
uma renderização real do Plank com o tema; a barra superior é ilustrativa, porque o painel do Cinnamon
não roda fora de uma sessão.

### `scripts/uninstall.sh`

```bash
./scripts/uninstall.sh
```

```bash
./scripts/uninstall.sh --system
```

Restaura os gsettings originais e os perfis dos apps, remove o tema e o fontconfig, limpa os blocos
gerenciados em `~/.config/gtk-{3.0,4.0}/gtk.css` e `~/.xsessionrc`, restaura qt5ct/qt6ct e os
overrides do Flatpak. Depois disso, o HOME volta byte a byte ao estado anterior (verificado em teste).
**Os aplicativos instalados não são removidos.**

## O que é instalado

```
b1n-dark-installer                   lançador (Central, --full, --theme, --uninstall)
installer/
├── b1n_installer.py                 Central b1n (Python + GTK 3)
├── catalog.json                     itens, categorias, método, detecção e dependências
└── installer.css                    estilo da Central (mesma escala do tema)
themes/b1n-dark/
├── index.theme                      Name=b1n dark · ButtonLayout=menu:minimize,maximize,close
├── cinnamon/cinnamon.css            painel, menus, applets, calendário, alt-tab, OSD, notificações
├── cinnamon/thumbnail.png
├── metacity-1/metacity-theme-3.xml  decoração Muffin: cantos retos, borda 1px, botões lineares
├── gtk-3.0/gtk.css                  base Adwaita dark + paleta b1n + border-radius 0
└── gtk-4.0/gtk.css                  base Default dark + paleta b1n + border-radius 0
configs/
├── cinnamon/apply-settings.sh       gsettings (tema, fontes, botões, prefer-dark, terminal, Nemo, xed)
├── fontconfig/99-b1n-typography.conf
├── wallpaper/b1n-dark-map.svg       papel de parede (mapa tático vetorial)
├── gtk/sharp-corners.css            → ~/.config/gtk-3.0/gtk.css e ~/.config/gtk-4.0/gtk.css
├── gtk/libadwaita-vars.css          → ~/.config/gtk-4.0/gtk.css (libadwaita ≥ 1.6)
├── gtksourceview/b1n-dark.xml       esquema de cores do xed, gedit e outros editores GtkSourceView
├── qt/b1n-dark.conf · b1n-dark.qss  → qt5ct/qt6ct (paleta de 21 papéis + QSS Fusion quadrado)
├── apps/                            perfis do VS Code e do Flameshot
└── session/xsessionrc.sh            → ~/.xsessionrc (QT_QPA_PLATFORMTHEME=qt5ct + escala HiDPI do Qt)
scripts/
├── install.sh · setup-apps.sh · uninstall.sh · apply-app-profiles.sh
├── lib/recolor_icons.py             gera o b1n-Kora (opção --icons kora-teal)
├── build-dist.sh                    gera o .deb e o .run em dist/
└── lib/common.sh · lib/profile_tools.py
tools/                               geradores (decoração Muffin, botões, paleta Qt, papel de parede)
docs/
└── app-overrides.md                 Chrome, VS Code, Discord, Spotify, DBeaver…
```

### Idempotência e reversão

- Arquivos do usuário recebem **blocos delimitados** (`>>> b1n-dark >>>` … `<<< b1n-dark <<<`).
  Reinstalar substitui o bloco, e o conteúdo fora dele é preservado.
- Os valores originais dos gsettings e os arquivos de override do Flatpak são salvos **uma única vez**,
  em `~/.local/state/b1n-dark/`, e restaurados pelo `uninstall.sh`.
- O tema é copiado para um diretório temporário e movido de forma atômica.

## Direção visual

| Papel | Cor | Uso |
|---|---|---|
| `bg0` | `#121619` | fundo principal (grafite) |
| `bg1` | `#181d22` | painéis, barras de título, listas (azul-petróleo escuro) |
| `bg2` / `bg3` | `#1e252b` / `#252d34` | hover, campos, pressionado |
| `border` | `#2a323a` | divisórias de 1px |
| `fg` / `fg-dim` | `#d5dbe0` / `#8b97a2` | texto principal / secundário |
| **ciano** | `#2ec4b6` | ativo, sincronizado, progresso |
| **âmbar** | `#e0a23a` | seleção, foco, item corrente |
| **vermelho** | `#d0505a` | bloqueio, alerta, fechar |
| **verde** | `#8fcf4f` | ok, online (`Ping_OK`), sucesso |
| **amarelo** | `#e3c84a` | aviso, sem resultado |
| `sel` / `chip` | `#2f3a42` / `#183d40` | linha selecionada / filtro ligado |

- **Geometria:** `border-radius: 0` em janelas, decorações, `.csd`, headerbar, popovers, menus, abas,
  botões e entradas.
- **Seleção em listas:** grafite claro com marcador âmbar (traço à esquerda em listas, linhas finas acima
  e abaixo em tabelas), como nos painéis de rastreamento. Texto selecionado continua com fundo âmbar.
- **Filtros e alternâncias ligados:** "chip" com fundo petróleo e texto ciano (`filter.English`).
- **Status:** verde para ok, amarelo para aviso e vermelho para erro, no GTK, no terminal e no VS Code.
- **Barra de título fina:** 26 px nas janelas do Muffin e 28 px nas barras CSD. O Muffin do Cinnamon 6
  desenha as decorações a partir do CSS do GTK 3 (`headerbar.titlebar.default-decoration`); o
  `metacity-theme-3.xml` fica para versões antigas do Cinnamon.
- **Botões de janela:** à direita, `menu:minimize,maximize,close`, com traço de 1px (— □ ×). O fechar fica
  vermelho no hover.
- **Tipografia:** *IBM Plex Sans* (fallback: Inter) na interface e *JetBrains Mono* (fallback: IBM Plex Mono)
  em terminal, relógio do painel, calendário, OSD, campos de busca e colunas numéricas. Algarismos
  tabulares (`tnum`) e zero cortado (`zero`) são ativados via fontconfig.

### Ícones

**[Nordzy](https://github.com/alvatip/Nordzy-icon) escuro com pastas petróleo** (`b1n-Nordzy`, padrão).
Traço limpo e a paleta Nord dessaturada, inclusive nos ícones de apps (Discord, Telegram, Spotify e VS Code
ficam em tons suaves, sem as cores fortes das marcas). Pastas e arquivos são sempre preenchidos, em
petróleo suave (`#8fbcbb`), também nos tamanhos pequenos da lista e da árvore do Nemo (as versões de
contorno do Nordzy para 16–24 px são removidas). Painel e menus seguem com os ícones simbólicos.

- Versão fixa (commit `53d70e6`, GPL-3.0), baixada e montada no seu HOME, sem root. O instalador refaz
  os passos do `install.sh` do projeto (variante escura e cor das pastas) sem executar código baixado.
- Apelidos para o que o Nordzy desenha com outro nome: xed, Configurações do Cinnamon, Whatsie e o
  Teams do Flathub. Wireshark, DBeaver, ChatGPT e Claude não têm ícone no Nordzy e usam o original.
- O mesmo tema vale para os apps GTK, Qt (qt5ct/qt6ct) e Flatpak. Removido pelo `uninstall.sh`.

```bash
./scripts/install.sh --icons nordzy
```

```bash
./scripts/install.sh --icons kora-teal
```

Comparação com as alternativas avaliadas (Kora, Papirus, Colloid, Qogir e MoreWaita):

![Opções de ícones](docs/img/icones.png)

### Estados e papel de parede

App GTK 3 real com o tema (render em Xvfb): lista com seleção grafite e marcador âmbar, filtros ligados,
tabela selecionada e textos de status.

![Estados](docs/img/preview-estados.png)

O papel de parede padrão é um **mapa tático vetorial** (SVG gerado por `tools/gen_wallpaper.py`): malha de
ruas, rio, curvas de nível, geofence em ciano e marcadores. É todo sintético, com contraste baixo para não
competir com os ícones, e fica nítido em qualquer resolução e escala. Para um fundo liso, use
`--solid-wallpaper`.

![Papel de parede](docs/img/preview-wallpaper.jpg)

### Consistência entre toolkits

A mesma escala vale para o shell, GTK 3, GTK 4, libadwaita, Qt, os apps com perfil e a própria Central:

| Uso | Fonte | Tamanho | Peso |
|---|---|---|---|
| texto de interface | IBM Plex Sans | 10 pt | 400 |
| títulos de janela e de seção | IBM Plex Sans | 10 pt | 500 / 600 |
| texto secundário | IBM Plex Sans | 9 pt | 400 |
| código, terminal, logs, relógio | JetBrains Mono | 10 / 9,5 pt | 400 |
| rótulos técnicos (subtítulo, status, badges) | JetBrains Mono | 8,5 pt | 400 / 500 |
| destaque (OSD, títulos grandes) | IBM Plex Sans | 20 pt | 600 |

- **Botões de janela idênticos** em SSD (Muffin), CSD GTK 3, CSD GTK 4 e libadwaita: glifos SVG de 1px,
  hover `#252d34` e fechar vermelho.
- **Estados iguais em todos os toolkits:** ação sugerida e switches em ciano, destrutiva em vermelho,
  seleção em âmbar. Janelas sem foco mantêm as superfícies e só esmaecem texto e seleção (`#8a6528`).
- **Bordas:** janela com foco `#3a4550`, sem foco `#2a323a`, igual no Muffin e nas janelas CSD.
- **Mesmo padrão fora das xsettings:** `~/.config/gtk-{3.0,4.0}/settings.ini` repete tema, ícones, fonte,
  `gtk-decoration-layout` (— □ × à direita) e a renderização. Vale para apps Flatpak sem portal, apps
  abertos com `sudo`/`pkexec` e sessões fora do Cinnamon.
- **Nitidez:** antialiasing subpixel (`rgba`, ordem RGB) com hinting leve no Cinnamon e no fontconfig.
  Apps Qt seguem a escala do Cinnamon sem arredondar (`QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough`),
  inclusive dentro do Flatpak. Assim 125 % e 150 % ficam nítidos em vez de borrados ou grandes demais.
- **Fallback monoespaçado:** se a JetBrains Mono faltar, o fontconfig cai para IBM Plex Mono, Ubuntu Mono
  ou DejaVu Sans Mono, nunca para uma fonte proporcional (o terminal não fica com letras espaçadas).

### Integração com o Cinnamon e o Linux Mint

- **Nemo** abre as pastas em **lista** ([prévia](docs/img/preview-nemo.png)), no tamanho 1:1 e igual em todas as pastas (ignora o zoom guardado
  por pasta), com datas na mesma fonte da interface e ícones Nordzy.
  A barra lateral abre em **árvore** (pasta pessoal, favoritos e sistema de arquivos), expandindo o
  caminho até a pasta atual.
- **xed** (editor do Mint) usa o esquema `b1n-dark` e a fonte monoespaçada do sistema, sem minimapa.
  O esquema também é instalado para GtkSourceView 3, 4 e 5 (gedit, Mousepad e outros).
- **Tela de login** (etapa `mint`): o slick-greeter do Mint passa a usar o tema b1n dark, os ícones,
  a IBM Plex Sans e o fundo `#121619` sem a grade de pontos. O `slick-greeter.conf` original é salvo e
  volta com `setup-apps.sh --remove mint`.
- **Print Screen** abre a seleção de área do Flameshot e **Shift+Print** copia a tela inteira. Os atalhos
  originais do Cinnamon são salvos e restaurados.
- Mint Update, Gerenciador de Programas, Drivers e as Configurações do Sistema seguem o tema, pois são
  apps GTK 3 e leem as mesmas xsettings.

## Padronização `.deb` × Flatpak

Botões de janela e fonte iguais em qualquer formato de pacote:

| Tipo de app | Botões — □ × à direita | Fonte |
|---|---|---|
| GTK 3/4 `.deb` (Nemo, xed, Mint) | `button-layout` do Cinnamon + `gtk-decoration-layout` | xsettings (IBM Plex Sans 10) |
| GTK/libadwaita Flatpak | `settings.ini` + `GTK_THEME` montados no sandbox | `xdg-config/fontconfig` montado no sandbox |
| Qt `.deb` e Flatpak (qBittorrent, Wireshark, Flameshot, OBS, Telegram) | decoração do Muffin (SSD) | qt5ct/qt6ct com fontes explícitas |
| Electron (Chrome, VS Code, Discord, Teams, ChatGPT, Claude) | Muffin quando o app usa barra de título do sistema (perfis do VS Code e do Chrome já ativam) | fontconfig |

> Apps Electron que desenham a própria barra de título (Discord, Spotify, ChatGPT, Claude) mantêm os
> botões deles: o sistema não consegue trocá-los.

| Camada | Mecanismo |
|---|---|
| Apps GTK 3 (`.deb`) | tema `b1n-dark` via gsettings + `~/.config/gtk-3.0/gtk.css` |
| Apps GTK 4 / libadwaita | `~/.config/gtk-4.0/gtk.css` (cores nomeadas + variáveis CSS) e `color-scheme=prefer-dark` |
| Apps Qt (qBittorrent, Wireshark, Flameshot) | `QT_QPA_PLATFORMTHEME=qt5ct` (vale para Qt 5 e Qt 6) + paleta e QSS b1n em `qt5ct`/`qt6ct`. O platformtheme `gtk3` não entrega paleta ao Qt 5, por isso não é usado |
| Apps Flatpak | `flatpak override` com leitura de `~/.themes`, `~/.icons`, `xdg-data/{themes,icons}`, `xdg-config/gtk-{3.0,4.0}` e `xdg-config/fontconfig`, mais `GTK_THEME=b1n-dark` |
| Electron/Chromium (Chrome, VS Code, Discord, Spotify) | perfis automáticos (VS Code, Chrome) e ajustes manuais em [`docs/app-overrides.md`](docs/app-overrides.md) |

> **Por que não `--filesystem=/usr/share/themes`?** O Flatpak reserva `/usr` para o runtime e não monta
> esse caminho do host dentro do sandbox (o override é aceito, mas não tem efeito). Por isso o tema é sempre
> disponibilizado em `~/.themes`, inclusive no modo `--system`.
>
> **`GTK_THEME` e libadwaita:** apps libadwaita estilizados por um tema GTK completo podem apresentar
> pequenas falhas visuais. Se isso acontecer, reinstale com `--no-gtk-env`. As cores e os cantos retos
> continuam valendo via `~/.config/gtk-4.0/gtk.css`.

## Aplicativos e método de instalação

| App | Método | Por quê |
|---|---|---|
| qBittorrent | APT (Debian) | pacote oficial da distribuição, atualizado pelo `apt` |
| Wireshark | APT (Debian) | `dumpcap` com capabilities e usuário no grupo `wireshark` para capturar sem root |
| Flameshot | APT (Debian) | pacote oficial da distribuição. O perfil liga **Print Screen** ao Flameshot (seleção de área) e **Shift+Print** à tela inteira; capturas em `~/Imagens/Capturas` |
| Google Chrome | `.deb` oficial do Google | o pacote registra o repositório do Google e passa a atualizar pelo `apt`. O `.deb` temporário é apagado |
| Visual Studio Code | repositório oficial Microsoft | `vscode.sources` + `/usr/share/keyrings/microsoft.gpg`, os mesmos caminhos da documentação da Microsoft, sem duplicar o repositório |
| DBeaver CE | repositório oficial `dbeaver.io` | atualiza pelo `apt`. O JRE vem embutido no pacote |
| HopToDesk | `.deb` oficial, com fallback para o Flathub | URL configurável em `HOPTODESK_DEB_URL`. O arquivo é validado com `dpkg-deb` antes da instalação e, se falhar, usa `com.hoptodesk.HopToDesk` |
| Discord | Flathub (`com.discordapp.Discord`) | o `.deb` oficial não tem repositório e não se atualiza sozinho |
| [Teams for Linux](https://flathub.org/en/apps/com.github.IsmaelMartinez.teams_for_linux) | Flathub (`com.github.IsmaelMartinez.teams_for_linux`) | cliente não oficial do Microsoft Teams, de código aberto (a Microsoft encerrou o app oficial para Linux); atualiza pelo Flathub |
| Whatsie | Flathub (`com.ktechpit.whatsie`) | distribuição oficial do projeto |
| Spotify | Flathub (`com.spotify.Client`) | evita a rotação frequente da chave do repositório APT do Spotify |
| Telegram | Flathub (`org.telegram.desktop`) | atualiza sozinho. Se o Telegram oficial (tarball) ou o `telegram-desktop` já existirem, são mantidos |
| OBS Studio | Flathub (`com.obsproject.Studio`) | distribuição Linux oficial do projeto, com codecs e plugins incluídos. Um `obs-studio` do apt já instalado é mantido |
| ChatGPT | `.deb` oficial da OpenAI ([guia](https://learn.chatgpt.com/pt-BR/docs/linux/linux-app)) | o pacote registra o repositório da OpenAI e passa a atualizar pelo `apt`. O `.deb` é validado com `dpkg-deb` antes de instalar (URL configurável em `CHATGPT_DEB_URL`). amd64/arm64 |
| Claude | repositório APT oficial da Anthropic ([guia](https://code.claude.com/docs/pt/desktop-linux)) | chave verificada pela impressão digital `31DD DE24 DDFA B679 F42D 7BD2 BAA9 29FF 1A7E CACE` antes de ser gravada. Comando `claude-desktop`. amd64/arm64 |
| Plank Reloaded | repositório APT oficial do mantenedor (etapa `dock`) | continuação mantida do Plank (o original está parado desde ~2019), com foco no Cinnamon. Chave verificada pela impressão digital `B6DE 3514 E07E 30BB 5F40 8D74 E49B 7E00 0022 8DDD` antes de ser gravada; pacotes `ubuntu` no Mint/Ubuntu e `debian` no Debian. Só amd64: em outras arquiteturas, ou se o repositório falhar, instala o `plank` da distribuição. Só instala; o layout é aplicado por `apply-layout.sh` |
| git, curl, wget, gh, whois | APT (etapa `cli`) | ferramentas de linha de comando; o `gh` vem do repositório da distribuição |

## Requisitos

- Debian 12 (bookworm) ou 13 (trixie) com Cinnamon (`task-cinnamon-desktop`)
- **Linux Mint 22.x** (base Ubuntu 24.04): testado no Mint 22.3. O LMDE (base Debian) também é compatível
- Funciona em qualquer derivado do Debian (`ID_LIKE` com `debian`) e em qualquer idioma do sistema
- `sudo` configurado para o seu usuário (modo terminal) ou `pkexec` (Central)
- Central: `python3-gi` e `gir1.2-gtk-3.0` (dependências do `.deb`; o lançador oferece instalar)
- Pacotes ausentes em uma versão (ex.: `software-properties-common` no trixie) são detectados e pulados com aviso.
- ChatGPT e Claude: amd64 ou arm64. A OpenAI lista oficialmente Ubuntu 24.04+ e Debian 13 (o Mint 22 é
  base 24.04); a Anthropic, Ubuntu 22.04+ e Debian 12+.

## Licença

MIT
