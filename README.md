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
cada aplicativo individualmente. O botão **Instalar tudo** faz a instalação completa. A parte de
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
| `./b1n-dark-installer --full` | instalação completa no terminal: Debian atualizado, apps, tema e perfis |
| `./b1n-dark-installer --theme` | só o tema e os perfis |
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
| `--no-profiles` | não aplica os perfis visuais dos apps |
| `--no-root` | nunca pede privilégios (a Central faz a parte de sistema via `pkexec`) |
| `--icon-folders COR` | cor das pastas: `grey` *(padrão, grafite)*, `darkcyan`, `paleorange`, `bluegrey` ou `blue` (Papirus original) |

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

Etapas: `system base flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord whatsie spotify telegram obs`.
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
├── cinnamon/apply-settings.sh       gsettings (tema, fontes, botões, prefer-dark, terminal)
├── fontconfig/99-b1n-typography.conf
├── gtk/sharp-corners.css            → ~/.config/gtk-3.0/gtk.css e ~/.config/gtk-4.0/gtk.css
├── gtk/libadwaita-vars.css          → ~/.config/gtk-4.0/gtk.css (libadwaita ≥ 1.6)
├── qt/b1n-dark.conf · b1n-dark.qss  → qt5ct/qt6ct (paleta de 21 papéis + QSS Fusion quadrado)
├── apps/                            perfis do VS Code e do Flameshot
└── session/xsessionrc.sh            → ~/.xsessionrc (QT_QPA_PLATFORMTHEME=qt5ct)
scripts/
├── install.sh · setup-apps.sh · uninstall.sh · apply-app-profiles.sh
├── build-dist.sh                    gera o .deb e o .run em dist/
└── lib/common.sh · lib/profile_tools.py
tools/                               geradores (decoração Muffin, botões, paleta Qt)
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

- **Geometria:** `border-radius: 0` em janelas, decorações, `.csd`, headerbar, popovers, menus, abas,
  botões e entradas.
- **Botões de janela:** à direita, `menu:minimize,maximize,close`, com traço de 1px (— □ ×). O fechar fica
  vermelho no hover.
- **Tipografia:** *IBM Plex Sans* (fallback: Inter) na interface e *JetBrains Mono* (fallback: IBM Plex Mono)
  em terminal, relógio do painel, calendário, OSD, campos de busca e colunas numéricas. Algarismos
  tabulares (`tnum`) e zero cortado (`zero`) são ativados via fontconfig.

### Ícones

**Papirus-Dark com pastas grafite** (`b1n-Papirus-Dark`). As pastas ficam neutras e a cor fica para o
que é estado (ciano ativo, âmbar seleção, vermelho alerta). O tema é criado no seu HOME, sem root: ele
herda o Papirus-Dark e só troca os ícones de pasta. Outras cores com `--icon-folders`:

![Opções de ícones](docs/img/icones.png)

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

## Padronização `.deb` × Flatpak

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
| Whatsie | Flathub (`com.ktechpit.whatsie`) | distribuição oficial do projeto |
| Spotify | Flathub (`com.spotify.Client`) | evita a rotação frequente da chave do repositório APT do Spotify |
| Telegram | Flathub (`org.telegram.desktop`) | atualiza sozinho. Se o Telegram oficial (tarball) ou o `telegram-desktop` já existirem, são mantidos |
| OBS Studio | Flathub (`com.obsproject.Studio`) | distribuição Linux oficial do projeto, com codecs e plugins incluídos. Um `obs-studio` do apt já instalado é mantido |

## Requisitos

- Debian 12 (bookworm) ou 13 (trixie) com Cinnamon (`task-cinnamon-desktop`)
- **Linux Mint 22.x** (base Ubuntu 24.04): testado no Mint 22.3. O LMDE (base Debian) também é compatível
- Funciona em qualquer derivado do Debian (`ID_LIKE` com `debian`) e em qualquer idioma do sistema
- `sudo` configurado para o seu usuário (modo terminal) ou `pkexec` (Central)
- Central: `python3-gi` e `gir1.2-gtk-3.0` (dependências do `.deb`; o lançador oferece instalar)
- Pacotes ausentes em uma versão (ex.: `software-properties-common` no trixie) são detectados e pulados com aviso.

## Licença

MIT
