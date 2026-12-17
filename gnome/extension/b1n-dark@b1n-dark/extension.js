// b1n dark — extensão do tema.
//
// 1. Estilo: o GNOME Shell carrega stylesheet.css enquanto ela está ativa
//    (ajustes da dock que precisam valer sobre o CSS da própria Dash to Dock).
// 2. Áreas de trabalho no jeito do Omarchy: números 1, 2, 3… no canto
//    esquerdo da barra, no lugar do botão Atividades. A área atual fica
//    destacada, as que têm janelas ficam acesas e as vazias, apagadas.
//    Clique troca de área; a rodinha do mouse passa para a próxima/anterior.
//    A visão geral continua na tecla Super.
// 3. Apps web em segundo plano: veja SegundoPlano, mais abaixo.
// 4. Não lidas dos apps web na dock: veja NaoLidasNaDock, mais abaixo.
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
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

// 3. Apps web em segundo plano (Discord, WhatsApp, Outlook…): nada abre
//    sozinho. Depois que você abre o app, ele ganha um ícone na barra e, se a
//    janela for fechada, volta a rodar escondido (as notificações continuam
//    chegando). Clique mostra/esconde; botão direito tem "Encerrar", que
//    fecha de verdade e tira o ícone da barra.
//    A lista vem de ~/.config/b1n-dark/segundo-plano (um nome por linha,
//    aceita *; criado pelo scripts/webapps.sh).
const PREFIXO = 'b1n-webapp-';
const PADRAO = ['discord', 'whatsapp-*', 'outlook-*'];

function lerPadroes() {
    const caminho = GLib.build_filenamev([GLib.get_user_config_dir(), 'b1n-dark', 'segundo-plano']);
    try {
        const [, bytes] = GLib.file_get_contents(caminho);
        return new TextDecoder().decode(bytes).split('\n')
            .map(l => l.replace(/#.*/, '').trim()).filter(Boolean);
    } catch {
        return PADRAO;
    }
}

function casa(padrao, slug) {
    const re = new RegExp(`^${padrao.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*')}$`);
    return re.test(slug);
}

const BotaoSegundoPlano = GObject.registerClass(
class BotaoSegundoPlano extends PanelMenu.Button {
    _init(item) {
        super._init(0.5, item.nome, false);
        this._item = item;
        this.add_style_class_name('b1n-bg-app');
        // ícone e, ao lado, a contagem de não lidas (como na Waybar)
        const caixa = new St.BoxLayout({style_class: 'b1n-bg-caixa', y_align: Clutter.ActorAlign.CENTER});
        this._icone = new St.Icon({gicon: item.app.get_icon(), style_class: 'b1n-bg-icone'});
        caixa.add_child(this._icone);
        this._selo = new St.Label({
            style_class: 'b1n-bg-selo',
            y_align: Clutter.ActorAlign.CENTER,
            visible: false,
        });
        caixa.add_child(this._selo);
        this.add_child(caixa);

        this.menu.addMenuItem(new PopupMenu.PopupMenuItem(item.nome, {reactive: false}));
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this.menu.addAction('Mostrar', () => item.mostrar());
        this.menu.addAction('Encerrar', () => item.encerrar());
    }

    // clique esquerdo mostra/esconde; o direito (e o do meio) abre o menu
    vfunc_event(evento) {
        const tipo = evento.type();
        if ((tipo === Clutter.EventType.BUTTON_PRESS && evento.get_button() === Clutter.BUTTON_PRIMARY) ||
            tipo === Clutter.EventType.TOUCH_BEGIN) {
            this._item.alternar();
            return Clutter.EVENT_STOP;
        }
        return super.vfunc_event(evento);
    }

    atualizar(rodando, selo) {
        // só aparece na barra enquanto o app está aberto
        this.visible = rodando;
        if (!rodando)
            this.menu.close();
        this._selo.text = selo;
        this._selo.visible = selo !== '';
        this.accessible_name = `${this._item.nome}${selo ? `, ${selo} não lidas` : ''}`;
    }
});

class AppSegundoPlano {
    constructor(slug, app) {
        this.slug = slug;
        this.app = app;
        this.classe = PREFIXO + slug;
        this.nome = app.get_name();
        this.esconderAoAbrir = false;
        this.encerrando = false;
        this.botao = new BotaoSegundoPlano(this);
        this._sinaisJanelas = new Map();
    }

    janelas() {
        return [...this._sinaisJanelas.keys()];
    }

    abrir(escondido) {
        this.esconderAoAbrir = escondido;
        this.encerrando = false;
        const ctx = global.create_app_launch_context(0, -1);
        try {
            this.app.get_app_info().launch([], ctx);
        } catch (e) {
            console.warn(`b1n dark: não abriu ${this.nome}: ${e.message}`);
        }
    }

    mostrar() {
        this._segurar = null;
        const js = this.janelas();
        if (!js.length) {
            this.abrir(false);
            return;
        }
        Main.activateWindow(js[0]);
    }

    // clique do usuário: libera a janela recém-aberta
    alternar() {
        this._segurar = null;
        const js = this.janelas();
        const foco = global.display.focus_window;
        if (js.length && js.some(j => j === foco) && !js[0].minimized)
            js.forEach(j => j.minimize());
        else
            this.mostrar();
    }

    encerrar() {
        this.encerrando = true;
        this.janelas().forEach(j => j.delete(global.get_current_time()));
    }

    // janela nova deste app: acompanha o título (contagem de não lidas) e
    // o fechamento; aberta "escondida" nasce minimizada
    acompanhar(janela) {
        if (this._sinaisJanelas.has(janela))
            return;
        this._sinaisJanelas.set(janela, [
            janela.connect('notify::title', () => this.atualizar()),
            janela.connect('unmanaged', () => this.soltou(janela)),
        ]);
        // minimiza só depois que a janela aparece: minimizar antes do
        // primeiro quadro trava a visão geral do GNOME
        if (this.esconderAoAbrir) {
            this.esconderAoAbrir = false;
            this._segurar = janela;
            setTimeout(() => {
                if (this._segurar === janela)
                    this._segurar = null;
            }, 8000);
        }
        this.atualizar();
    }

    // a janela fechou: se não foi pelo "Encerrar", reabre escondido
    soltou(janela) {
        for (const id of this._sinaisJanelas.get(janela) ?? [])
            janela.disconnect(id);
        this._sinaisJanelas.delete(janela);
        if (!this.encerrando && !this.janelas().length && !this._reabrir) {
            this._reabrir = setTimeout(() => {
                this._reabrir = 0;
                if (!this.encerrando && !this.janelas().length)
                    this.abrir(true);
                this.atualizar();
            }, 1500);
        }
        this.atualizar();
    }

    atualizar() {
        const js = this.janelas();
        let selo = '';
        for (const j of js) {
            const t = j.get_title() ?? '';
            const n = t.match(/^\((\d+\+?)\)/);
            if (n) { selo = n[1]; break; }
            if (/^[•●]/.test(t)) selo = '•';
        }
        // o ícone continua na barra enquanto o app reabre escondido
        const ativo = js.length > 0 || (!this.encerrando && (this._reabrir || this.esconderAoAbrir));
        this.botao.atualizar(Boolean(ativo), selo);
    }

    destroy() {
        if (this._reabrir)
            clearTimeout(this._reabrir);
        for (const [janela, ids] of this._sinaisJanelas)
            ids.forEach(id => janela.disconnect(id));
        this._sinaisJanelas.clear();
        this.botao.destroy();
    }
}

class SegundoPlano {
    constructor() {
        const padroes = lerPadroes();
        const sistema = Shell.AppSystem.get_default();
        const slugs = sistema.get_installed()
            .map(info => info.get_id() ?? '')
            .filter(id => id.startsWith(PREFIXO) && id.endsWith('.desktop'))
            .map(id => id.slice(PREFIXO.length, -'.desktop'.length));
        // ordem do arquivo de configuração, depois alfabética
        const escolhidos = [];
        for (const p of padroes) {
            for (const s of slugs.filter(x => casa(p, x)).sort()) {
                if (!escolhidos.includes(s))
                    escolhidos.push(s);
            }
        }
        this._apps = [];
        for (const slug of escolhidos) {
            const app = sistema.lookup_app(`${PREFIXO}${slug}.desktop`);
            if (app)
                this._apps.push(new AppSegundoPlano(slug, app));
        }
        // da direita para a esquerda, todos antes do menu do sistema
        this._apps.forEach((item, i) =>
            Main.panel.addToStatusArea(`b1n-bg-${item.slug}`, item.botao, i, 'right'));

        this._sinais = [
            [global.display, global.display.connect('window-created', (_d, j) => this._nova(j))],
            [global.window_manager, global.window_manager.connect('unminimize', (_w, a) => this._mostrou(a.meta_window))],
            [global.window_manager, global.window_manager.connect('map', (_w, a) => this._mostrou(a.meta_window))],
        ];
        for (const actor of global.get_window_actors())
            this._nova(actor.meta_window);
        this._apps.forEach(a => a.atualizar());
    }

    _item(janela) {
        const classe = janela?.get_wm_class?.() ?? '';
        return this._apps.find(a => a.classe === classe) ?? null;
    }

    _nova(janela) {
        const item = this._item(janela);
        if (item && janela.get_window_type() === Meta.WindowType.NORMAL)
            item.acompanhar(janela);
    }

    // janela aberta escondida: minimiza assim que aparece, e de novo se o
    // Chrome pedir foco logo depois de abrir (sem um clique do usuário)
    _mostrou(janela) {
        const item = this._item(janela);
        if (!item || item._segurar !== janela)
            return;
        GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
            if (item._segurar === janela && !janela.minimized)
                janela.minimize();
            return GLib.SOURCE_REMOVE;
        });
    }

    destroy() {
        for (const [objeto, id] of this._sinais)
            objeto.disconnect(id);
        this._apps.forEach(a => a.destroy());
        this._apps = null;
    }
}

// 4. Não lidas na dock: o título da janela de um app web traz "(3) …" quando
//    há mensagens novas (WhatsApp, Discord, Teams…). A contagem vai para a
//    dock pelo mesmo sinal D-Bus que os apps nativos usam
//    (com.canonical.Unity.LauncherEntry), e a Dash to Dock desenha o número
//    em cima do ícone.
class NaoLidasNaDock {
    constructor() {
        this._janelas = new Map();
        this._contagens = new Map();
        this._sinais = [
            [global.display, global.display.connect('window-created', (_d, j) => this._nova(j))],
        ];
        for (const actor of global.get_window_actors())
            this._nova(actor.meta_window);
    }

    _app(janela) {
        const classe = janela?.get_wm_class?.() ?? '';
        return classe.startsWith(PREFIXO) ? `${classe}.desktop` : null;
    }

    _nova(janela) {
        const app = this._app(janela);
        if (!app || this._janelas.has(janela))
            return;
        this._janelas.set(janela, {app, ids: [
            janela.connect('notify::title', () => this._atualizar(app)),
            janela.connect('unmanaged', () => {
                this._soltar(janela);
                this._atualizar(app);
            }),
        ]});
        this._atualizar(app);
    }

    _soltar(janela) {
        const dados = this._janelas.get(janela);
        if (!dados)
            return;
        dados.ids.forEach(id => janela.disconnect(id));
        this._janelas.delete(janela);
    }

    _atualizar(app) {
        let n = 0;
        for (const [janela, dados] of this._janelas) {
            if (dados.app !== app)
                continue;
            const m = (janela.get_title() ?? '').match(/^\((\d+)\+?\)/);
            if (m)
                n = Math.max(n, parseInt(m[1], 10));
        }
        if ((this._contagens.get(app) ?? 0) === n)
            return;
        this._contagens.set(app, n);
        this._enviar(app, n);
    }

    _enviar(app, n) {
        try {
            Gio.DBus.session.emit_signal(null, '/com/b1n/dark/NaoLidas',
                'com.canonical.Unity.LauncherEntry', 'Update',
                new GLib.Variant('(sa{sv})', [`application://${app}`, {
                    'count': new GLib.Variant('x', n),
                    'count-visible': new GLib.Variant('b', n > 0),
                }]));
        } catch (erro) {
            console.warn(`b1n dark: não lidas na dock: ${erro.message}`);
        }
    }

    destroy() {
        for (const [objeto, id] of this._sinais)
            objeto.disconnect(id);
        for (const janela of [...this._janelas.keys()])
            this._soltar(janela);
        for (const [app, n] of this._contagens) {
            if (n > 0)
                this._enviar(app, 0);
        }
        this._contagens.clear();
    }
}

export default class B1nDarkExtension extends Extension {
    enable() {
        this._areas = new AreasDeTrabalho();
        try {
            this._naoLidas = new NaoLidasNaDock();
        } catch (erro) {
            console.error(`b1n dark: não lidas na dock: ${erro}`);
        }
        try {
            this._segundoPlano = new SegundoPlano();
        } catch (erro) {
            console.error(`b1n dark: apps em segundo plano: ${erro}`);
        }
    }

    disable() {
        this._areas?.destroy();
        this._areas = null;
        this._naoLidas?.destroy();
        this._naoLidas = null;
        this._segundoPlano?.destroy();
        this._segundoPlano = null;
    }
}
