# debian-cinnamon-b1n-dark

Tema **b1n dark** (`b1n-dark`) para o desktop **Cinnamon no Debian**, com provisionamento
pós-instalação automatizado. Não gera ISO: roda sobre um Debian já instalado.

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

## Instalação rápida

```bash
git clone https://github.com/brenowiler/debian-cinnamon-b1n-dark.git
```

```bash
cd debian-cinnamon-b1n-dark && ./scripts/install.sh
```

Provisionamento completo (atualização do Debian, Flatpak + Flathub e os 10 aplicativos) mais o tema:

```bash
./scripts/install.sh --with-apps
```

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

Etapas: `system base flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord whatsie spotify`.
Uma etapa que falha não interrompe as demais, e um resumo é exibido no final.

### `scripts/uninstall.sh`

```bash
./scripts/uninstall.sh
```

```bash
./scripts/uninstall.sh --system
```

Restaura os gsettings originais, remove o tema e o fontconfig, limpa os blocos gerenciados
em `~/.config/gtk-{3.0,4.0}/gtk.css` e `~/.xsessionrc` e restaura os overrides do Flatpak.
**Os aplicativos instalados não são removidos.**

## O que é instalado

```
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
└── session/xsessionrc.sh            → ~/.xsessionrc (Qt segue o GTK)
scripts/
├── install.sh · setup-apps.sh · uninstall.sh
└── lib/common.sh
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

## Padronização `.deb` × Flatpak

| Camada | Mecanismo |
|---|---|
| Apps GTK 3 (`.deb`) | tema `b1n-dark` via gsettings + `~/.config/gtk-3.0/gtk.css` |
| Apps GTK 4 / libadwaita | `~/.config/gtk-4.0/gtk.css` (cores nomeadas + variáveis CSS) e `color-scheme=prefer-dark` |
| Apps Qt (qBittorrent, Wireshark, Flameshot) | `QT_QPA_PLATFORMTHEME=gtk3` + `qt{5,6}-gtk-platformtheme` |
| Apps Flatpak | `flatpak override` com leitura de `~/.themes`, `~/.icons`, `xdg-data/{themes,icons}`, `xdg-config/gtk-{3.0,4.0}` e `xdg-config/fontconfig`, mais `GTK_THEME=b1n-dark` |
| Electron/Chromium (Chrome, VS Code, Discord, Spotify) | ajustes por app em [`docs/app-overrides.md`](docs/app-overrides.md) |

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
| Flameshot | APT (Debian) | pacote oficial da distribuição |
| Google Chrome | `.deb` oficial do Google | o pacote registra o repositório do Google e passa a atualizar pelo `apt`. O `.deb` temporário é apagado |
| Visual Studio Code | repositório oficial Microsoft | `vscode.sources` + `/usr/share/keyrings/microsoft.gpg`, os mesmos caminhos da documentação da Microsoft, sem duplicar o repositório |
| DBeaver CE | repositório oficial `dbeaver.io` | atualiza pelo `apt`. O JRE vem embutido no pacote |
| HopToDesk | `.deb` oficial, com fallback para o Flathub | URL configurável em `HOPTODESK_DEB_URL`. O arquivo é validado com `dpkg-deb` antes da instalação e, se falhar, usa `com.hoptodesk.HopToDesk` |
| Discord | Flathub (`com.discordapp.Discord`) | o `.deb` oficial não tem repositório e não se atualiza sozinho |
| Whatsie | Flathub (`com.ktechpit.whatsie`) | distribuição oficial do projeto |
| Spotify | Flathub (`com.spotify.Client`) | evita a rotação frequente da chave do repositório APT do Spotify |

## Requisitos

- Debian 12 (bookworm) ou 13 (trixie) com Cinnamon (`task-cinnamon-desktop`)
- `sudo` configurado para o seu usuário
- Pacotes ausentes em uma versão (ex.: `software-properties-common` no trixie) são detectados e pulados com aviso.

## Licença

MIT
