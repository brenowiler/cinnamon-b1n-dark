# b1n dark para GNOME e Cinnamon

Tema **b1n dark** (`b1n-dark`) para o **Debian 13 (trixie) com GNOME 48** (Wayland ou X11), o
**Zorin OS 18** ([seção própria](#zorin-os-18-core-ou-pro)), o **Debian 13 com Cinnamon**
([seção própria](#cinnamon-debian-13)) ou o **Linux Mint Cinnamon** ([seção própria](#linux-mint-edição-cinnamon)), com provisionamento pós-instalação
automatizado. Não gera ISO: roda sobre um sistema já instalado.

Interface escura de contraste baixo com as cores do tema
[Equilux](https://github.com/ddnexus/equilux-theme): cinza neutro, sem tom azulado, seleção em cinza e
estados em tons pastel (paleta padrão, `--cores equilux`). A outra paleta, `--cores azul`, usa grafite médio
com destaque azul (referência visual: [Sierra](https://github.com/vinceliuice/Sierra-gtk-theme)). Nas duas,
cantos retos, contorno de 1 px e botões — □ × em traço fino; papel de parede da lua Europa. Mantém os cantos retos e o contorno de 1 px do b1n. Barra superior
suspensa com cantos retos, na disposição do [Flat Remix GNOME](https://github.com/daniruiz/flat-remix-gnome),
e dock translúcida embaixo. Áreas de trabalho numeradas na barra, como no Omarchy (`Super+1…5`).

![Área de trabalho](docs/img/preview-gnome-desktop.png)

| Data e hora: notificações + calendário | Menu do sistema |
|---|---|
| ![Calendário](docs/img/preview-gnome-calendario.png) | ![Sistema](docs/img/preview-gnome-sistema.png) |

![Visão geral](docs/img/preview-gnome-visao-geral.png)

> Capturas feitas num GNOME Shell real em Xvfb (ícones Papirus no teste; na instalação o padrão é o
> elementary com pastas cinza). As versões anteriores continuam nos branches [`xfce-final`](../../tree/xfce-final) (Xfce),
> [`kde-final`](../../tree/kde-final) (KDE Plasma 6) e [`cinnamon-final`](../../tree/cinnamon-final)
> (Cinnamon/Linux Mint, paleta antiga).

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

Ao final, **saia e entre de novo na sessão**: o GNOME só carrega as extensões novas (barra suspensa,
dock, bandeja) no próximo login, e é quando os apps já abertos, o grupo `wireshark` e as permissões do
Flatpak passam a valer.

**Se algo der errado:**

```bash
./b1n-dark-installer --report
```

O comando gera `~/b1n-dark-relatorio-*.txt` com os dados do sistema, a conferência e os logs. Veja
[Logs e diagnóstico](#logs-e-diagnóstico).

> Rode como **seu usuário**, dentro da sessão GNOME. O `sudo` é pedido só quando necessário.

**Reverter tudo:**

```bash
./scripts/uninstall.sh
```

---

## Estilo Omarchy (GNOME e Cinnamon)

O visual do [Omarchy](https://omarchy.org) num GNOME ou Cinnamon comum, **sem tiling**: as janelas
continuam livres, com — □ × e **minimizar para a dock**.

- **Cores Europa** (do tema Europa do Omarchy): fundo quase preto `#1c1c1e`, texto `#e1ebf7`, bordas e
  seleção em cinza, destaque claro.
- **As fontes do Omarchy**, conferidas num Omarchy instalado: **JetBrainsMono Nerd Font** na barra,
  menus, calendário, títulos e terminal (9 pt, o tamanho do terminal do Omarchy); **Adwaita Sans 11**
  dentro dos apps; **Liberation Sans/Serif** para o que pede sans-serif e serif (sites, documentos).
  Para a mono também nos apps: `--ui-font mono`.
- **Barra reta colada no topo, como a Waybar** (26 px, sem sombra, só a linha de 1 px embaixo): áreas de
  trabalho numeradas à esquerda (a atual clara e sublinhada, as vazias apagadas), dia e hora no centro,
  bandeja e sistema à direita.
- **Dock embaixo como a do Omarchy**: reta, colada na borda, no mesmo cinza da barra, contorno de 1 px, sem
  sombra, ícones de 36 px e um traço embaixo de cada janela aberta. Mostra os apps fixados e as janelas
  abertas e minimizadas; some quando uma janela encosta nela. Clicar no ícone de um app aberto minimiza
  ou traz de volta. (A dock no estilo do Mac fica para o estilo b1n.)
- `Super+1…5` troca de área de trabalho, `Super+Shift+1…5` leva a janela; moldura reta de 1 px.

![GNOME no estilo Omarchy](docs/img/preview-gnome-omarchy.png)

| Data e hora: notificações + calendário | Aplicativos |
|---|---|
| ![Calendário no estilo Omarchy](docs/img/preview-gnome-omarchy-calendario.png) | ![Aplicativos no estilo Omarchy](docs/img/preview-gnome-omarchy-apps.png) |

No **Linux Mint** ele já é o padrão. No Debian 13 com GNOME (ou Cinnamon), instalação completa:

```bash
./b1n-dark-installer --full --estilo omarchy
```

Só o tema, num sistema já instalado:

```bash
./scripts/install.sh --estilo omarchy
```

A escolha fica guardada: as próximas execuções mantêm o estilo. Para voltar ao b1n (Equilux, Iosevka,
barra suspensa): `./scripts/install.sh --estilo b1n`. Cada parte ainda pode ser trocada sozinha com
`--cores`, `--mono`, `--ui-font` e `--layout`.

---

## Zorin OS 18 (Core ou Pro)

O mesmo visual do GNOME funciona no **Zorin OS 18** (testado para o 18.2, baseado no Ubuntu 24.04 com
GNOME 46). Os comandos são os mesmos da [instalação rápida](#instalação-rápida):

```bash
git clone https://github.com/brenowiler/cinnamon-b1n-dark.git
```

```bash
cd cinnamon-b1n-dark && ./b1n-dark-installer --full
```

O que muda no Zorin:

- **Barra e dock do b1n no lugar do painel do Zorin:** o Zorin Taskbar, o Zorin Menu e os ícones da
  área de trabalho são desligados; entram a barra superior suspensa, as áreas de trabalho numeradas
  (`Super+1…5`) e a dock embaixo (Dash to Dock, do repositório do Ubuntu). Continuam ligados a bandeja
  do Zorin (AppIndicator) e o Tiling Shell.
- **Fontes do próprio Zorin** (`--fontes sistema`, padrão no Zorin): a fonte da interface do Zorin
  (Inter) vale nos apps, na barra, nos menus e nos títulos das janelas; a monoespaçada do Zorin vale no
  terminal e no código. Nada de Iosevka nem Nerd Fonts. Para usar as do b1n mesmo assim:
  `./scripts/install.sh --ui-font aile --mono iosevka`.
- Cores, cantos retos, botões — □ ×, ícones Papirus cinza, ritmo de espaçamento compacto, energia,
  terminal e Monitor SEFAZ são os mesmos do Debian.

Para voltar ao layout do Zorin: `./scripts/apply-gnome.sh --restore` (ou escolha um layout no
**Zorin Appearance**). Trocar o tema do Shell pelo Zorin Appearance também desfaz a barra do b1n; rode
`./scripts/install.sh` de novo para reaplicar.

## Cinnamon (Debian 13)

![Cinnamon com o b1n dark nas cores do Equilux](docs/img/preview-cinnamon-equilux.png)

O mesmo projeto serve ao **Debian 13 com Cinnamon** (`task-cinnamon-desktop`, a opção "Cinnamon" do
instalador do Debian). O instalador vê a sessão em que está rodando e aplica a parte certa. A
pós-instalação completa é o mesmo comando, **rodado dentro da sessão Cinnamon**:

```bash
git clone https://github.com/brenowiler/cinnamon-b1n-dark.git
```

```bash
cd cinnamon-b1n-dark && ./b1n-dark-installer --full
```

São as mesmas fases do GNOME (sistema e aplicativos, apps web, tema, perfis dos apps e conferência),
com as [versões nativas](#versões-nativas-todas-as-janelas-com-a-mesma-moldura) dos apps por padrão. A tela de
login (LightDM: o `slick-greeter`, padrão do Debian 13, ou o `lightdm-gtk-greeter`) fica escura, com o fundo Europa. Só o visual, sem os aplicativos:
`./b1n-dark-installer --theme`. Para forçar um desktop: `./scripts/install.sh --desktop cinnamon`.

![Janelas no Cinnamon](docs/img/preview-cinnamon-janelas.png)

**Janelas iguais em qualquer app.** No Cinnamon há dois tipos de moldura: a que o gerenciador de
janelas (Muffin) desenha, nos apps Qt, Electron, Nemo e xterm, e a que o próprio app desenha, nos
apps GTK 3/4 e libadwaita com barra de título integrada. O b1n deixa as duas iguais:

| | Muffin (Nemo, Qt, xterm, Chrome, Firefox) | Apps GTK 3/4 e libadwaita |
|---|---|---|
| Cantos | retos | retos, inclusive campos, botões e a barra de caminho |
| Contorno | 1 px `#3d3f43` com foco, `#2c2c30` sem foco | o mesmo |
| Barra de título | 28 px, linha de 1 px embaixo, título centralizado na fonte mono (Iosevka Nerd Font) Bold 10 | o mesmo |
| Botões | — □ × à direita, traço de 1 px, fechar em vermelho no hover | os mesmos desenhos |

- **Chrome e Firefox** passam a usar a barra do sistema: as molduras próprias deles têm cantos
  arredondados. O Muffin desenha a mesma moldura reta das outras janelas. Vale para perfis novos e
  para os existentes (com o navegador fechado).
- Apps GTK 3 com barra integrada e subtítulo (Discos, por exemplo) ficam um pouco mais altos, porque
  o GTK 3 reserva a linha do subtítulo. Contorno, cantos e botões são os mesmos.
- **Painel e menus** no tema b1n-dark, retos, com a fonte mono estreita (Iosevka Nerd Font). Menu à
  esquerda, apps no centro (como uma dock, com 1 px entre os botões), bandeja e relógio à direita, com
  os ícones da bandeja num tamanho só (`--layout keep` mantém a disposição do painel).

  ![Menu do Cinnamon](docs/img/preview-cinnamon-menu.png)

- **5 áreas de trabalho fixas** com `Super+1…5` (ir) e `Super+Shift+1…5` (levar a janela). A lista de
  janelas do painel usava `Super+número` para abrir apps; isso é desligado.
- **Print Screen** abre a seleção do Flameshot; `Shift+Print` captura a tela inteira e
  `Ctrl+Shift+Print` fica com a captura do próprio Cinnamon. O Flameshot abre junto com a sessão.
- GNOME Terminal com a paleta Europa, Nemo em lista compacta, na fonte mono da interface (extensão `nemo-python`, só dentro do Nemo) e sem a barra de menus (a tecla Alt mostra o menu), toque para clicar no touchpad, papel de
  parede Europa e energia sempre ligada (`--keep-power` mantém a sua).

### Linux Mint (edição Cinnamon)

O **Linux Mint 22 ou mais novo, edição Cinnamon** (e o LMDE, a versão do Mint sobre o Debian) recebe
o mesmo visual e os mesmos aplicativos que o Debian com Cinnamon: é o mesmo Cinnamon, o mesmo Nemo e
o mesmo `slick-greeter` na tela de login. Os comandos são os mesmos, rodados dentro da sessão Cinnamon:

```bash
git clone https://github.com/brenowiler/cinnamon-b1n-dark.git
```

```bash
cd cinnamon-b1n-dark && ./b1n-dark-installer --full
```

- Os pacotes vêm dos repositórios do Mint e do Ubuntu (Inter no lugar da Adwaita Sans, que o Ubuntu
  não empacota); Chrome, VS Code, DBeaver e Flathub funcionam igual.
- A configuração da tela de login do Mint é salva antes e volta com
  `sudo scripts/setup-apps.sh --remove login`.
- A troca automática de papéis de parede do Mint é desligada para o fundo Europa ficar.
- **Estilo Omarchy (padrão no Mint):** o visual do Omarchy no Cinnamon:
  - cores **Europa** (fundo #1c1c1e, texto #e1ebf7, seleção e bordas em cinza, destaque claro);
  - **JetBrainsMono Nerd Font em tudo** (apps, painel, títulos e terminal), como no Hyprland;
  - **barra fina no topo** igual à Waybar (26 px): menu e áreas de trabalho numeradas à esquerda,
    dia e hora no centro, bandeja e sistema à direita;
  - **dock embaixo** (40 px), só com os apps e as janelas (inclusive minimizadas), centralizada e
    escondida quando uma janela encosta nela;
  - Super+1…5 troca de área, Super+Shift+1…5 leva a janela, moldura reta de 1 px.

  ![Linux Mint no estilo Omarchy](docs/img/preview-mint-omarchy.png)

  Para o visual b1n clássico no Mint (cores Equilux, Iosevka, painel embaixo):
  `./scripts/install.sh --estilo b1n`. No Debian, o estilo Omarchy vem com
  `./scripts/install.sh --estilo omarchy`. Cada parte ainda pode ser trocada sozinha
  (`--cores`, `--mono`, `--ui-font`, `--layout`).
- Para manter as fontes do Mint: `./scripts/install.sh --fontes sistema`.
- As edições MATE e Xfce do Mint não são cobertas.

Só a parte do Cinnamon, ou desfazê-la (as árvores `/org/cinnamon/`, terminal e Nemo voltam do backup):

```bash
./scripts/apply-cinnamon.sh
```

```bash
./scripts/apply-cinnamon.sh --restore
```

> Testado num Cinnamon 6.0 real em Xvfb (capturas acima; o fundo cinza é do teste). O Debian 13 traz
> o Cinnamon 6.4, da mesma geração: a moldura continua vindo do CSS do tema GTK.

## Temas do terminal

O GNOME Terminal abre com o perfil **b1n dark** (paleta Europa). A instalação cria também cinco perfis
da mesma família (fundo quase preto, texto claro, cores suaves e a mesma fonte), para você
experimentar:

| Perfil | Como é |
|---|---|
| **b1n Grafite** | o Europa mais calmo: fundo grafite e cores menos saturadas |
| **b1n Gelo** | preto azulado e destaques frios, puxando para o azul e o ciano |
| **b1n Noite** | o Europa com mais contraste: fundo mais escuro e cores mais vivas |
| **b1n Areia** | preto quente e cores terrosas, mais confortável à noite |
| **b1n Mono** | quase monocromático: cinzas com só um toque de cor, no espírito do Omarchy |

![Temas do terminal](docs/img/preview-terminal-temas.png)

**Para experimentar:** clique com o botão direito dentro do terminal › **Perfis** e escolha um. Só
aquela aba muda. **Para deixar um como padrão:** menu ☰ › **Preferências** › clique no perfil › seta ao
lado do nome › **Definir como padrão**. As cores ficam em `configs/terminal-themes.json`; rodar a
instalação de novo atualiza os mesmos perfis, sem duplicar, e não troca o perfil padrão que você
escolheu.

## Versões nativas: todas as janelas com a mesma moldura

Apps Electron que desenham a própria barra de título (Discord, Spotify, ChatGPT, Claude) ficam com
cantos, botões e contorno próprios, e nenhum tema muda isso. Por isso a instalação padrão usa versões
que seguem o tema e a moldura do sistema:

| Em vez de (Electron) | Padrão | Como fica |
|---|---|---|
| Discord | **app web Discord** | janela própria no Chrome, com a moldura do sistema; voz, vídeo e tela funcionam |
| ChatGPT e Claude (`.deb`) | **apps web** ChatGPT e Claude | janela própria no Chrome, com a moldura do sistema; o conteúdo é o site |
| Teams for Linux | **apps web Outlook e Teams de cada empresa** (Teknisa e Sodexo) | idem, cada empresa com a inicial no ícone |
| WhatsApp | **apps web WhatsApp Pessoal e WhatsApp Teknisa** | idem, cada número com o próprio login e a inicial no ícone |

O Telegram (Qt) já não é Electron e fica. O Telegram só precisa de um clique, que não
dá para automatizar (a opção fica num arquivo binário dele): **Configurações › Avançado › Usar moldura
de janela do sistema**.

**Apps web** (`scripts/webapps.sh`, fase 2 da instalação completa): cada um abre no Chrome em janela
sem abas, com a barra do sistema, e tem a própria pasta de dados em `~/.local/share/b1n-dark/webapps/`.
As contas nunca se misturam (nem com o seu Chrome pessoal) e cada janela tem uma classe própria, então
o painel e a dock mostram o ícone certo: o Chrome sozinho daria a mesma identificação ao "Teams" das
duas empresas. Na primeira vez, entre com a conta de cada app (o Outlook e o Teams da mesma empresa
pedem login cada um).

Ícones: Discord, WhatsApp, Outlook e Teams vêm do tema de ícones (WhatsApp, Outlook e Teams com a inicial do nome no canto). ChatGPT e Claude, que
os temas não desenham, usam os logotipos do [MoreWaita](https://github.com/somepaulo/MoreWaita)
(GPL-3.0), baixados de uma versão fixa e conferidos pelo SHA-256, sem o quadro de fundo: só o
logotipo, em formato livre como os outros (o nó do ChatGPT em branco-gelo, a estrela do Claude no
laranja da marca). Sem internet, ficam com um monograma até a próxima execução.

```bash
./scripts/webapps.sh --contas "Teknisa,Sodexo,Outra"
```

O WhatsApp sai em dois, **WhatsApp Pessoal** e **WhatsApp Teknisa**, cada um com o próprio login (QR
code) e a inicial no ícone. Outros números:

```bash
./scripts/webapps.sh --whatsapp "Pessoal,Teknisa,Sodexo"
```

```bash
./scripts/webapps.sh --remove
```

`--remove` tira atalhos e ícones e mantém os logins; `--purge` apaga também as pastas de dados.

### Comportamento dos apps web

Cada app web abre por um lançador próprio (`scripts/lib/webapp_launcher.py`), que conversa com o Chrome
daquele app por um canal privado (`--remote-debugging-pipe`, sem porta de rede):

- **links para fora do site** (um anexo do SharePoint no Outlook, um link no Discord) abrem no seu
  **navegador padrão**, já logado, e não numa janela solta do perfil do app. Janelas do próprio site
  e as de login (Microsoft, Google, Apple) continuam no app;
- **WhatsApp**: **todo** link que você abre nele vai para o navegador padrão, sem exceção;
- **Teams da mesma empresa**: um link do Teams (reunião, chat, canal) no e-mail do **Outlook Teknisa** abre
  no **Teams Teknisa**; no **Outlook Sodexo**, no **Teams Sodexo**. Assim a reunião já entra com a conta
  certa. Links protegidos do Outlook (`safelinks.protection.outlook.com`) são desembrulhados antes, então
  isso vale também para eles;
- **permissões liberadas**: notificações e área de transferência em todos; microfone e câmera também no
  WhatsApp, Discord, Teams, ChatGPT e Claude. O Chrome não pergunta na primeira vez;
- **não lidas na dock**: a contagem aparece num círculo vermelho em cima do ícone (GNOME), além da barra
  do topo;
- **português do Brasil**: corretor ortográfico pt-BR (o dicionário é baixado na primeira vez) e páginas
  pedidas em pt-BR.

**ChatGPT e Claude abrem sem o lançador.** Com o canal ligado, o Chrome se declara automatizado
(`navigator.webdriver`), e o Cloudflare desses sites trava na tela "Confirme que é humano", que não sai.
Por isso eles abrem o Chrome direto. As permissões (notificações, microfone, câmera e área de
transferência) ficam gravadas no perfil de cada um, e os links para fora abrem numa janela do Chrome
do próprio app.

### Em segundo plano na barra (GNOME)

Depois que você abre o **Discord**, um **WhatsApp** ou um **Outlook**, ele fica rodando como app de
bandeja (nada abre sozinho ao ligar o computador):

![Apps web em segundo plano na barra](docs/img/preview-gnome-segundo-plano.png)

- enquanto o app está aberto ele tem um ícone na barra do topo, com a **contagem de não lidas** ao
  lado quando o site informa (WhatsApp e Discord), e as notificações chegam mesmo com a janela escondida;
- **clique** mostra o app, e outro clique o esconde de novo;
- **fechar a janela** (no × ou com Ctrl+W) não encerra o app: ele volta a abrir escondido em
  alguns segundos;
- o **botão direito** no ícone abre um menu com **Encerrar**, que fecha o app de verdade e tira o
  ícone da barra.

A escolha fica em `~/.config/b1n-dark/segundo-plano`, com um app por linha (aceita `*`), e vale a
partir da próxima vez que você entrar na sessão. Para trocar a lista pelo script:

```bash
./scripts/webapps.sh --segundo-plano "discord,whatsapp-*,outlook-teknisa"
```

```bash
./scripts/webapps.sh --sem-segundo-plano
```

Isso faz parte da extensão b1n dark do GNOME, então não vale no Cinnamon.

As versões Electron continuam disponíveis, só não entram sozinhas: na Central (marcadas como
opcionais) ou na linha de comando:

```bash
./b1n-dark-installer --full --with discord,spotify
```

```bash
sudo ./scripts/setup-apps.sh --only claude,chatgpt --no-upgrade
```

## Instalação completa em fases

`./b1n-dark-installer --full` (o mesmo que `scripts/full-install.sh`):

| Fase | O que faz | Se falhar |
|---|---|---|
| 0 · Pré-verificação | Debian 13, sessão GNOME rodando (dconf respondendo), `python3`, Dash to Dock, espaço em disco, acesso a deb.debian.org e ao Flathub, `sudo` (pede a senha aqui, uma vez) | **para antes de mudar qualquer coisa** e diz o que resolver |
| 1 · Sistema e aplicativos | conserta instalações interrompidas do dpkg, `apt update` + `full-upgrade`, pacotes base, fontes e extensões do GNOME, Flatpak + Flathub, aplicativos, políticas dos navegadores, tela de login (GDM) | cada etapa é isolada: a que falha para no primeiro erro (o comando e a linha vão para o log) e as outras continuam |
| 2 · Apps web | ChatGPT, Claude e Outlook/Teams de cada empresa no Chrome, com a moldura do sistema ([detalhes](#versões-nativas-todas-as-janelas-com-a-mesma-moldura)) | sem Chrome, a fase avisa e o resto segue |
| 3 · Tema | GTK, fontes, ícones, Qt, Flatpak e o GNOME ou o Cinnamon (tema, dock ou painel, terminal, fundo, energia, toque) | um erro no GNOME não impede o resto |
| 4 · Perfis dos apps | Firefox, Chrome, VS Code, Flameshot, Wireshark, DBeaver | apps não instalados são pulados |
| 5 · Conferência | `verify.sh`: cada item com OK / AVISO / FALHA e o comando para corrigir | — |

No fim aparece o resumo por fase, com o tempo de cada uma e o caminho do log. Rodar de novo é seguro:
o instalador refaz só o que falta.

| Opção | Efeito |
|---|---|
| `--skip-apps` | pula a fase 1 (só tema e perfis) |
| `--skip LISTA` | pula etapas da fase 1, ex.: `--skip hoptodesk,obs` |
| `--with LISTA` | inclui versões Electron: `discord`, `teams`, `spotify`, `chatgpt`, `claude` |
| `--contas LISTA` | empresas do Microsoft 365 dos apps web (padrão: `Teknisa,Sodexo`) |
| `--sem-webapps` | pula a fase 2 |
| `--no-upgrade` | não roda o `apt full-upgrade` |
| `--layout mac\|omarchy\|keep` · `--icons TEMA` | repassadas ao tema |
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
| `./b1n-dark-installer --check` | confere a instalação item por item (GNOME Shell, extensões, GTK, Qt, fontes, Flatpak, navegadores, apps), sem alterar nada |
| `./b1n-dark-installer --report` | gera `~/b1n-dark-relatorio-AAAAMMDD-HHMMSS.txt` com o sistema, a conferência, os últimos logs, o log da Central, a configuração do GNOME (dconf, extensões) e os erros do Shell no journal. Não envia nada: confira e mande o arquivo |
| `./b1n-dark-installer --logs` | mostra onde ficam os logs |

- Cada execução de `full-install`, `install`, `setup-apps`, `apply-gnome`, `apply-app-profiles` e
  `uninstall` grava **toda a saída** (inclusive apt, flatpak e curl) em
  `~/.local/state/b1n-dark/logs/AAAAMMDD-HHMMSS-NOME.log`. O link `ultimo.log` aponta para o mais
  recente, e os 40 mais recentes são mantidos.
- O cabeçalho de cada log traz a versão do b1n, o Debian, a versão do GNOME Shell e do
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
| `b1n-dark-installer_VERSÃO_all.deb` | `sudo apt install ./b1n-dark-installer_*_all.deb`. Instala em `/opt/b1n-dark`, cria o comando `b1n-dark-installer` e o atalho **Central b1n** na grade de apps |
| `b1n-dark-installer-VERSÃO.run` | `chmod +x` e dois cliques (ou `./b1n-dark-installer-*.run`). Não instala nada: extrai em um diretório temporário e abre a Central |

```bash
./scripts/build-dist.sh
```

## Opções

### `scripts/install.sh`

| Flag | Efeito |
|---|---|
| `--with-apps` | executa `scripts/setup-apps.sh` antes de instalar o tema |
| `--estilo ESTILO` | `b1n` *(padrão, exceto no Mint)* ou `omarchy` *(padrão no Linux Mint)*: cores Europa, JetBrainsMono Nerd Font em tudo e, no Cinnamon, barra fina no topo + dock embaixo. Trocar o estilo zera as escolhas guardadas de cores e fontes |
| `--layout MODO` | `mac` *(padrão: no GNOME, barra suspensa no topo + dock embaixo; no Cinnamon, painel embaixo com os apps no centro)*, `omarchy` (Cinnamon: barra fina no topo como a Waybar + dock embaixo; no GNOME vale como `mac`) ou `keep` (mantém o painel/dock atuais) |
| `--no-layout` | o mesmo que `--layout keep` |
| `--cores PALETA` | `equilux` *(padrão: cinza neutro do Equilux, contraste baixo, seleção em cinza)*, `azul` (grafite médio com destaque azul) ou `europa` (as cores do Omarchy Europa: fundo quase preto, texto azulado claro; padrão no estilo Omarchy). Cantos retos e botões — □ × em todas; a escolha fica guardada |
| `--ui-font MODO` | fonte dos apps: `aile` *(padrão: Iosevka Aile)*, `plex` (IBM Plex Sans), `mono` (a mesma do terminal), `sans` (Adwaita Sans 11) ou `sistema` (a da distribuição; padrão no Zorin). Fica guardada |
| `--mono FONTE` | fonte monoespaçada do painel, menus, títulos, terminal e código: `iosevka` *(padrão: Iosevka Nerd Font, estreita)*, `jetbrains` (JetBrainsMono Nerd Font, a do Omarchy) ou `sistema` (a da distribuição; painel, menus e títulos passam para a fonte da interface; padrão no Zorin). A escolha fica guardada para as próximas execuções |
| `--fontes sistema` | atalho para `--ui-font sistema --mono sistema`: mantém as fontes da distribuição (padrão no Zorin OS) |
| `--icons TEMA` | `papirus-grey` *(padrão: Papirus com pastas cinza)*, `elementary-grey` (elementary com pastas cinza), `colloid-grey` (Colloid escuro, pastas cinza), `papirus` (pastas petróleo), `kora` (pastas azuis), `kora-grey`, `nordzy-teal` ou `nordzy` |
| `--no-gnome` | não mexe no GNOME (Shell, dock, terminal, fundo); instala só GTK, Qt, fontes e ícones |
| `--no-wallpaper` | mantém o papel de parede atual |
| `--keep-power` | não mexe na energia (suspensão, tela) |
| `--no-sefaz` | GNOME: não instala o [Monitor SEFAZ](#monitor-sefaz) |
| `--no-flatpak` | não aplica overrides do Flatpak |
| `--no-gtk-env` | não define `GTK_THEME=b1n-dark` nos apps Flatpak |
| `--no-profiles` | não aplica os perfis visuais dos apps |
| `--no-root` | nunca pede privilégios (a Central faz a parte de sistema via `pkexec`) |

### `scripts/apply-gnome.sh` (tema do GNOME, barra e dock)

```bash
./scripts/apply-gnome.sh
```

```bash
./scripts/apply-gnome.sh --layout keep
```

```bash
./scripts/apply-gnome.sh --restore
```

Aplica só a parte do GNOME, toda pelo `dconf` (o mesmo caminho das Configurações): tema GTK, modo
escuro, destaque branco-gelo (acento *slate* do GNOME), ícones e fontes, botões — □ × nas janelas, janelas novas no centro, GNOME
Terminal com a paleta Europa, Arquivos em lista, papel de parede (fundo e tela de bloqueio), energia,
toque e o layout. Na energia, o notebook nunca suspende por inatividade e a tela não apaga nem bloqueia
sozinha (a tampa é do logind, etapa `power`); `--keep-power` deixa a energia como está. O touchpad
passa a **clicar com um toque** (tap-to-click, arrastar com toque duplo, palma ignorada ao digitar);
telas sensíveis ao toque funcionam nativamente no GNOME. O `install.sh` já o chama.

- **Barra superior suspensa** (tema do Shell `~/.themes/b1n-dark/gnome-shell`, carregado pela extensão
  *User Themes*): 28 px, solta 4 px do topo e das laterais, vidro discreto (pouco fundo, contorno de luz fino e sombra suave) e cantos
  retos, na disposição do [Flat Remix GNOME](https://github.com/daniruiz/flat-remix-gnome): áreas de
  trabalho numeradas à esquerda, data e hora no centro (abre notificações à esquerda e calendário à direita, com
  o dia de hoje em branco-gelo) e ícones de sistema à direita. Janelas maximizadas ficam abaixo dela.
  Menus, calendário, menu do sistema, notificações, visão geral e diálogos seguem a paleta b1n, todos
  retos.
- **Teclado em português do Brasil (ABNT2)**, na sessão e na tela de login, mesmo que o instalador do
  Debian tenha deixado outro (como o japonês). Para o americano internacional, use
  `B1N_TECLADO=us+intl`; para não mexer, `B1N_TECLADO=manter`.
- **Ritmo único de espaçamento** em todo o sistema: 2 px dentro de um grupo, 4–6 px entre itens e 8–12 px
  nas bordas e entre seções. Vale para a barra, os menus, o calendário, as notificações e as configurações
  rápidas do Shell, para os apps GTK 4/libadwaita (linhas de 40 px em vez de 50, barra lateral, menus,
  páginas de preferências), para a lista do Arquivos (linhas de 40 px em vez de 52) e para o painel do
  Monitor SEFAZ. Controles, ícones e texto mantêm o tamanho; só a folga entre eles diminui.
- **Dock no estilo do Mac** (Dash to Dock; no estilo Omarchy ela fica reta, veja acima) embaixo, centralizada e flutuando um pouco acima da borda:
  vidro fosco com cantos arredondados, contorno de luz fino, sombra larga, ícones de 44 px e um ponto
  embaixo de cada app aberto. Ela se esconde quando uma janela encosta.

  ![Dock no estilo do Mac](docs/img/preview-gnome-dock-mac.png)
 O estilo vem da extensão própria `b1n-dark@b1n-dark`, porque o GNOME dá prioridade
  ao CSS das extensões sobre o tema do Shell. Recebe os apps instalados que existirem: Arquivos,
  Chrome, Firefox, terminal, VS Code, Telegram, Discord, Teams e Outlook de cada empresa, WhatsApp,
  ChatGPT, Claude, OBS, DBeaver e Configurações (ou as versões Electron, se instaladas).
- **Áreas de trabalho no jeito do Omarchy**: 5 áreas fixas, com os números **1 2 3 4 5** no canto
  esquerdo da barra (no lugar do botão Atividades). A área atual fica destacada em branco-gelo, as que
  têm janelas ficam acesas e as vazias, apagadas. Clique num número para ir até a área; a rodinha do
  mouse sobre os números passa para a próxima ou a anterior. A visão geral continua na tecla **Super**.

  ![Áreas de trabalho na barra](docs/img/preview-gnome-areas.png)

  | Atalho | Ação |
  |---|---|
  | `Super+1` … `Super+5` | vai para a área 1 … 5 |
  | `Super+Shift+1` … `Super+Shift+5` | leva a janela atual para a área 1 … 5 |
  | `Super+Ctrl+←/→` ou `Ctrl+Alt+←/→` | área anterior / próxima |

  No GNOME, `Super+1…9` abria os apps da dock; esses atalhos são desligados para dar lugar às áreas.
  Para outra quantidade (1 a 9): `B1N_WORKSPACES=7 ./scripts/apply-gnome.sh`. O indicador mora na
  extensão `b1n-dark@b1n-dark`; desligá-la devolve o botão Atividades.
- **Bandeja** (AppIndicator) na barra, para Telegram e afins.
- <a id="monitor-sefaz"></a>**Monitor SEFAZ** no lado direito da barra: a bandeira do estado principal,
  com alerta amarelo ou vermelho quando a NF-e, NFC-e, CT-e, MDF-e, NFS-e ou outro documento fiscal tem
  problema nesse estado. O clique abre um painel com abas por documento, os serviços do autorizador, os
  estados acompanhados, a grade com os 27 estados e as contingências; o clique do meio atualiza e o
  direito abre o painel oficial. Avisa por notificação quando a situação muda. É a extensão
  [omarchy-monitor-sefaz](https://github.com/brenowiler/omarchy-monitor-sefaz), baixada (ou atualizada)
  a cada execução. Opções no app **Extensões** ou em `gnome-extensions prefs monitor-sefaz@b1n`;
  `--no-sefaz` não instala, e o `--restore` remove.
- As árvores do dconf tocadas (`/org/gnome/desktop/`, `shell`, `mutter`, energia, terminal, Nautilus)
  ficam no backup e voltam com `--restore` ou `uninstall.sh`.

> Extensões instaladas com a sessão aberta só carregam depois de **sair e entrar**: no Wayland o GNOME
> Shell não reinicia sozinho. O script avisa quando falta isso.

### `scripts/setup-apps.sh`

```bash
sudo ./scripts/setup-apps.sh --list
```

```bash
sudo ./scripts/setup-apps.sh --skip hoptodesk,obs
```

```bash
sudo ./scripts/setup-apps.sh --only system,base,flatpak --no-upgrade
```

```bash
sudo ./scripts/setup-apps.sh --remove telegram,obs
```

Etapas: `system base cli documentos flatpak qbittorrent wireshark flameshot chrome vscode dbeaver hoptodesk discord teams spotify telegram notas obs chatgpt claude obsoletos browsers login power`. A etapa `obsoletos` remove o Dissent, o Whatsie e o Spot, se uma versão anterior os instalou (o Discord e o WhatsApp agora são apps web). A etapa `documentos` instala as fontes que PDFs e arquivos do Office costumam usar (veja a tabela abaixo).
Uma etapa que falha não interrompe as demais, e um resumo é exibido no final. `--remove` desinstala
os apps indicados (os repositórios configurados são mantidos).

A etapa `browsers` grava as políticas dos navegadores (veja [Firefox e Chrome](#firefox-e-chrome-seguem-o-tema)).
`--remove browsers` devolve os arquivos originais.

Versões anteriores acrescentavam a seção **contrib** do Debian para a IBM Plex (cópia do original em
`*.b1n-orig`); `--remove contrib` desfaz. A tipografia atual não precisa dela.

A etapa `base` instala também as extensões do GNOME Shell (User Themes, Dash to Dock, AppIndicator), o
GNOME Terminal, o Ajustes e o `qt5ct`/`qt6ct`.

A etapa `login` ajusta a **tela de login** (GDM): modo escuro, destaque *slate*, Adwaita Sans, relógio de
24 h, toque para clicar no touchpad e sem suspensão por inatividade, por um arquivo próprio no banco de
dados `gdm` do dconf (`/etc/dconf/db/gdm.d/90-b1n-dark`). O fundo da tela de login faz parte do tema do
Shell do GDM e continua o padrão. `--remove login` desfaz.

A etapa `power` é para notebook:

- **alto desempenho**: o perfil `performance` do power-profiles-daemon, que fica guardado entre
  reinícios (dá para trocar no menu do canto superior direito). Notebooks sem esse perfil ficam no
  equilibrado, com um aviso;
- **fechar a tampa bloqueia a tela**, sem suspender, sem hibernar e sem desligar, na tomada e na
  bateria: ao abrir, pede a senha e tudo continua rodando. Com monitor externo ligado, fechar a tampa
  não faz nada, para você trabalhar só no monitor;
- o sistema não suspende por inatividade.

A tampa fica em `/etc/systemd/logind.conf.d/90-b1n-lid.conf`, que vale também na tela de login.
Suspender pelo menu de sair continua funcionando. `--remove power` desfaz (tampa padrão e perfil
equilibrado).

### `scripts/apply-app-profiles.sh`

```bash
./scripts/apply-app-profiles.sh --only vscode,flameshot
```

```bash
./scripts/apply-app-profiles.sh --restore
```

Mescla os ajustes b1n nas configurações de Firefox, Chrome, VS Code, Flameshot, Wireshark e DBeaver sem
apagar as suas. O perfil do Flameshot põe o **Print Screen** nele (atalhos personalizados do GNOME; Shift+Print tira a tela inteira e Ctrl+Shift+Print abre a captura do próprio GNOME), faz o Flameshot abrir junto com a sessão e, no GNOME com Wayland, grava a licença de captura para ele não pedir permissão a cada Print. O original de cada arquivo é salvo uma vez e restaurado com `--restore`.

### Firefox e Chrome seguem o tema

Os navegadores pegam o tema sozinhos, em duas camadas:

| | Sistema (etapa `browsers`, vale para perfis novos) | Seus perfis (perfil `firefox` / `chrome`) |
|---|---|---|
| **Firefox** | políticas em `/etc/firefox-esr/policies/` e `/etc/firefox/policies/`: tema do sistema, abas na barra de título (como os apps do GNOME), userChrome liberado. São valores **padrão**: você ainda pode mudar no Firefox | `user.js` com as mesmas opções e as fontes Adwaita Sans / Iosevka Nerd Font (ou a mono escolhida), mais um `userChrome.css` com cantos retos, o marcador branco-gelo na aba atual, barra de abas compacta (28 px, a altura das barras GTK) e os botões — □ × finos de 1px iguais aos das outras janelas (× vermelho no hover). Em todos os perfis; se o Firefox nunca foi aberto, o perfil padrão é criado |
| **Chrome** | `/opt/google/chrome/initial_preferences`: tema **GTK**, que usa as cores do tema b1n-dark, e abas na barra de título | os mesmos ajustes nas `Preferences` de cada perfil (Chrome e Chromium), com o navegador fechado |

- **Cores:** o Firefox, no tema "Sistema", e o Chrome, no tema GTK, desenham com as cores do GTK
  b1n-dark (grafite, acento branco-gelo, modo escuro).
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
./scripts/uninstall.sh --keep-gnome
```

Devolve ao estado anterior:

- o GNOME: as árvores do dconf (aparência, Shell e extensões, dock, janelas, fundo, energia, terminal,
  Arquivos) e a extensão `b1n-dark@b1n-dark`;
- o GTK: `settings.ini`, `gtk.css` e GSettings; o Qt: `qt5ct`/`qt6ct` e `~/.config/environment.d/90-b1n-dark.conf`;
- os perfis dos apps e os overrides do Flatpak.

Também remove o tema, os ícones b1n e o fontconfig. Os logs continuam em
`~/.local/state/b1n-dark/logs/`, para diagnóstico; apague a pasta se não quiser mantê-los. Em teste num GNOME Shell, o dconf voltou exatamente ao
estado anterior. `--keep-gnome` mantém o visual do GNOME e reverte o resto. **Os aplicativos instalados não são removidos.**

## O que é instalado

```
b1n-dark-installer                   lançador (Central, --full, --theme, --uninstall)
installer/                           Central b1n (Python + GTK 3), catálogo e estilo
themes/b1n-dark/                     tema GTK 3/4 + GNOME Shell + Cinnamon
├── gtk-3.0/ · gtk-4.0/              apps GTK, Flatpak, libadwaita e a moldura do Muffin
├── gnome-shell/gnome-shell.css      barra suspensa, calendário, menu do sistema, visão geral
└── cinnamon/cinnamon.css            painel, menus e diálogos do Cinnamon
gnome/
├── extension/b1n-dark@b1n-dark/     extensão: áreas de trabalho, apps em segundo plano e dock no estilo do Mac
└── wallpaper/                       Europa (3840×2160 e 1920×1080)
configs/
├── fontconfig/99-b1n-typography.conf
├── gtk/                             cantos retos, variáveis libadwaita e botões de janela
├── qt/ · session/                   paleta e QSS do qt5ct/qt6ct, QT_QPA_PLATFORMTHEME no environment.d
├── gtksourceview/b1n-dark.xml       esquema de cores dos editores GtkSourceView
├── wallpaper/b1n-dark-map.svg       papel de parede vetorial (origem)
└── apps/                            perfis: VS Code, Flameshot, Firefox (políticas, user.js,
                                     userChrome.css) e Chrome (initial_preferences)
scripts/
├── full-install.sh                  instalação completa em fases (--full)
├── install.sh · uninstall.sh · apply-gnome.sh · apply-cinnamon.sh · setup-apps.sh · apply-app-profiles.sh
├── webapps.sh                       apps web (ChatGPT, Claude, Discord, WhatsApp, Outlook e Teams)
├── verify.sh · report.sh            conferência (--check) e relatório de diagnóstico (--report)
├── build-dist.sh                    gera o .deb e o .run em dist/
└── lib/common.sh · lib/profile_tools.py · lib/webapp_icon.py
tools/                               geradores (botões GTK, papel de parede)
docs/app-overrides.md                Chrome, VS Code, Discord, Spotify, DBeaver…
```

### Idempotência e reversão

- Cada arquivo de configuração tocado é salvo **uma única vez** em `~/.local/state/b1n-dark/backup/`
  (ou marcado como ausente) e restaurado pelo `uninstall.sh`.
- Arquivos do usuário (`gtk.css`) recebem **blocos delimitados** (`>>> b1n-dark >>>` …
  `<<< b1n-dark <<<`). Reinstalar substitui o bloco, e o resto é preservado.
- Rodar o instalador de novo sempre converge para o mesmo estado.

## Direção visual

Paleta padrão **equilux** (só os valores de cor vêm do [Equilux](https://github.com/ddnexus/equilux-theme);
o CSS é o do b1n, com cantos retos):

| Papel | Cor | Uso |
|---|---|---|
| janela | `#323232` | fundo das janelas e barra lateral |
| barras | `#2d2d2d` | barra de título, ferramentas, painel, dicas |
| conteúdo | `#3c3c3c` | listas, campos, abas (um tom mais claro, como no Equilux) |
| botões | `#373737` / `#414141` | normal / hover |
| bordas | `#424242` / `#4e4e4e` | divisórias / contorno de controles e janelas |
| texto | `#bebebe` / `#969696` | principal / secundário (contraste baixo) |
| **destaque** | `#626262` | seleção, foco, marcadas, chaves (cinza, sem cor) |
| estados | `#d36d6d` · `#92dd92` · `#c7c77b` · `#b6b6ff` | erro/fechar · ok · aviso · link |

Paleta **azul** (`--cores azul`), a base dos arquivos do repositório:

| Papel | Cor | Uso |
|---|---|---|
| `bg0` | `#2a2a2d` | fundo das janelas e barra lateral (grafite médio) |
| `bg1` | `#313134` | barra de título, barra de ferramentas e painel (um bloco só) |
| `view` | `#242427` | listas, campos de texto, abas e terminal (um tom mais escuro) |
| `bg2` / `bg3` | `#38383c` / `#3f3f43` | botões, hover, pressionado |
| `border` | `#3b3b3f` / `#4b4b50` | divisórias de 1px / contorno de controles |
| `fg` / `fg-dim` | `#e1ebf7` / `#9ba7b5` | texto principal (branco-azulado) / secundário |
| **azul** | `#4a8eff` | destaque: seleção, foco, caixas marcadas, chaves, progresso (texto branco por cima) |
| **vermelho** | `#fa6d80` | bloqueio, alerta, fechar |
| **verde** | `#cef058` | ok, online, sucesso |
| **amarelo** | `#ffd330` | aviso, sem resultado |

Os estados da paleta azul vêm do tema [Europa](https://github.com/donnes/omarchy-europa-theme) (MIT), incluindo as
cores do terminal (azul `#93b6f2`, ciano `#8fd8d2`, magenta `#cba6f7`).

- **Geometria:** cantos retos em janelas, painéis, popups, menus, dicas e no GTK (`border-radius: 0`).
  Painéis e menus têm uma única borda de 1px.
- **Seleção:** faixa azul cheia com texto branco em texto e listas Qt/GTK; botões alternados e ações
  sugeridas em azul; chaves com trilho azul e cursor claro, deslizadores com cursor claro quadrado.
  Nos menus, grafite com marcador azul à esquerda; na barra, traço azul embaixo do item aberto.
- **Referência Sierra, sem o jeito de Mac:** do Sierra vêm só os tons (cinza médio, conteúdo mais escuro,
  barra de título unida à de ferramentas) e o azul. Nada de cantos arredondados nem semáforo: os
  cantos seguem retos, o contorno de 1 px continua e os botões de janela seguem — □ × em traço fino.
  Implementação própria (o Sierra é GPL-3; nenhum CSS dele foi copiado).
- **Janelas:** barras de título do tema GTK b1n-dark com botões — □ × de traço fino à direita; o fechar
  fica vermelho no hover.
- **Tipografia:** a família Iosevka em toda a interface. Proporcional nos apps, que cansa menos para ler;
  monoespaçada no painel, nos títulos e no terminal.

  | Onde | Fonte |
  |---|---|
  | Painel/barra, menus, calendário e notificações (Cinnamon / GNOME Shell) | **Iosevka Nerd Font** 10 |
  | Títulos das janelas | **Iosevka Nerd Font** Bold 10 |
  | Apps GTK, libadwaita e Qt (menus, botões, listas, diálogos), Arquivos e Nemo | **Iosevka Aile** 10 |
  | Terminal, editores e código (`monospace`) | **Iosevka Nerd Font** 10 |
  | Páginas da web e documentos (`sans-serif`) | **Adwaita Sans** |

  A fonte dos apps é uma opção (`./b1n-dark-installer --theme --ui-font ...`), guardada para as próximas vezes:

  | `--ui-font` | Fonte dos apps |
  |---|---|
  | `aile` *(padrão)* | **Iosevka Aile** 10: a versão proporcional da Iosevka (baixada da release oficial, SHA-256 conferido) |
  | `plex` | **IBM Plex Sans** 10 (pacote `fonts-ibm-plex`) |
  | `mono` | a mesma monoespaçada do terminal, em tudo |
  | `sans` | **Adwaita Sans** 11, a padrão do GNOME |

  ![Nemo com cada opção de --ui-font](docs/img/fontes-apps-comparativo.png)

  A tela de login segue na Adwaita Sans.

  A [Iosevka](https://github.com/be5invis/Iosevka) (licença OFL) tem letras mais estreitas e juntas que a
  JetBrains Mono: cabe mais texto no painel, nos menus e no terminal. Para voltar à fonte do Omarchy:
  `./b1n-dark-installer --theme --mono jetbrains` (e `--mono iosevka` para trocar de novo).

  ![Menu do Cinnamon: JetBrains Mono à esquerda, Iosevka à direita](docs/img/fonte-mono-antes-depois.png)

  O Debian não empacota as Nerd Fonts: o `install.sh` baixa a release oficial das
  [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) (licença OFL; a Iosevka são ~90 MB, uma vez só),
  confere o SHA-256 publicado na mesma release e instala só os pesos usados em
  `~/.local/share/fonts/IosevkaNerdFont` (ou `JetBrainsMonoNerdFont`) (vale também para os Flatpak). Sem
  internet, fica a JetBrains Mono comum até a próxima execução. Aplicadas no GNOME (dconf), no Shell, no
  qt5ct/qt6ct, no fontconfig, no Firefox, no VS Code, no Wireshark e no DBeaver. Algarismos tabulares e zero
  cortado via fontconfig. O `uninstall.sh` remove a fonte baixada.
- **Arquivos:** lista com pastas expansíveis; terminal com a fonte mono escolhida (Iosevka Nerd Font 10), fundo `#242427` e cursor branco-azulado.

### Ícones

**Papirus cinza** (`b1n-Papirus-Dark`, padrão): o visual mais neutro e corporativo. As pastas ficam
no mesmo cinza das janelas e a cor fica só nos arquivos (PDF vermelho, planilha verde, documento
azul), o que facilita reconhecer o tipo de arquivo de relance. Usa o Papirus-Dark do Debian (etapa
`base`, sem download) e só aponta as pastas e os ícones de usuário para a variante cinza, no seu
HOME. É o pacote mais completo: Chrome, Teams, VS Code, LibreOffice e os apps web têm ícone próprio.
Vale para GTK, Qt e Flatpak. O tema também traz os ícones `window-*-symbolic` no traço fino de 1px, para
o Firefox e os apps sem o CSS do b1n desenharem — □ × iguais aos das outras janelas.

**elementary cinza** (`--icons elementary-grey`): ícones de formato livre, sem o quadrado arredondado
de app de celular, e documentos com cara de Office (Word, Excel e PowerPoint com a letra do programa,
ZIP como caixa). Usa o pacote `elementary-xfce-icon-theme` do Debian (instalado na etapa `base`, ou pelo
próprio `install.sh` quando falta) e monta por cima, no seu HOME, o `b1n-elementary-Grey`: só as pastas,
convertidas para cinza por `tools/png-grey.py`, e os — □ × finos. Apps que o elementary não desenha
(Chrome, VS Code, Teams) usam o ícone do Papirus-Dark.

**[Colloid](https://github.com/vinceliuice/Colloid-icon-theme)** (`--icons colloid-grey`): versão escura
com pastas cinza. Os apps ficam em quadrados arredondados do mesmo tamanho, num visual mais polido,
perto do Windows 11. A versão é fixa (2026-08-10, GPL-3.0), baixada do GitHub (~40 MB) e montada no seu
HOME como `b1n-Colloid-Grey`, sem root e sem executar código baixado (se você já tem um clone em
`~/Colloid-icon-theme`, ele é usado). Apps que o Colloid não desenha usam o ícone do Papirus-Dark. Traz
os mesmos — □ × finos. Se o download falhar, o instalador usa o Papirus cinza.

**[Kora](https://github.com/bikass/kora)** (`--icons kora`): ícones de apps arredondados e
coloridos, com pastas azuis. A versão é fixa (v2.0.6, GPL-3.0), baixada do GitHub e montada no seu
HOME, sem root e sem executar código baixado (se você já tem um clone em `~/kora`, ele é usado). O
que o Kora não desenha vem do Papirus-Dark. Se o download falhar, o instalador cai no Papirus-Dark com
pastas petróleo.

```bash
./scripts/install.sh --icons papirus-grey    # Papirus, pastas cinza (padrão)
./scripts/install.sh --icons elementary-grey # elementary, pastas cinza
./scripts/install.sh --icons colloid-grey    # Colloid escuro, pastas cinza
./scripts/install.sh --icons kora            # Kora, pastas azuis
./scripts/install.sh --icons kora-grey       # Kora com pastas cinza
./scripts/install.sh --icons nordzy-teal     # Nordzy escuro, pastas petróleo
./scripts/install.sh --icons papirus         # Papirus com pastas petróleo
```

### Estados e papel de parede

![Estados](docs/img/preview-estados.png)

O papel de parede é o **Europa** do tema de mesmo nome (a lua gelada de Júpiter, MIT), em 4K e
1920×1080. Vale na área de trabalho e na tela de bloqueio. O mapa tático antigo continua no gerador
`tools/gen_wallpaper.py`.

![Papel de parede](docs/img/preview-wallpaper.jpg)

## Padronização entre toolkits e formatos

| Tipo de app | Como recebe o tema |
|---|---|
| Qt (`.deb`): qBittorrent, Wireshark, Flameshot | `qt5ct`/`qt6ct` com a paleta b1n (21 papéis), fontes b1n e QSS de cantos retos; `QT_QPA_PLATFORMTHEME=qt5ct` em `~/.config/environment.d` |
| GTK 3/4 (`.deb`) | tema `b1n-dark` pelo GSettings do GNOME, `settings.ini` + `gtk.css` |
| libadwaita | `~/.config/gtk-4.0/gtk.css` (cores nomeadas) e `color-scheme=prefer-dark` |
| Flatpak | `flatpak override --user` com acesso a `~/.themes`, ícones, `gtk-{3.0,4.0}` e fontconfig, mais `GTK_THEME=b1n-dark`. O Teams for Linux roda em X11 (XWayland) para o GNOME desenhar a moldura reta do b1n; Discord e Telegram desenham a própria barra arredondada mesmo em X11 (no Telegram, a opção "Usar moldura de janela do sistema" resolve), e o OBS fica em Wayland para não perder a captura de tela |
| Firefox | tema "Sistema" com as cores do GTK b1n-dark, abas na barra de título (no Cinnamon, barra do sistema), cantos retos ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Chrome / Chromium | tema GTK com as cores do b1n-dark e abas na barra de título (no Cinnamon, barra do sistema) ([detalhes](#firefox-e-chrome-seguem-o-tema)) |
| Apps web (ChatGPT, Claude, Outlook, Teams) | Chrome em janela própria com a barra do sistema e o tema GTK ([detalhes](#versões-nativas-todas-as-janelas-com-a-mesma-moldura)) |
| Electron (VS Code; opcionais: Discord, Teams, Spotify, ChatGPT, Claude) | barra de título do sistema quando o app a usa (o perfil do VS Code já ativa); ajustes em [`docs/app-overrides.md`](docs/app-overrides.md) |

> Apps Electron que desenham a própria barra de título (Discord, Spotify, ChatGPT, Claude) mantêm os
> botões deles: o sistema não consegue trocá-los. Por isso são opcionais e o padrão são as versões
> nativas ou web.

## Aplicativos e método de instalação

| App | Método | Por quê |
|---|---|---|
| qBittorrent | APT (Debian) | pacote oficial da distribuição, atualizado pelo `apt` |
| Wireshark | APT (Debian) | `dumpcap` com capabilities e usuário no grupo `wireshark` para capturar sem root |
| Flameshot | APT (Debian) | pacote oficial da distribuição. Capturas em `~/Imagens/Capturas`; o perfil põe o Print Screen no Flameshot |
| Google Chrome | `.deb` oficial do Google | o pacote registra o repositório do Google e passa a atualizar pelo `apt` |
| Visual Studio Code | repositório oficial Microsoft | `vscode.sources` + `/usr/share/keyrings/microsoft.gpg`, os mesmos caminhos da documentação da Microsoft |
| DBeaver CE | repositório oficial `dbeaver.io` | atualiza pelo `apt`. O JRE vem embutido no pacote |
| HopToDesk | `.deb` oficial, com fallback para o Flathub | o arquivo é validado com `dpkg-deb` antes da instalação; liga o **tema escuro** do próprio HopToDesk (veja abaixo) |
| Apps web: ChatGPT, Claude, Discord, WhatsApp Pessoal e Teknisa, Outlook e Teams de cada empresa | Chrome (`--app`), sem root (`scripts/webapps.sh`) | moldura do sistema, uma pasta de dados por app, ícone com a inicial da empresa |
| Discord *(opcional)* | Flathub (`com.discordapp.Discord`) | o `.deb` oficial não tem repositório e não se atualiza sozinho |
| [Teams for Linux](https://flathub.org/en/apps/com.github.IsmaelMartinez.teams_for_linux) *(opcional)* | Flathub | cliente não oficial do Microsoft Teams, de código aberto |
| Spotify *(opcional)* | Flathub (`com.spotify.Client`) | evita a rotação frequente da chave do repositório APT do Spotify |
| Telegram | Flathub (`org.telegram.desktop`) | atualiza sozinho |
| Sticky Notes (notas adesivas) | Flathub (`com.vixalien.sticky`, etapa `notas`) | feito para o GNOME (GTK4/libadwaita): notas coloridas em janelas pequenas, salvas sozinhas. **Super+N** cria uma nota nova (quantas quiser) e **Super+Shift+N** mostra todas |
| OBS Studio | Flathub (`com.obsproject.Studio`) | distribuição Linux oficial do projeto, com codecs e plugins incluídos |
| ChatGPT *(opcional)* | `.deb` oficial da OpenAI | registra o repositório da OpenAI e passa a atualizar pelo `apt`. amd64/arm64 |
| Claude *(opcional)* | repositório APT oficial da Anthropic | chave verificada pela impressão digital antes de ser gravada. amd64/arm64 |
| [OpenCode](https://github.com/anomalyco/opencode) | binário oficial da release do GitHub (etapa `opencode`) | agente de programação com IA no terminal (`opencode`). O download é conferido com o `SHA256SUMS` da mesma release antes de ir para `/usr/local/bin`; rodar a etapa de novo atualiza para a última versão. amd64 (com a build *baseline* em CPUs sem AVX2) e arm64 |
| OpenCode Desktop *(opcional)* | `.deb` oficial da mesma release (etapa `opencode-desktop`) | o OpenCode numa janela própria (motor Chromium, barra de título própria). SHA-256 conferido com o `SHA256SUMS`. amd64/arm64 |
| git, curl, wget, gh, whois | APT (etapa `cli`) | ferramentas de linha de comando |
| Fontes da Microsoft: Arial, Times New Roman, Courier New, Verdana, Georgia, Trebuchet MS, Comic Sans, Impact, Andale Mono | APT (`ttf-mscorefonts-installer`, etapa `documentos`) | no Debian liga a seção `contrib` e aceita a licença da Microsoft. O pacote baixa as fontes do SourceForge |
| Carlito, Caladea e Liberation | APT (etapa `documentos`) | métricas idênticas às da Calibri, Cambria, Arial, Times e Courier: o texto ocupa o mesmo espaço no PDF |
| Fontes do Google: Noto (com emoji), Roboto, Open Sans, Lato, Montserrat | APT (etapa `documentos`) | as mais comuns em PDFs gerados pela web e pelo Google Docs |

**HopToDesk e o tema:** a interface do HopToDesk é desenhada por ele mesmo (motor Sciter, com o estilo
embutido no programa), então não segue o tema GTK; a moldura da janela já é a do sistema. A etapa
`hoptodesk` liga o **tema escuro** dele (a opção *Tema escuro* das configurações, `allow-darktheme`) na
configuração do serviço e na sua, parando o serviço durante a troca. Para aplicar numa instalação que já
existe: `sudo ./scripts/setup-apps.sh --only hoptodesk` (feche o HopToDesk antes).

**OpenCode:** depois de instalado, rode `opencode` num terminal, dentro da pasta do projeto, e escolha o
provedor de IA com `/connect` (ou `opencode auth login`). Atualizar: `sudo ./scripts/setup-apps.sh --only opencode`.
Remover: `sudo ./scripts/setup-apps.sh --remove opencode` (as configurações ficam em `~/.config/opencode`).

**OpenCode Desktop:** `sudo ./scripts/setup-apps.sh --only opencode-desktop` instala (e, rodado de novo,
atualiza) a versão com janela; abra pelo menu de aplicativos (*OpenCode*). O pacote põe a janela em
`/usr/bin/opencode`, mas no terminal `opencode` continua sendo o agente de `/usr/local/bin`, que vem antes
no `PATH`. Remover: `sudo ./scripts/setup-apps.sh --remove opencode-desktop`.

## Requisitos

- **Debian 13 (trixie)** com GNOME 48 (`task-gnome-desktop`, a opção "GNOME" do instalador do Debian),
  na sessão padrão (Wayland) ou na X11, ou com Cinnamon 6 (`task-cinnamon-desktop`)
- Outras distribuições com GNOME 46+ e base Debian devem funcionar, pois tudo passa pelo `dconf`
- Para quem vem de uma versão anterior na mesma máquina: rode antes `git checkout xfce-final && ./scripts/uninstall.sh`
  e depois `git checkout main`
- `sudo` configurado para o seu usuário (modo terminal) ou `pkexec` (Central)
- Central: `python3-gi` e `gir1.2-gtk-3.0` (o lançador oferece instalar)

## Licença

MIT. A paleta e o papel de parede Europa vêm do tema
[omarchy-europa-theme](https://github.com/donnes/omarchy-europa-theme), também MIT.
