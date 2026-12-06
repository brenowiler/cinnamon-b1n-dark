# b1n dark — apps Qt 5 e Qt 6 usam a paleta, fontes e QSS do b1n via qt5ct/qt6ct.
# O qt6ct também responde pela chave "qt5ct", então uma variável serve aos dois.
# Requer os pacotes qt5ct e qt6ct (etapa "base" do setup-apps.sh).
if [ -z "${QT_QPA_PLATFORMTHEME:-}" ] || [ "${QT_QPA_PLATFORMTHEME}" = "gtk3" ] || [ "${QT_QPA_PLATFORMTHEME}" = "gtk2" ]; then
    export QT_QPA_PLATFORMTHEME=qt5ct
fi

# Escala: Qt segue a escala do Cinnamon (Xft.dpi), inclusive fracionária, igual
# ao GTK e ao Electron, sem arredondar 1,25 → 1 nem deduzir DPI pelo monitor.
export QT_ENABLE_HIGHDPI_SCALING=1
export QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
export QT_AUTO_SCREEN_SCALE_FACTOR=0
