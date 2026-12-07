#!/usr/bin/env bash
# ==========================================================================
# b1n dark — gera os executáveis de distribuição em dist/:
#
#   dist/b1n-dark-installer_VERSÃO_all.deb   pacote Debian: instala em
#        /opt/b1n-dark, comando b1n-dark-installer e atalho "Central b1n"
#        no menu do GNOME
#   dist/b1n-dark-installer-VERSÃO.run       executável autoextraível: não
#        instala nada no sistema; extrai em um diretório temporário e abre
#        a Central (aceita as mesmas opções do lançador, ex.: --full)
#
# Uso: scripts/build-dist.sh [--deb] [--run]   (padrão: os dois)
# ==========================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(cat "$ROOT/VERSION")"
DIST="$ROOT/dist"
NAME=b1n-dark-installer
WANT_DEB=0 WANT_RUN=0
for a in "$@"; do
    case "$a" in --deb) WANT_DEB=1 ;; --run) WANT_RUN=1 ;; *) echo "opção desconhecida: $a" >&2; exit 2 ;; esac
done
[[ $WANT_DEB -eq 0 && $WANT_RUN -eq 0 ]] && WANT_DEB=1 WANT_RUN=1

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
mkdir -p "$DIST"

# Árvore da aplicação (só o necessário em tempo de execução).
APP="$WORK/app"
mkdir -p "$APP"
cp -a "$ROOT/themes" "$ROOT/gnome" "$ROOT/configs" "$ROOT/scripts" "$ROOT/installer" \
      "$ROOT/b1n-dark-installer" "$ROOT/VERSION" "$ROOT/LICENSE" "$ROOT/README.md" "$APP/"
rm -f "$APP/scripts/build-dist.sh"
find "$APP" -name '__pycache__' -prune -exec rm -rf {} +
find "$APP" -name '*.sh' -exec chmod 0755 {} +
chmod 0755 "$APP/b1n-dark-installer" "$APP/installer/b1n_installer.py" "$APP/scripts/lib/profile_tools.py"

if [[ $WANT_DEB -eq 1 ]]; then
    PKG="$WORK/deb"
    install -d "$PKG/DEBIAN" "$PKG/opt" "$PKG/usr/bin" "$PKG/usr/share/applications" \
               "$PKG/usr/share/icons/hicolor/scalable/apps" "$PKG/usr/share/doc/$NAME"
    cp -a "$APP" "$PKG/opt/b1n-dark"
    ln -s /opt/b1n-dark/b1n-dark-installer "$PKG/usr/bin/$NAME"
    install -m 0644 "$ROOT/installer/$NAME.desktop" "$PKG/usr/share/applications/"
    install -m 0644 "$ROOT/installer/icon.svg" "$PKG/usr/share/icons/hicolor/scalable/apps/$NAME.svg"
    install -m 0644 "$ROOT/LICENSE" "$PKG/usr/share/doc/$NAME/copyright"
    SIZE="$(du -sk "$PKG" | cut -f1)"
    cat > "$PKG/DEBIAN/control" <<CTRL
Package: $NAME
Version: $VERSION
Section: x11
Priority: optional
Architecture: all
Installed-Size: $SIZE
Depends: bash, python3, python3-gi, gir1.2-gtk-3.0, pkexec | policykit-1, fontconfig, libglib2.0-bin
Recommends: fonts-ibm-plex, fonts-jetbrains-mono, gnome-shell-extensions, gnome-shell-extension-dashtodock, gnome-shell-extension-appindicator, dconf-cli, qt6ct, flatpak
Suggests: task-gnome-desktop
Maintainer: b1n dark <noreply@localhost>
Description: Central de Instalação do tema b1n dark para Debian GNOME
 Loja gráfica que instala o tema b1n dark (GNOME Shell, barra e dock,
 GTK 3/4, libadwaita, Qt e Flatpak), perfis visuais dos aplicativos
 e um catálogo de aplicativos (Chrome, VS Code, DBeaver, Wireshark, Discord,
 Spotify e outros), item a item ou em uma instalação completa.
 .
 O tema é aplicado por usuário; o pacote não altera nada sozinho.
CTRL
    cat > "$PKG/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true
fi
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
POST
    chmod 0755 "$PKG/DEBIAN/postinst"
    cp "$PKG/DEBIAN/postinst" "$PKG/DEBIAN/postrm"
    DEB="$DIST/${NAME}_${VERSION}_all.deb"
    dpkg-deb --root-owner-group -Zxz --build "$PKG" "$DEB" >/dev/null
    echo "  ✓ $DEB"
fi

if [[ $WANT_RUN -eq 1 ]]; then
    RUN="$DIST/$NAME-$VERSION.run"
    tar -C "$APP" -czf "$WORK/payload.tar.gz" .
    cat > "$RUN" <<'HEAD'
#!/usr/bin/env bash
# b1n dark — Central de Instalação (executável autoextraível).
#   ./b1n-dark-installer-VERSÃO.run [opções do lançador]
#   ./b1n-dark-installer-VERSÃO.run --extract DIR   apenas extrai os arquivos
set -euo pipefail
LINE=$(awk '/^__PAYLOAD__$/ { print NR + 1; exit }' "$0")
if [[ "${1:-}" == "--extract" ]]; then
    dest="${2:?informe o diretório}"; mkdir -p "$dest"
    tail -n +"$LINE" "$0" | tar -xz -C "$dest"
    echo "extraído em $dest"; exit 0
fi
DIR="$(mktemp -d "${TMPDIR:-/tmp}/b1n-dark.XXXXXX")"
chmod 0755 "$DIR"
trap 'rm -rf "$DIR"' EXIT
tail -n +"$LINE" "$0" | tar -xz -C "$DIR"
bash "$DIR/b1n-dark-installer" "$@"
exit $?
__PAYLOAD__
HEAD
    cat "$WORK/payload.tar.gz" >> "$RUN"
    chmod 0755 "$RUN"
    echo "  ✓ $RUN"
fi
