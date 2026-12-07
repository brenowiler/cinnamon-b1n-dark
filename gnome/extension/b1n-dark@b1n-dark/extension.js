// b1n dark — extensão só de estilo: o GNOME Shell carrega stylesheet.css
// enquanto ela está ativa. Nada a fazer ao ativar ou desativar.
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class B1nDarkExtension extends Extension {
    enable() {}
    disable() {}
}
