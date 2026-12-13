# Ajustes por aplicativo (app overrides)

O tema `b1n-dark` cobre automaticamente o GNOME (Shell, barra, dock, notificações, terminal), os
apps GTK 3 e GTK 4/libadwaita e os apps Qt (pelo qt5ct/qt6ct, com a paleta e as fontes b1n). Apps
baseados em **Chromium/Electron/CEF** desenham a própria interface.

> **Automatizado:** o item **Perfis visuais dos apps** da Central (ou `scripts/apply-app-profiles.sh`)
> já aplica, com backup e reversão (`--restore`): VS Code (barra nativa, JetBrainsMono Nerd Font, paleta b1n),
> Chrome (tema GTK e abas na barra de título), Flameshot (branco-gelo/vermelho), Wireshark (JetBrainsMono Nerd Font) e
> DBeaver (fonte do editor). Os passos abaixo cobrem o que ainda é manual (Discord, Spotify, tema GTK
> do Chrome) ou servem para conferir/ajustar à mão.

**Regra geral:** sempre que o app oferecer uma opção de *barra de título do sistema/nativa*, ative-a.
A janela passa a ser decorada pelo GNOME (Mutter) com o tema b1n (botões `— □ ×` à direita). Cantos arredondados **dentro** do conteúdo de apps Electron (abas, cartões, campos)
não podem ser removidos por tema do sistema.

> Os menus de apps proprietários mudam com frequência. Se uma opção não estiver no lugar indicado,
> procure-a pelo nome na busca de configurações do próprio app.

---

## Google Chrome (`.deb` oficial)

> **Automático:** a etapa `browsers` e o perfil `chrome` já deixam o Chrome no tema **GTK**, que usa as cores
> do tema GTK b1n-dark, e com as abas na barra de título. Os passos abaixo servem só para conferir ou ajustar.

1. Em `chrome://settings/appearance`:
   - **Tema:** **GTK** (cores do tema GTK b1n-dark; padrão do b1n no GNOME).
   - **Usar barra de título e bordas do sistema** desligado: as abas ficam na barra de título, como nos
     apps do GNOME (ligue se preferir a barra do sistema).
2. Opcional: interface e páginas internas sempre escuras. Crie um lançador local com flags (sobrevive às
   atualizações do pacote):

```bash
mkdir -p ~/.local/share/applications
```

```bash
sed 's|^Exec=/usr/bin/google-chrome-stable|Exec=/usr/bin/google-chrome-stable --force-dark-mode --enable-features=WebUIDarkMode|' /usr/share/applications/google-chrome.desktop > ~/.local/share/applications/google-chrome.desktop
```

3. Fontes: em `chrome://settings/fonts`, defina *Sans-serif*: **Adwaita Sans** e *Largura fixa*:
   **JetBrainsMono Nerd Font**. O fontconfig já mapeia Courier/Consolas/Menlo para a monoespaçada.

## Firefox (`firefox-esr` do Debian)

> **Automático:** a etapa `browsers` (políticas do sistema) e o perfil `firefox` (`user.js` e
> `userChrome.css` em cada perfil) já aplicam tudo isto.

- **Tema:** em *Extensões e temas → Temas*, deixe **Sistema**. O Firefox desenha com as cores do GTK
  b1n-dark: grafite, acento branco-gelo e modo escuro.
- **Barra de título:** *Personalizar barra de ferramentas → Barra de título* desligada: as abas ficam na
  barra de título, como nos apps do GNOME.
- **Cantos retos e aba atual com marcador branco-gelo:** vêm do `userChrome.css` (pasta `chrome/` do perfil),
  liberado pela opção `toolkit.legacyUserProfileCustomizations.stylesheets`.
- **Fontes:** *Configurações → Geral → Fontes*: padrão *Sans Serif*, Adwaita Sans, e monoespaçada JetBrainsMono Nerd Font.
- Confira as políticas em `about:policies`.

## Visual Studio Code (repositório Microsoft)

Abra **Preferences: Open User Settings (JSON)** e acrescente:

```jsonc
{
  // barra de título do sistema → botões b1n
  "window.titleBarStyle": "native",
  "window.customTitleBarVisibility": "never",
  "window.menuBarVisibility": "classic",
  "window.dialogStyle": "native",

  // tipografia técnica
  "editor.fontFamily": "'JetBrainsMono Nerd Font', 'JetBrains Mono', monospace",
  "editor.fontSize": 13,
  "editor.fontLigatures": false,
  "editor.fontVariations": false,
  "terminal.integrated.fontFamily": "'JetBrainsMono Nerd Font', 'JetBrains Mono'",
  "terminal.integrated.cursorStyle": "block",

  // paleta b1n sobre o Default Dark Modern
  "workbench.colorTheme": "Default Dark Modern",
  "workbench.colorCustomizations": {
    "[Default Dark Modern]": {
      "editor.background": "#161618",
      "editorGutter.background": "#161618",
      "sideBar.background": "#161618",
      "sideBar.border": "#2c2c30",
      "activityBar.background": "#161618",
      "activityBar.border": "#2c2c30",
      "activityBar.activeBorder": "#e1ebf7",
      "activityBarBadge.background": "#e1ebf7",
      "activityBarBadge.foreground": "#161618",
      "titleBar.activeBackground": "#1c1c1e",
      "titleBar.border": "#2c2c30",
      "statusBar.background": "#161618",
      "statusBar.border": "#2c2c30",
      "statusBar.foreground": "#9ba7b5",
      "statusBarItem.remoteBackground": "#e1ebf7",
      "statusBarItem.remoteForeground": "#161618",
      "tab.activeBackground": "#1c1c1e",
      "tab.inactiveBackground": "#161618",
      "tab.activeBorderTop": "#e1ebf7",
      "tab.border": "#2c2c30",
      "editorGroupHeader.tabsBackground": "#161618",
      "panel.background": "#161618",
      "panel.border": "#2c2c30",
      "terminal.background": "#161618",
      "focusBorder": "#e1ebf7",
      "list.activeSelectionBackground": "#2a2a2d",
      "list.inactiveSelectionBackground": "#232326",
      "list.hoverBackground": "#232326",
      "editor.selectionBackground": "#e1ebf744",
      "editor.lineHighlightBackground": "#1c1c1e",
      "editorCursor.foreground": "#e1ebf7",
      "button.background": "#e1ebf722",
      "button.foreground": "#e1ebf7",
      "button.border": "#e1ebf7",
      "input.background": "#1c1c1e",
      "input.border": "#3d3f43",
      "errorForeground": "#fa6d80",
      "editorError.foreground": "#fa6d80",
      "editorWarning.foreground": "#ffd330",
      "gitDecoration.addedResourceForeground": "#cef058",
      "gitDecoration.modifiedResourceForeground": "#ffd330",
      "gitDecoration.deletedResourceForeground": "#fa6d80"
    }
  }
}
```

Reinicie o VS Code depois de mudar `window.titleBarStyle`.

## Discord (Flathub: `com.discordapp.Discord`)

- O Discord é um app Electron que, no Linux, normalmente desenha a própria barra de título. Se a sua versão
  oferecer a opção de **barra de título nativa/do sistema** (procure por "title bar" ou "barra de título" nas
  configurações), ative-a e reinicie o app para usar a barra de título do sistema.
- Tema: **Configurações de Usuário → Aparência → Escuro** (ou o tom mais escuro disponível, como
  *Midnight*), que fica mais próximo de `#161618`.
- Fontes e escala: **Aparência → Escala da fonte** ou **Acessibilidade**.
- O override global do Flatpak já dá ao app acesso a `~/.themes`, `~/.config/gtk-3.0` e às fontes,
  então diálogos nativos (abrir/salvar arquivo, via portal) seguem o b1n dark.
- **Não recomendado:** clientes modificados (BetterDiscord, Vencord etc.) permitem CSS com
  `border-radius: 0`, mas violam os Termos de Serviço do Discord.

Para conferir ou ajustar as permissões do Flatpak:

```bash
flatpak override --user --show com.discordapp.Discord
```

## Spotify (Flathub: `com.spotify.Client`)

- O cliente Linux é baseado em CEF. Dependendo da versão, a janela usa a decoração do sistema (e então
  já fica reta, com os botões b1n) ou uma barra própria. Se houver opção de barra de título nativa nas
  configurações, prefira-a.
- O Spotify não segue o tema GTK no conteúdo, e o modo escuro é o padrão.
- Escala de interface em telas HiDPI: crie um lançador local e acrescente a flag ao `Exec=`:

```bash
cp /var/lib/flatpak/exports/share/applications/com.spotify.Client.desktop ~/.local/share/applications/
```

```bash
sed -i 's|com.spotify.Client |com.spotify.Client --force-device-scale-factor=1.25 |' ~/.local/share/applications/com.spotify.Client.desktop
```

- Personalização de cores (opcional, de terceiros): o *Spicetify* aceita uma paleta customizada. Use as
  cores da tabela do README.

## DBeaver CE (repositório `dbeaver.io`)

O DBeaver é Eclipse/SWT sobre **GTK 3**, então herda o tema `b1n-dark` e os cantos retos diretamente.

1. **Window → Preferences → User Interface → Appearance**
   - **Theme:** *Classic*, que usa o GTK e portanto a paleta b1n. O tema *Dark* interno aplica um CSS
     próprio e ignora parte do tema do sistema.
2. **Appearance → Colors and Fonts**
   - *Basic → Text Font*: **JetBrainsMono Nerd Font 10**
   - *DBeaver Fonts → Result Sets/Grid font*: **JetBrainsMono Nerd Font 10**, com algarismos tabulares nas colunas
     numéricas
3. Se a interface parecer clara, verifique se o DBeaver não foi iniciado com outro `GTK_THEME`:

```bash
GTK_THEME=b1n-dark dbeaver-ce
```

## Apps Qt (qBittorrent, Wireshark, Flameshot)

O `install.sh` adiciona ao `~/.xsessionrc` a linha `QT_QPA_PLATFORMTHEME=gtk3`, e o `setup-apps.sh`
instala `qt5-gtk-platformtheme`/`qt6-gtk-platformtheme`. Depois de um novo login, a paleta GTK
passa a valer nos apps Qt.

- **qBittorrent:** *Ferramentas → Opções → Comportamento → Interface*, com o esquema de cores
  **Escuro** ou **Sistema**.
- **Wireshark:** *Editar → Preferências → Aparência → Fonte e Cores*, com a fonte principal
  **JetBrainsMono Nerd Font 10** e o painel de bytes em monoespaçada. Sem root, a captura funciona após novo login
  (grupo `wireshark`).
- **Flameshot:** cores alinhadas ao b1n em `~/.config/flameshot/flameshot.ini`:

```ini
[General]
uiColor=#e1ebf7
contrastUiColor=#161618
drawColor=#fa6d80
```

## Whatsie e HopToDesk

- **Whatsie (Flathub):** *Settings → Appearance → Theme: Dark*. A janela usa a decoração do sistema.
- **HopToDesk:** usa a decoração do sistema. Em *Configurações → Tema*, escolha **Escuro**.

## Apps GTK com CSD (headerbar)

Apps GTK com headerbar (CSD) recebem `border-radius: 0` pelo tema e por `~/.config/gtk-3.0/gtk.css`.
Para um app GTK 3 que você prefere com a barra do sistema, o pacote `gtk3-nocsd` (se disponível na sua
versão do Debian) remove a CSD:

```bash
gtk3-nocsd nome-do-app
```

---

### Diagnóstico rápido

Verificar qual tema GTK um app recebe:

```bash
GTK_DEBUG=interactive gnome-calculator
```

Conferir o override global do Flatpak:

```bash
flatpak override --user --show
```

Ver a fonte resolvida para monospace:

```bash
fc-match monospace
```
