# b1n dark — fonte do Nemo (gerenciado por debian-cinnamon-b1n-dark)
#
# A lista do Nemo usa a fonte geral do sistema (gtk-font-name) e ignora o CSS
# do tema. Esta extensão fixa nela a fonte dos apps escolhida no install.sh
# (--ui-font). Instalada pelo apply-cinnamon.sh; requer nemo-python.
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GObject, Gtk, Nemo

FONT = "@FONT@"


def _apply(settings, *_):
    if settings.get_property("gtk-font-name") != FONT:
        settings.set_property("gtk-font-name", FONT)


_settings = Gtk.Settings.get_default()
if _settings is not None:
    _apply(_settings)
    # o cinnamon-settings-daemon pode reenviar a fonte geral: volta para a do Nemo
    _settings.connect("notify::gtk-font-name", _apply)


class B1nNemoFont(GObject.GObject, Nemo.NameAndDescProvider):
    def get_name_and_desc(self):
        return ["b1n dark:::Fonte dos apps (%s) nas janelas do Nemo" % FONT]
