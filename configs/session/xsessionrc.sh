# b1n dark — apps Qt (qBittorrent, Wireshark, Flameshot…) seguem o tema GTK.
# Requer qt5-gtk-platformtheme / qt6-gtk-platformtheme (instalados pelo setup-apps.sh).
if [ -z "${QT_QPA_PLATFORMTHEME:-}" ] || [ "${QT_QPA_PLATFORMTHEME}" = "qt5ct" ]; then
    export QT_QPA_PLATFORMTHEME=gtk3
fi
export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Fusion}"
