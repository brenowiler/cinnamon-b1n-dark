// Tema do sistema: o Firefox segue o GTK b1n-dark (cores, escuro, acento branco-gelo)
user_pref("browser.theme.toolbar-theme", 2);
user_pref("layout.css.prefers-color-scheme.content-override", 2);
// abas na barra de título, como os apps do GNOME (— □ × do tema b1n-dark)
user_pref("browser.tabs.inTitlebar", 1);
// libera o userChrome.css (cantos retos e marcador branco-gelo)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
// tipografia do Omarchy: Adwaita Sans no texto, JetBrainsMono Nerd Font no código
user_pref("font.default.x-western", "sans-serif");
user_pref("font.name.sans-serif.x-western", "Adwaita Sans");
user_pref("font.name.monospace.x-western", "JetBrainsMono Nerd Font");
user_pref("font.size.monospace.x-western", 13);
// modo compacto: abas e barra de ferramentas mais baixas
user_pref("browser.compactmode.show", true);
user_pref("browser.uidensity", 1);
