#!/usr/bin/env python3
"""
b1n dark — Central de Instalação.

Loja no estilo Discover para instalar ou remover o tema b1n dark, os perfis
visuais e os aplicativos do catálogo, item a item ou de uma vez
(«Instalação completa»). A parte de sistema roda em uma única chamada
pkexec ao scripts/setup-apps.sh; a parte do usuário (tema, perfis) roda
sem privilégios.

  b1n_installer.py [--dry-run] [--page ID] [--detail ID] [--queue IDS]

  --dry-run    não executa nada: simula a saída (útil para testar a interface)
  --page ID    abre nesta página (home, installed, queue ou uma categoria)
  --detail ID  abre o detalhe de um item
  --queue IDS  coloca itens na fila ao abrir (separados por vírgula)
"""
import argparse
import glob
import io
import json
import os
import pwd
import re
import shutil
import subprocess
import sys
import threading
import time

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk, Pango  # noqa: E402

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.environ.get("B1N_PROJECT_ROOT") or os.path.dirname(HERE)
SCRIPTS = os.path.join(ROOT, "scripts")
STATE_DIR = os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "b1n-dark")
APP_TITLE = "Central b1n"
ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
PALETTE = ["#161618", "#1c1c1e", "#2a2a2d", "#2c2c30", "#e1ebf7", "#8fd8d2", "#93b6f2", "#fa6d80"]


# ---------------------------------------------------------------- estado ---
def _run_ok(argv):
    try:
        return subprocess.run(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                              timeout=20).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def _output(argv):
    try:
        return subprocess.run(argv, capture_output=True, text=True, timeout=20).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def deb_installed(pkg):
    return _output(["dpkg-query", "-W", "-f=${Status}", pkg]).strip() == "install ok installed"


def flatpak_installed(app_id):
    return bool(shutil.which("flatpak")) and _run_ok(["flatpak", "info", app_id])


def _origin(spec):
    """Texto curto da origem de um item (para a tela de detalhes)."""
    v = next(iter(spec.values()), "")
    if isinstance(v, list):
        v = v[0] if v else ""
    return str(v)


def check(spec):
    if "never" in spec:
        return False
    if "deb" in spec:
        return deb_installed(spec["deb"])
    if "deb_all" in spec:
        return all(deb_installed(p) for p in spec["deb_all"])
    if "flatpak" in spec:
        return flatpak_installed(spec["flatpak"])
    if "flathub" in spec:
        return bool(shutil.which("flatpak")) and "flathub" in _output(
            ["flatpak", "remotes", "--columns=name"]).split()
    if "theme" in spec:
        name = spec["theme"]
        return any(os.path.isfile(os.path.join(d, name, "index.theme"))
                   for d in (os.path.expanduser("~/.themes"),
                             os.path.expanduser("~/.local/share/themes"), "/usr/share/themes"))
    if "grep" in spec:
        path, text = spec["grep"]
        try:
            return text in open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            return False
    if "file" in spec:
        return os.path.exists(os.path.expanduser(spec["file"]))
    if "state" in spec:
        return bool(glob.glob(os.path.join(STATE_DIR, spec["state"])))
    if "any" in spec:
        return any(check(s) for s in spec["any"])
    return False


def os_label():
    info = {}
    try:
        for line in open("/etc/os-release", encoding="utf-8"):
            k, _, v = line.strip().partition("=")
            info[k] = v.strip('"')
    except OSError:
        pass
    arch = _output(["dpkg", "--print-architecture"]).strip() or os.uname().machine
    name = info.get("NAME", "Linux").split()[0]
    ver = info.get("VERSION_ID", "")
    code = info.get("VERSION_CODENAME", "")
    return f"{name} {ver} {code}".strip() + f" · {arch}"


# ----------------------------------------------------------------- plano ---
class Unit:
    """Uma linha do plano de execução exibido durante a aplicação."""

    def __init__(self, key, label):
        self.key, self.label, self.state = key, label, "pending"  # pending|run|ok|fail|skip
        self.row = None


class Plan:
    def __init__(self, catalog, queue, status, user):
        self.items = {i["id"]: i for i in catalog["items"]}
        inst = [i for i, op in queue.items() if op == "install"]
        rem = [i for i, op in queue.items() if op == "remove"]
        order = [i["id"] for i in catalog["items"]]
        sort = lambda ids: sorted(ids, key=order.index)  # noqa: E731
        root_inst = sort([i for i in inst if self.items[i]["kind"] == "root"])
        root_rem = sort([i for i in rem if self.items[i]["kind"] == "root"])
        self.commands = []  # (argv, [units], elevated)
        self.units = []

        if root_inst or root_rem:
            argv = ["bash", os.path.join(SCRIPTS, "setup-apps.sh"), "--target-user", user]
            units = []
            if root_inst:
                steps = root_inst if "system" in root_inst else ["system"] + root_inst
                argv += ["--only", ",".join(steps)]
                if "system" not in root_inst:
                    argv.append("--no-upgrade")
                    units.append(Unit("step:system", "Atualizar a lista de pacotes"))
            if root_rem:
                argv += ["--remove", ",".join(root_rem)]
                units += [Unit("rm:" + i, "Remover " + self.items[i]["name"]) for i in root_rem]
            units += [Unit("step:" + i, self.items[i]["name"]) for i in root_inst]
            self.commands.append((argv, units, True))

        def user_cmd(script, args, key, label):
            u = Unit(key, label)
            self.commands.append((["bash", os.path.join(SCRIPTS, script)] + args, [u], False))

        if "webapps" in rem:
            user_cmd("webapps.sh", ["--remove"], "rm:webapps", "Remover os apps web (mantém os logins)")
        if "webapps" in inst:
            user_cmd("webapps.sh", [], "step:webapps", "Criar os apps web (moldura do sistema)")
        if "theme" in rem:
            user_cmd("uninstall.sh", [], "rm:theme", "Remover o tema b1n dark")
        elif "profiles" in rem:
            user_cmd("apply-app-profiles.sh", ["--restore"], "rm:profiles", "Reverter perfis dos apps")
        if "theme" in inst:
            user_cmd("install.sh", ["--no-root", "--no-profiles"], "step:theme",
                     "Instalar o tema b1n dark")
        profiles_on = "profiles" in inst or (status.get("profiles") and "profiles" not in rem
                                             and "theme" not in rem and root_inst)
        if profiles_on:
            user_cmd("apply-app-profiles.sh", [], "step:profiles", "Aplicar perfis visuais dos apps")
        if "theme" in inst:
            user_cmd("verify.sh", [], "step:verify", "Conferir a instalação (OK / AVISO / FALHA)")
        for _, units, _ in self.commands:
            self.units += units

    @property
    def needs_root(self):
        return any(e for _, _, e in self.commands)


# --------------------------------------------------------------- widgets ---
def label(text, *classes, xalign=0.0, wrap=False, lines=0, selectable=False, chars=0):
    w = Gtk.Label(label=text, xalign=xalign)
    if chars:  # limita a largura natural de rótulos com quebra de linha
        w.set_max_width_chars(chars)
        w.set_width_chars(min(chars, 20))
    for c in classes:
        w.get_style_context().add_class(c)
    if wrap:
        w.set_line_wrap(True)
        w.set_line_wrap_mode(Pango.WrapMode.WORD_CHAR)
        if lines:
            w.set_lines(lines)
            w.set_ellipsize(Pango.EllipsizeMode.END)
    w.set_selectable(selectable)
    return w


def css_classes(widget, *classes):
    ctx = widget.get_style_context()
    for c in classes:
        ctx.add_class(c)
    return widget


def tile(item, size="tile"):
    t = label(item["monogram"], "b1n-" + size, "cat-" + item["category"], xalign=0.5)
    t.set_valign(Gtk.Align.START)
    return t


class Card(Gtk.FlowBoxChild):
    def __init__(self, app, item):
        super().__init__()
        self.app, self.item = app, item
        css_classes(self, "b1n-card-child")
        box = css_classes(Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=14), "b1n-card")
        box.set_size_request(300, 128)
        box.pack_start(tile(item), False, False, 0)

        col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        col.pack_start(label(item["name"], "b1n-card-title", wrap=True, lines=1, chars=24), False, False, 0)
        col.pack_start(label(item["summary"], "b1n-card-summary", wrap=True, lines=2, chars=30), False, False, 0)
        col.pack_start(Gtk.Box(), True, True, 0)
        foot = Gtk.Box(spacing=6)
        foot.pack_start(label(item["method"].upper(), "b1n-badge"), False, False, 0)
        self.state_badge = label("", "b1n-badge")
        foot.pack_start(self.state_badge, False, False, 0)
        self.button = css_classes(Gtk.Button(), "b1n-card-action")
        self.button.set_valign(Gtk.Align.END)
        self.button.connect("clicked", lambda *_: self.app.toggle(self.item["id"]))
        foot.pack_end(self.button, False, False, 0)
        col.pack_start(foot, False, False, 0)
        box.pack_start(col, True, True, 0)
        self.add(box)
        self.refresh()

    def refresh(self):
        iid = self.item["id"]
        installed = self.app.status.get(iid, False)
        op = self.app.queue.get(iid)
        set_badge(self.state_badge, installed, op)
        ctx = self.button.get_style_context()
        for c in ("queued-install", "queued-remove", "remove", "install"):
            ctx.remove_class(c)
        if op == "install":
            self.button.set_label("Na fila  ✕")
            ctx.add_class("queued-install")
        elif op == "remove":
            self.button.set_label("Remover  ✕")
            ctx.add_class("queued-remove")
        elif installed and self.item.get("removable"):
            self.button.set_label("Remover")
            ctx.add_class("remove")
        elif installed:
            self.button.set_label("Reaplicar")
        else:
            self.button.set_label(self.item.get("action", "Instalar"))
            ctx.add_class("install")


def set_badge(badge, installed, op):
    ctx = badge.get_style_context()
    for c in ("ok", "queued", "danger"):
        ctx.remove_class(c)
    if op == "install":
        badge.set_text("NA FILA"); ctx.add_class("queued")
    elif op == "remove":
        badge.set_text("SERÁ REMOVIDO"); ctx.add_class("danger")
    elif installed:
        badge.set_text("INSTALADO"); ctx.add_class("ok")
    badge.set_visible(bool(op or installed))
    badge.set_no_show_all(not (op or installed))


# ------------------------------------------------------------ aplicação ---
class Installer(Gtk.Application):
    def __init__(self, args):
        super().__init__(application_id="io.github.b1n.DarkInstaller")
        self.args = args
        with open(os.path.join(HERE, "catalog.json"), encoding="utf-8") as f:
            self.catalog = json.load(f)
        self.items = {i["id"]: i for i in self.catalog["items"]}
        self.cats = {c["id"]: c for c in self.catalog["categories"]}
        self.queue, self.status, self.cards = {}, {}, {}
        self.page, self.search_text, self.running = "home", "", False
        try:
            self.user = pwd.getpwuid(os.getuid()).pw_name
        except KeyError:
            self.user = os.environ.get("USER", "")

    # ---------------------------------------------------------- estilos
    def load_css(self):
        screen = Gdk.Screen.get_default()
        settings = Gtk.Settings.get_default()
        settings.set_property("gtk-application-prefer-dark-theme", True)
        theme_css = os.path.join(ROOT, "themes", "b1n-dark", "gtk-3.0", "gtk.css")
        prio = Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        for i, path in enumerate((theme_css, os.path.join(HERE, "installer.css"))):
            if os.path.isfile(path):
                p = Gtk.CssProvider()
                try:
                    p.load_from_path(path)
                except GLib.Error as e:  # não impede a abertura
                    sys.stderr.write(f"CSS {path}: {e.message}\n")
                    continue
                Gtk.StyleContext.add_provider_for_screen(screen, p, prio + i)

    # ---------------------------------------------------------- janela
    def do_activate(self):
        if self.get_windows():
            self.get_windows()[0].present()
            return
        self.load_css()
        win = Gtk.ApplicationWindow(application=self, title=APP_TITLE)
        win.set_default_size(1180, 760)
        icon = os.path.join(HERE, "icon.svg")
        if os.path.isfile(icon):
            win.set_icon_from_file(icon)
        self.win = win

        hb = Gtk.HeaderBar(show_close_button=True)
        hb.set_title(APP_TITLE)
        hb.set_subtitle("tema e aplicativos · GNOME")
        self.search = Gtk.SearchEntry(placeholder_text="Buscar no catálogo")
        self.search.set_size_request(280, -1)
        self.search.connect("search-changed", self.on_search)
        hb.pack_end(self.search)
        self.back_btn = Gtk.Button(label="‹  Voltar")
        self.back_btn.connect("clicked", lambda *_: self.show_browse())
        self.back_btn.set_no_show_all(True)
        hb.pack_start(self.back_btn)
        win.set_titlebar(hb)

        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        body = Gtk.Box()
        body.pack_start(self.build_sidebar(), False, False, 0)
        body.pack_start(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL), False, False, 0)
        self.stack = Gtk.Stack(transition_type=Gtk.StackTransitionType.CROSSFADE,
                               transition_duration=120)
        self.stack.add_named(self.build_browse(), "browse")
        self.detail_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.stack.add_named(self.detail_box, "detail")
        self.stack.add_named(self.build_progress(), "progress")
        body.pack_start(self.stack, True, True, 0)
        outer.pack_start(body, True, True, 0)
        outer.pack_start(self.build_queuebar(), False, False, 0)
        win.add(outer)

        self.refresh_status()
        for iid in filter(None, (self.args.queue or "").split(",")):
            if iid in self.items:
                self.enqueue(iid, "install", refresh=False)
        for c in self.cards.values():
            c.refresh()
        win.show_all()
        self.select_page(self.args.page or "home")
        if self.args.detail in self.items:
            self.show_detail(self.args.detail)
        self.update_queuebar()
        if self.args.autorun and self.queue and (self.args.dry_run or os.environ.get("B1N_INSTALLER_TEST")):
            self.start(Plan(self.catalog, self.queue, self.status, self.user))

    def build_sidebar(self):
        side = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "b1n-sidebar")
        side.set_size_request(240, -1)
        brand = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2), "b1n-brand")
        brand.pack_start(label("b1n dark", "b1n-brand-title"), False, False, 0)
        brand.pack_start(label("CENTRAL DE INSTALAÇÃO", "b1n-kicker"), False, False, 0)
        side.pack_start(brand, False, False, 0)

        self.nav = css_classes(Gtk.ListBox(), "b1n-nav")
        self.nav.set_selection_mode(Gtk.SelectionMode.SINGLE)
        self.nav_rows, self.nav_counts = {}, {}
        entries = [("home", "◇", "Início")]
        entries += [(c["id"], c["glyph"], c["name"]) for c in self.catalog["categories"]]
        entries += [None, ("installed", "✓", "Instalados"), ("queue", "≡", "Fila")]
        for e in entries:
            if e is None:
                sep = Gtk.ListBoxRow(selectable=False, activatable=False)
                sep.add(css_classes(Gtk.Separator(), "b1n-nav-sep"))
                self.nav.add(sep)
                continue
            pid, glyph, text = e
            row = Gtk.ListBoxRow()
            row.page_id = pid
            b = Gtk.Box(spacing=10)
            b.pack_start(label(glyph, "b1n-nav-glyph", xalign=0.5), False, False, 0)
            b.pack_start(label(text), True, True, 0)
            cnt = label("", "b1n-nav-count", xalign=1.0)
            b.pack_end(cnt, False, False, 0)
            self.nav_counts[pid] = cnt
            row.add(b)
            self.nav.add(row)
            self.nav_rows[pid] = row
        self.nav.connect("row-selected", self.on_nav)
        side.pack_start(self.nav, False, False, 0)
        side.pack_start(Gtk.Box(), True, True, 0)

        foot = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3), "b1n-sidefoot")
        foot.pack_start(label(os_label(), "b1n-mono-dim"), False, False, 0)
        foot.pack_start(label("usuário: " + (self.user or "?"), "b1n-mono-dim"), False, False, 0)
        if self.args.dry_run:
            foot.pack_start(label("MODO SIMULAÇÃO", "b1n-badge", "queued"), False, False, 4)
        side.pack_start(foot, False, False, 0)
        return side

    def build_browse(self):
        sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER)
        content = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18), "b1n-content")
        self.hero = self.build_hero()
        content.pack_start(self.hero, False, False, 0)
        head = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.page_kicker = label("", "b1n-kicker")
        self.page_title = label("", "b1n-page-title")
        head.pack_start(self.page_kicker, False, False, 0)
        head.pack_start(self.page_title, False, False, 0)
        content.pack_start(head, False, False, 0)
        self.flow = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, homogeneous=True,
                                column_spacing=12, row_spacing=12, max_children_per_line=3,
                                min_children_per_line=1, valign=Gtk.Align.START)
        self.flow.set_activate_on_single_click(True)
        for item in self.catalog["items"]:
            card = Card(self, item)
            self.cards[item["id"]] = card
            self.flow.add(card)
        self.flow.set_filter_func(self.flow_filter)
        self.flow.connect("child-activated", lambda _f, c: self.show_detail(c.item["id"]))
        content.pack_start(self.flow, False, False, 0)
        self.empty = label("Nada por aqui.", "b1n-mono-dim", xalign=0.5)
        self.empty.set_no_show_all(True)
        content.pack_start(self.empty, False, False, 24)
        sw.add(content)
        return sw

    def build_hero(self):
        hero = css_classes(Gtk.Box(spacing=28), "b1n-hero")
        left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        left.pack_start(label("INSTALAÇÃO COMPLETA", "b1n-kicker", "accent"), False, False, 0)
        n_apps = sum(1 for i in self.catalog["items"] if i["category"] not in ("aparencia", "sistema"))
        left.pack_start(label(f"Tema b1n dark + {n_apps} aplicativos", "b1n-hero-title"), False, False, 0)
        left.pack_start(label(
            "Atualiza o Debian, instala fontes, Flatpak e Flathub, os aplicativos do catálogo e "
            "aplica o tema e os perfis visuais. Tudo com uma única autorização de administrador.",
            "b1n-hero-text", wrap=True, chars=70), False, False, 0)
        btns = Gtk.Box(spacing=8)
        full = css_classes(Gtk.Button(label="Instalar tudo"), "suggested-action", "b1n-big")
        full.connect("clicked", lambda *_: self.full_install())
        only = css_classes(Gtk.Button(label="Somente o tema"), "b1n-big")
        only.connect("clicked", lambda *_: self.theme_only())
        btns.pack_start(full, False, False, 0)
        btns.pack_start(only, False, False, 0)
        left.pack_start(btns, False, False, 8)
        hero.pack_start(left, True, True, 0)

        right = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10), "b1n-hero-side")
        sw = Gtk.Box(spacing=0)
        for n in range(len(PALETTE)):
            s = css_classes(Gtk.Box(), "b1n-swatch", f"sw{n}")
            s.set_size_request(26, 26)
            sw.pack_start(s, False, False, 0)
        right.pack_start(sw, False, False, 0)
        apps = sum(1 for i in self.catalog["items"] if i["category"] not in ("aparencia", "sistema"))
        for k, v in (("itens", len(self.catalog["items"])), ("aplicativos", apps),
                     ("autorizações", 1), ("border-radius", 0)):
            row = Gtk.Box()
            row.pack_start(label(k, "b1n-mono-dim"), True, True, 0)
            row.pack_end(label(str(v), "b1n-stat"), False, False, 0)
            right.pack_start(row, False, False, 0)
        right.set_size_request(240, -1)
        hero.pack_end(right, False, False, 0)
        return hero

    def build_queuebar(self):
        self.qrev = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_UP)
        bar = css_classes(Gtk.Box(spacing=10), "b1n-queuebar")
        self.qlabel = label("", "b1n-queue-text")
        bar.pack_start(label("FILA", "b1n-kicker", "accent"), False, False, 0)
        bar.pack_start(self.qlabel, True, True, 0)
        clear = Gtk.Button(label="Limpar")
        clear.connect("clicked", lambda *_: self.clear_queue())
        self.apply_btn = css_classes(Gtk.Button(label="Aplicar"), "suggested-action")
        self.apply_btn.connect("clicked", lambda *_: self.confirm_apply())
        bar.pack_end(self.apply_btn, False, False, 0)
        bar.pack_end(clear, False, False, 0)
        self.qrev.add(bar)
        return self.qrev

    def build_progress(self):
        page = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14), "b1n-content")
        self.prog_kicker = label("APLICANDO ALTERAÇÕES", "b1n-kicker", "accent")
        self.prog_title = label("", "b1n-page-title")
        self.prog_bar = css_classes(Gtk.ProgressBar(), "b1n-progress")
        self.prog_sub = label("", "b1n-mono-dim")
        for w in (self.prog_kicker, self.prog_title, self.prog_bar, self.prog_sub):
            page.pack_start(w, False, False, 0)

        split = Gtk.Box(spacing=14)
        self.plan_list = css_classes(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "b1n-plan")
        psw = css_classes(Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER), "b1n-frame")
        psw.set_size_request(300, -1)
        psw.add(self.plan_list)
        split.pack_start(psw, False, False, 0)
        self.log_view = css_classes(Gtk.TextView(editable=False, cursor_visible=False,
                                                 wrap_mode=Gtk.WrapMode.WORD_CHAR), "b1n-log")
        self.log_view.set_monospace(True)
        buf = self.log_view.get_buffer()
        buf.create_tag("head", foreground="#e1ebf7")
        buf.create_tag("ok", foreground="#cef058")
        buf.create_tag("bad", foreground="#fa6d80")
        buf.create_tag("dim", foreground="#9ba7b5")
        self.log_end = buf.create_mark("end", buf.get_end_iter(), False)
        self.log_sw = css_classes(Gtk.ScrolledWindow(), "b1n-frame")
        self.log_sw.add(self.log_view)
        split.pack_start(self.log_sw, True, True, 0)
        page.pack_start(split, True, True, 0)

        foot = Gtk.Box(spacing=8)
        self.result_label = label("", "b1n-result")
        foot.pack_start(self.result_label, True, True, 0)
        self.cancel_btn = Gtk.Button(label="Interromper após a etapa atual")
        self.cancel_btn.connect("clicked", self.on_cancel)
        self.done_btn = css_classes(Gtk.Button(label="Voltar ao catálogo"), "suggested-action")
        self.done_btn.connect("clicked", lambda *_: self.show_browse())
        foot.pack_end(self.done_btn, False, False, 0)
        foot.pack_end(self.cancel_btn, False, False, 0)
        page.pack_start(foot, False, False, 0)
        return page

    # ------------------------------------------------------- navegação
    def on_nav(self, _lb, row):
        if row is not None and not self.running:
            self.page = row.page_id
            self.show_browse(keep_nav=True)

    def select_page(self, pid):
        row = self.nav_rows.get(pid) or self.nav_rows["home"]
        self.nav.select_row(row)
        self.page = row.page_id
        self.show_browse(keep_nav=True)

    def show_browse(self, keep_nav=False):
        if self.running:
            return
        self.stack.set_visible_child_name("browse")
        self.back_btn.hide()
        self.search.set_sensitive(True)
        self.nav.set_sensitive(True)
        titles = {"home": ("CATÁLOGO", "Tudo o que a Central instala"),
                  "installed": ("NESTE COMPUTADOR", "Instalados"),
                  "queue": ("PENDENTE", "Fila de alterações")}
        if self.page in self.cats:
            kicker, title = "CATEGORIA", self.cats[self.page]["name"]
        else:
            kicker, title = titles.get(self.page, titles["home"])
        if self.search_text:
            kicker, title = "BUSCA", f"Resultados para “{self.search_text}”"
        self.page_kicker.set_text(kicker)
        self.page_title.set_text(title)
        self.hero.set_visible(self.page == "home" and not self.search_text)
        self.flow.invalidate_filter()
        visible = sum(1 for c in self.cards.values() if self.flow_filter(c))
        self.empty.set_visible(visible == 0)

    def flow_filter(self, card):
        iid, item = card.item["id"], card.item
        if self.search_text:
            hay = " ".join((item["name"], item["summary"], item["method"], iid)).lower()
            return self.search_text.lower() in hay
        if self.page == "installed":
            return bool(self.status.get(iid))
        if self.page == "queue":
            return iid in self.queue
        if self.page in self.cats:
            return item["category"] == self.page
        return True

    def on_search(self, entry):
        self.search_text = entry.get_text().strip()
        self.show_browse()

    def show_detail(self, iid):
        item = self.items[iid]
        for ch in self.detail_box.get_children():
            self.detail_box.remove(ch)
        page = css_classes(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18), "b1n-content")
        top = Gtk.Box(spacing=20)
        top.pack_start(tile(item, "tile-big"), False, False, 0)
        col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        col.pack_start(label(self.cats[item["category"]]["name"].upper(), "b1n-kicker"), False, False, 0)
        col.pack_start(label(item["name"], "b1n-hero-title"), False, False, 0)
        col.pack_start(label(item["summary"], "b1n-hero-text", wrap=True), False, False, 0)
        badges = Gtk.Box(spacing=6)
        badges.pack_start(label(item["method"].upper(), "b1n-badge"), False, False, 0)
        st = label("", "b1n-badge")
        set_badge(st, self.status.get(iid), self.queue.get(iid))
        badges.pack_start(st, False, False, 0)
        col.pack_start(badges, False, False, 4)
        top.pack_start(col, True, True, 0)
        acts = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, valign=Gtk.Align.START)
        installed, op = self.status.get(iid), self.queue.get(iid)
        if op:
            b = Gtk.Button(label="Tirar da fila")
            b.connect("clicked", lambda *_: (self.queue.pop(iid, None), self.after_queue(iid)))
            acts.pack_start(b, False, False, 0)
        else:
            main_lbl = "Reaplicar" if installed else item.get("action", "Instalar")
            b = css_classes(Gtk.Button(label=main_lbl), "suggested-action", "b1n-big")
            b.connect("clicked", lambda *_: self.enqueue(iid, "install"))
            acts.pack_start(b, False, False, 0)
            if installed and item.get("removable"):
                r = css_classes(Gtk.Button(label="Remover"), "destructive-action", "b1n-big")
                r.connect("clicked", lambda *_: self.enqueue(iid, "remove"))
                acts.pack_start(r, False, False, 0)
        top.pack_end(acts, False, False, 0)
        page.pack_start(top, False, False, 0)
        page.pack_start(Gtk.Separator(), False, False, 0)
        page.pack_start(label(item["description"], "b1n-detail-text", wrap=True), False, False, 0)

        facts = css_classes(Gtk.Grid(column_spacing=24, row_spacing=6), "b1n-facts")
        src = item["check"]
        origin = (src.get("deb") or src.get("flatpak") or ", ".join(src.get("deb_all", []))
                  or ("tema " + src["theme"] if "theme" in src else "")
                  or " / ".join(_origin(s) for s in src.get("any", [])) or "—")
        reqs = ", ".join(self.items[r]["name"] for r in item.get("requires", [])) or "—"
        rows = [("identificador", iid), ("origem", origin), ("método", item["method"]),
                ("privilégios", "administrador (pkexec)" if item["kind"] == "root" else "usuário"),
                ("depende de", reqs), ("removível", "sim" if item.get("removable") else "não")]
        for r, (k, v) in enumerate(rows):
            facts.attach(label(k, "b1n-mono-dim"), 0, r, 1, 1)
            facts.attach(label(v, "b1n-mono", selectable=True), 1, r, 1, 1)
        page.pack_start(facts, False, False, 0)
        self.detail_box.pack_start(page, True, True, 0)
        self.detail_box.show_all()
        self.detail_id = iid
        self.stack.set_visible_child_name("detail")
        self.back_btn.show()

    # ------------------------------------------------------------- fila
    def toggle(self, iid):
        item = self.items[iid]
        if iid in self.queue:
            self.queue.pop(iid)
        elif self.status.get(iid) and item.get("removable"):
            self.queue[iid] = "remove"
        else:
            self.enqueue(iid, "install", refresh=False)
        self.after_queue(iid)

    def enqueue(self, iid, op, refresh=True):
        self.queue[iid] = op
        if op == "install":
            self._add_requirements(iid)
        if refresh:
            self.after_queue(iid)

    def _add_requirements(self, iid):
        for r in self.items[iid].get("requires", []):
            if not self.status.get(r) and self.queue.get(r) != "install":
                self.queue[r] = "install"
                self._add_requirements(r)

    def after_queue(self, iid=None):
        for c in self.cards.values():
            c.refresh()
        self.update_queuebar()
        if self.stack.get_visible_child_name() == "detail" and iid:
            self.show_detail(self.detail_id)
        elif self.page == "queue":
            self.show_browse()

    def clear_queue(self):
        self.queue.clear()
        self.after_queue()

    def update_queuebar(self):
        n_in = sum(1 for v in self.queue.values() if v == "install")
        n_rm = len(self.queue) - n_in
        parts = []
        if n_in:
            parts.append(f"{n_in} para instalar")
        if n_rm:
            parts.append(f"{n_rm} para remover")
        names = ", ".join(self.items[i]["name"] for i in self.queue)
        self.qlabel.set_text(" · ".join(parts) + (f"    {names}" if names else ""))
        self.qlabel.set_ellipsize(Pango.EllipsizeMode.END)
        self.apply_btn.set_label(f"Aplicar ({len(self.queue)})")
        self.qrev.set_reveal_child(bool(self.queue) and not self.running)
        installed = sum(1 for v in self.status.values() if v)
        self.nav_counts["installed"].set_text(str(installed))
        self.nav_counts["queue"].set_text(str(len(self.queue)) if self.queue else "")
        for cid in self.cats:
            total = sum(1 for i in self.catalog["items"] if i["category"] == cid)
            self.nav_counts[cid].set_text(str(total))

    def full_install(self):
        self.queue.clear()
        for iid, item in self.items.items():
            # apps já presentes ficam de fora; tema, perfis e atualização sempre rodam.
            # Versões Electron (optional) só entram escolhidas uma a uma.
            if item.get("optional"):
                continue
            if iid in ("system", "theme", "profiles") or not self.status.get(iid):
                if iid == "login" and not any(shutil.which(g) or os.path.exists("/usr/sbin/" + g)
                                              for g in ("gdm3", "lightdm")):
                    continue
                self.queue[iid] = "install"
        self.after_queue()
        self.confirm_apply(full=True)

    def theme_only(self):
        self.enqueue("theme", "install")
        self.enqueue("profiles", "install")
        self.confirm_apply()

    def refresh_status(self):
        for iid, item in self.items.items():
            self.status[iid] = check(item["check"])
        if hasattr(self, "cards"):
            for c in self.cards.values():
                c.refresh()

    # ---------------------------------------------------------- aplicar
    def confirm_apply(self, full=False):
        if not self.queue or self.running:
            return
        plan = Plan(self.catalog, self.queue, self.status, self.user)
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True,
                                message_type=Gtk.MessageType.QUESTION,
                                buttons=Gtk.ButtonsType.NONE,
                                text="Instalação completa" if full else "Aplicar alterações")
        lines = [f"{'−' if u.key.startswith('rm:') else '+'} {u.label}" for u in plan.units]
        sec = "\n".join(lines)
        if plan.needs_root:
            sec += "\n\nA senha de administrador será pedida uma vez."
        dlg.format_secondary_text(sec)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = dlg.add_button("Aplicar", Gtk.ResponseType.OK)
        ok.get_style_context().add_class("suggested-action")
        resp = dlg.run()
        dlg.destroy()
        if resp == Gtk.ResponseType.OK:
            self.start(plan)

    def start(self, plan):
        if plan.needs_root and not self.args.dry_run and not shutil.which("pkexec"):
            self.error("pkexec não encontrado",
                       "Instale o pacote pkexec (ou policykit-1) ou use o modo terminal: "
                       "b1n-dark-installer --full")
            return
        self.running, self.cancel_req, self.plan = True, False, plan
        self.qrev.set_reveal_child(False)
        self.nav.set_sensitive(False)
        self.search.set_sensitive(False)
        self.back_btn.hide()
        for ch in self.plan_list.get_children():
            self.plan_list.remove(ch)
        for u in plan.units:
            row = Gtk.Box(spacing=10)
            u.mark = label("○", "b1n-plan-mark", xalign=0.5)
            row.pack_start(u.mark, False, False, 0)
            row.pack_start(label(u.label, wrap=True), True, True, 0)
            lr = css_classes(Gtk.ListBoxRow(), "b1n-plan-row")
            lr.add(row)
            u.row = lr
            self.plan_list.add(lr)
        self.plan_list.show_all()
        self.log_view.get_buffer().set_text("")
        self.result_label.set_text("")
        css_classes(self.result_label)
        self.prog_bar.set_fraction(0)
        self.prog_bar.get_style_context().remove_class("bad")
        self.prog_title.set_text("Preparando…")
        self.prog_kicker.set_text("APLICANDO ALTERAÇÕES")
        self.done_btn.hide()
        self.cancel_btn.set_sensitive(True)
        self.cancel_btn.show()
        self.stack.set_visible_child_name("progress")
        self.logfile = None
        try:
            os.makedirs(STATE_DIR, exist_ok=True)
            self.logfile = open(os.path.join(STATE_DIR, "installer.log"), "w", encoding="utf-8")
        except OSError:
            pass
        threading.Thread(target=self.worker, daemon=True).start()

    def on_cancel(self, *_):
        self.cancel_req = True
        self.cancel_btn.set_sensitive(False)
        self.ui(self.append, "— interrupção pedida: parando após a etapa atual —", "bad")

    def ui(self, fn, *a):
        GLib.idle_add(lambda: (fn(*a), False)[1])

    # roda em thread
    def worker(self):
        failures, denied = 0, False
        for argv, units, elevated in self.plan.commands:
            if self.cancel_req:
                for u in units:
                    self.ui(self.set_unit, u, "skip")
                continue
            self.ui(self.set_unit, units[0], "run")
            if self.args.dry_run:
                rc = self.simulate(argv, units, elevated)
            else:
                cmd = (["pkexec", "/bin/bash"] + argv[1:]) if elevated else argv
                rc = self.execute(cmd, units)
            if elevated and rc in (126, 127):
                denied = True
                self.cancel_req = True  # sem a parte de sistema, não segue com o resto
            for u in units:
                if u.state in ("pending", "run"):
                    self.ui(self.set_unit, u, "ok" if rc == 0 else ("skip" if denied else "fail"))
            if rc != 0:
                failures += 1
                if denied:
                    self.ui(self.append, "autorização negada ou cancelada (pkexec)", "bad")
        self.ui(self.finish, failures, denied)

    def execute(self, cmd, units):
        self.ui(self.append, "$ " + " ".join(cmd), "dim")
        env = dict(os.environ, NO_COLOR="1", TERM="dumb")
        try:
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 stdin=subprocess.DEVNULL, env=env)
        except OSError as e:
            self.ui(self.append, f"falha ao executar: {e}", "bad")
            return 1
        self.current = p
        out = io.TextIOWrapper(p.stdout, encoding="utf-8", errors="replace", newline="")
        for line in out:
            # linhas terminadas só em \r são progresso redesenhado (dpkg: "Lendo banco de dados ... 5%")
            if line.endswith("\r"):
                continue
            self.ui(self.handle_line, line.rstrip("\r\n"), units)
        return p.wait()

    def simulate(self, argv, units, elevated):
        self.ui(self.append, "$ " + ("pkexec " if elevated else "") + " ".join(argv)
                + "   [simulação]", "dim")
        for u in units:
            kind, _, iid = u.key.partition(":")
            head = f":: {'Removendo' if kind == 'rm' else 'Etapa'}: {iid}"
            for line in (head, f"  … {u.label}", f"  ✓ {u.label} concluído"):
                self.ui(self.handle_line, line, units)
                time.sleep(0.12)
        return 0

    # ----------------------------------------------- UI (thread principal)
    def handle_line(self, line, units):
        line = ANSI.sub("", line)
        if self.logfile:
            self.logfile.write(line + "\n")
        m = re.match(r"^(?:\[b1n\]\s*)?::\s*(Etapa|Removendo):\s*(\S+)", line)
        if m:
            key = ("rm:" if m.group(1) == "Removendo" else "step:") + m.group(2)
            for u in units:
                if u.state == "run" and u.key != key:
                    self.set_unit(u, "ok")
                if u.key == key:
                    self.set_unit(u, "run")
        m2 = re.search(r"etapa '(\S+)' falhou", line)
        if m2:
            for u in units:
                if u.key == "step:" + m2.group(1):
                    self.set_unit(u, "fail")
        tag = None
        s = line.strip()
        if s.startswith("::"):
            tag = "head"
        elif s.startswith("✓"):
            tag = "ok"
        elif "FALHOU" in s or s.startswith(("!", "✗")) or "erro" in s.lower():
            tag = "bad"
        self.append(line, tag)

    def append(self, text, tag=None):
        buf = self.log_view.get_buffer()
        it = buf.get_end_iter()
        if tag:
            buf.insert_with_tags_by_name(it, text + "\n", tag)
        else:
            buf.insert(it, text + "\n")
        self.log_view.scroll_mark_onscreen(self.log_end)

    def set_unit(self, u, state):
        if u.state in ("fail",) and state == "ok":
            return
        u.state = state
        marks = {"pending": "○", "run": "▸", "ok": "✓", "fail": "✕", "skip": "–"}
        u.mark.set_text(marks[state])
        ctx = u.row.get_style_context()
        for c in ("run", "ok", "fail", "skip"):
            ctx.remove_class(c)
        if state != "pending":
            ctx.add_class(state)
        done = sum(1 for x in self.plan.units if x.state in ("ok", "fail", "skip"))
        total = len(self.plan.units)
        self.prog_bar.set_fraction(done / total if total else 1)
        if state == "run":
            self.prog_title.set_text(u.label)
        self.prog_sub.set_text(f"etapa {min(done + 1, total)} de {total}")

    def finish(self, failures, denied):
        self.running = False
        if self.logfile:
            self.logfile.close()
        self.refresh_status()
        self.cancel_btn.hide()
        self.done_btn.show()
        self.nav.set_sensitive(True)
        self.prog_bar.set_fraction(1)
        bctx = self.prog_bar.get_style_context()
        ctx = self.result_label.get_style_context()
        for c in ("ok", "bad"):
            ctx.remove_class(c)
        failed = [u.label for u in self.plan.units if u.state == "fail"]
        if denied:
            msg, cls = "Autorização negada: nada foi alterado no sistema.", "bad"
        elif failures or failed:
            msg = "Concluído com falhas: " + (", ".join(failed) or "veja o log")
            cls = "bad"
        else:
            msg, cls = "Tudo pronto. Faça logout/login para os apps já abertos, " \
                       "o grupo wireshark e o Flatpak.", "ok"
        self.prog_kicker.set_text("CONCLUÍDO" if cls == "ok" else "ATENÇÃO")
        self.prog_title.set_text("Alterações aplicadas" if cls == "ok" else "Revise o log")
        self.prog_sub.set_text(f"log salvo em {os.path.join(STATE_DIR, 'installer.log')}")
        self.result_label.set_text(msg)
        ctx.add_class(cls)
        (bctx.add_class if cls == "bad" else bctx.remove_class)("bad")
        self.queue = {k: v for k, v in self.queue.items()
                      if any(u.key.endswith(":" + k) and u.state == "fail" for u in self.plan.units)}
        self.after_queue()
        self.qrev.set_reveal_child(False)

    def error(self, title, text):
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True,
                                message_type=Gtk.MessageType.ERROR,
                                buttons=Gtk.ButtonsType.CLOSE, text=title)
        dlg.format_secondary_text(text)
        dlg.run()
        dlg.destroy()


def main():
    ap = argparse.ArgumentParser(description="b1n dark — Central de Instalação")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--page")
    ap.add_argument("--detail")
    ap.add_argument("--queue")
    ap.add_argument("--autorun", action="store_true", help=argparse.SUPPRESS)
    args = ap.parse_args()
    if os.geteuid() == 0 and not os.environ.get("B1N_INSTALLER_ALLOW_ROOT"):
        sys.exit("Abra a Central como seu usuário: a senha de administrador é pedida quando preciso.")
    app = Installer(args)
    sys.exit(app.run([sys.argv[0]]))


if __name__ == "__main__":
    main()
