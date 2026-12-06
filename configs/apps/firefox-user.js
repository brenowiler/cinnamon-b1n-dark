// Tema do sistema: o Firefox segue o GTK b1n-dark (cores, escuro, acento âmbar)
user_pref("browser.theme.toolbar-theme", 2);
user_pref("layout.css.prefers-color-scheme.content-override", 2);
// barra de título e bordas do xfwm4 (cantos retos, — □ × b1n)
user_pref("browser.tabs.inTitlebar", 0);
// diálogos de arquivo GTK direto (b1n-dark), sem passar pelo portal
user_pref("widget.use-xdg-desktop-portal.file-picker", 0);
user_pref("widget.use-xdg-desktop-portal.mime-handler", 0);
// libera o userChrome.css (cantos retos e marcador âmbar)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
// tipografia b1n
user_pref("font.default.x-western", "sans-serif");
user_pref("font.name.sans-serif.x-western", "IBM Plex Sans");
user_pref("font.name.monospace.x-western", "JetBrains Mono");
user_pref("font.size.monospace.x-western", 13);
