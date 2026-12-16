// b1n dark — extensão do tema.
//
// 1. Estilo: o GNOME Shell carrega stylesheet.css enquanto ela está ativa
//    (ajustes da dock que precisam valer sobre o CSS da própria Dash to Dock).
// 2. Áreas de trabalho no jeito do Omarchy: números 1, 2, 3… no canto
//    esquerdo da barra, no lugar do botão Atividades. A área atual fica
//    destacada, as que têm janelas ficam acesas e as vazias, apagadas.
//    Clique troca de área; a rodinha do mouse passa para a próxima/anterior.
//    A visão geral continua na tecla Super.
import Clutter from 'gi://Clutter';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

class AreasDeTrabalho {
    constructor() {
        this._wm = global.workspace_manager;
        this._sinaisAreas = [];
        this._caixa = new St.BoxLayout({
            style_class: 'b1n-areas',
            reactive: true,
            y_align: Clutter.ActorAlign.CENTER,
        });
        this._caixa.connect('scroll-event', (_ator, evento) => this._rolar(evento));

        this._sinais = [
            [this._wm, this._wm.connect('notify::n-workspaces', () => this._montar())],
            [this._wm, this._wm.connect('workspaces-reordered', () => this._montar())],
            [this._wm, this._wm.connect('active-workspace-changed', () => this._atualizar())],
            [global.display, global.display.connect('window-created', () => this._atualizarDepois())],
        ];

        // Lugar do botão Atividades (que fica escondido enquanto a extensão está ligada).
        this._atividades = Main.panel.statusArea.activities?.container ?? null;
        this._atividades?.hide();
        Main.panel._leftBox.insert_child_at_index(this._caixa, 0);
        this._montar();
    }

    _montar() {
        for (const [area, id] of this._sinaisAreas)
            area.disconnect(id);
        this._sinaisAreas = [];
        this._caixa.destroy_all_children();
        this._botoes = [];
        for (let i = 0; i < this._wm.n_workspaces; i++) {
            const area = this._wm.get_workspace_by_index(i);
            const botao = new St.Button({
                style_class: 'b1n-area',
                y_align: Clutter.ActorAlign.CENTER,
                can_focus: true,
            });
            // número e, embaixo, uma marca de 2 px (sublinhado da área atual
            // no estilo Omarchy; o St não desenha borda só de um lado)
            const conteudo = new St.BoxLayout({vertical: true, y_expand: true});
            conteudo.add_child(new St.Label({
                text: String(i + 1),
                style_class: 'b1n-area-numero',
                x_align: Clutter.ActorAlign.CENTER,
                y_align: Clutter.ActorAlign.CENTER,
                y_expand: true,
            }));
            conteudo.add_child(new St.Widget({style_class: 'b1n-area-marca', x_expand: true}));
            botao.set_child(conteudo);
            botao.connect('clicked', () => {
                const alvo = this._wm.get_workspace_by_index(i);
                if (alvo)
                    alvo.activate(global.get_current_time());
            });
            this._caixa.add_child(botao);
            this._botoes.push(botao);
            this._sinaisAreas.push(
                [area, area.connect('window-added', () => this._atualizarDepois())],
                [area, area.connect('window-removed', () => this._atualizarDepois())]);
        }
        this._atualizar();
    }

    // Janela nova ainda não tem tipo e área definidos no mesmo instante.
    _atualizarDepois() {
        if (this._pendente)
            return;
        this._pendente = setTimeout(() => {
            this._pendente = 0;
            this._atualizar();
        }, 50);
    }

    _ocupada(area) {
        return area.list_windows().some(j =>
            !j.is_skip_taskbar() && !j.is_on_all_workspaces());
    }

    _atualizar() {
        if (!this._botoes)
            return;
        const atual = this._wm.get_active_workspace_index();
        this._botoes.forEach((botao, i) => {
            const area = this._wm.get_workspace_by_index(i);
            const ativa = i === atual;
            const ocupada = area ? this._ocupada(area) : false;
            if (ativa) botao.add_style_class_name('b1n-area-ativa');
            else botao.remove_style_class_name('b1n-area-ativa');
            if (!ativa && !ocupada) botao.add_style_class_name('b1n-area-vazia');
            else botao.remove_style_class_name('b1n-area-vazia');
            botao.accessible_name = `Área de trabalho ${i + 1}${ativa ? ' (atual)' : ''}`;
        });
    }

    _rolar(evento) {
        const direcao = evento.get_scroll_direction();
        let passo = 0;
        if (direcao === Clutter.ScrollDirection.UP || direcao === Clutter.ScrollDirection.LEFT)
            passo = -1;
        else if (direcao === Clutter.ScrollDirection.DOWN || direcao === Clutter.ScrollDirection.RIGHT)
            passo = 1;
        if (!passo)
            return Clutter.EVENT_PROPAGATE;
        const alvo = this._wm.get_active_workspace_index() + passo;
        if (alvo >= 0 && alvo < this._wm.n_workspaces)
            this._wm.get_workspace_by_index(alvo).activate(global.get_current_time());
        return Clutter.EVENT_STOP;
    }

    destroy() {
        if (this._pendente)
            clearTimeout(this._pendente);
        for (const [objeto, id] of [...this._sinais, ...this._sinaisAreas])
            objeto.disconnect(id);
        this._sinais = this._sinaisAreas = [];
        this._caixa.destroy();
        this._atividades?.show();
    }
}

export default class B1nDarkExtension extends Extension {
    enable() {
        this._areas = new AreasDeTrabalho();
    }

    disable() {
        this._areas?.destroy();
        this._areas = null;
    }
}
