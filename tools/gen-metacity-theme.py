#!/usr/bin/env python3
# Gera themes/b1n-dark/metacity-1/metacity-theme-3.xml (moldura Muffin/Metacity).
# Uso: python3 tools/gen-metacity-theme.py themes/b1n-dark/metacity-1/metacity-theme-3.xml
import sys
C = dict(bg_f="#181d22", bg_u="#121619", line="#2a323a", border_f="#3a4550", border_u="#2a323a",
         title_f="#d5dbe0", title_u="#8b97a2", glyph_f="#c4ccd3", glyph_u="#5c6873", glyph_h="#ffffff",
         hover="#252d34", press="#2a323a", red="#d0505a", red_p="#a8434b", amber="#e0a23a")
o = []
w = o.append
w('<?xml version="1.0" encoding="UTF-8"?>')
w('<!--\n  b1n dark — tema de janelas para Muffin/Metacity (formato 3).\n'
  '  Cantos retos, borda de 1px (#2a323a), barra de título grafite/azul-petróleo,\n'
  '  botões lineares finos: minimizar (—), maximizar (□), fechar (×).\n'
  '  Ordem recomendada: menu:minimize,maximize,close\n-->')
w('<metacity_theme>')
w('''  <info>
    <name>b1n dark</name>
    <author>b1n</author>
    <copyright>MIT</copyright>
    <date>2026</date>
    <description>Tema técnico escuro com cantos retos</description>
  </info>
''')
geom_common = '''    <distance name="left_titlebar_edge" value="10"/>
    <distance name="right_titlebar_edge" value="4"/>
    <distance name="title_vertical_pad" value="10"/>
    <aspect_ratio name="button" value="1.2"/>
    <border name="title_border" left="2" right="8" top="4" bottom="4"/>
    <border name="button_border" left="1" right="1" top="5" bottom="5"/>'''
rnd = 'rounded_top_left="false" rounded_top_right="false" rounded_bottom_left="false" rounded_bottom_right="false"'
w(f'''  <!-- ===================== Geometria ===================== -->
  <frame_geometry name="normal" title_scale="medium" {rnd}>
    <distance name="left_width" value="1"/>
    <distance name="right_width" value="1"/>
    <distance name="bottom_height" value="1"/>
{geom_common}
  </frame_geometry>

  <frame_geometry name="maximized" parent="normal" title_scale="medium" {rnd}>
    <distance name="left_width" value="0"/>
    <distance name="right_width" value="0"/>
    <distance name="bottom_height" value="0"/>
    <distance name="left_titlebar_edge" value="10"/>
    <distance name="right_titlebar_edge" value="2"/>
  </frame_geometry>

  <frame_geometry name="small" parent="normal" title_scale="small" {rnd}>
    <distance name="title_vertical_pad" value="6"/>
    <border name="title_border" left="2" right="6" top="2" bottom="2"/>
    <border name="button_border" left="1" right="1" top="3" bottom="3"/>
  </frame_geometry>

  <frame_geometry name="border" has_title="false" {rnd}>
    <distance name="left_width" value="1"/>
    <distance name="right_width" value="1"/>
    <distance name="bottom_height" value="1"/>
    <distance name="left_titlebar_edge" value="0"/>
    <distance name="right_titlebar_edge" value="0"/>
    <distance name="title_vertical_pad" value="1"/>
    <aspect_ratio name="button" value="1.0"/>
    <border name="title_border" left="0" right="0" top="0" bottom="0"/>
    <border name="button_border" left="0" right="0" top="0" bottom="0"/>
  </frame_geometry>
''')
w('  <!-- ===================== Fundos e bordas ===================== -->')
for k, bg, br in (("f", C["bg_f"], C["border_f"]), ("u", C["bg_u"], C["border_u"])):
    w(f'''  <draw_ops name="bg_{k}">
    <rectangle color="{bg}" x="0" y="0" width="width" height="height" filled="true"/>
  </draw_ops>
  <draw_ops name="titlebar_{k}">
    <rectangle color="{bg}" x="0" y="0" width="width" height="height" filled="true"/>
    <line color="{C['line']}" x1="0" y1="height-1" x2="width" y2="height-1"/>
  </draw_ops>
  <draw_ops name="outline_{k}">
    <rectangle color="{br}" x="0" y="0" width="width-1" height="height-1" filled="false"/>
  </draw_ops>''')
w(f'''  <draw_ops name="outline_max">
    <line color="{C['line']}" x1="0" y1="height-1" x2="width" y2="height-1"/>
  </draw_ops>
  <draw_ops name="title_f">
    <title color="{C['title_f']}" x="0" y="(height - title_height) / 2 `max` 0"/>
  </draw_ops>
  <draw_ops name="title_u">
    <title color="{C['title_u']}" x="0" y="(height - title_height) / 2 `max` 0"/>
  </draw_ops>
''')
w('  <!-- ===================== Glifos (traço 1px) ===================== -->')
glyphs = {
 "min": lambda c: [f'<line color="{c}" x1="width/2-5" y1="height/2+3" x2="width/2+4" y2="height/2+3"/>'],
 "max": lambda c: [f'<rectangle color="{c}" x="width/2-5" y="height/2-5" width="9" height="9" filled="false"/>'],
 "restore": lambda c: [f'<rectangle color="{c}" x="width/2-5" y="height/2-3" width="7" height="7" filled="false"/>',
                       f'<line color="{c}" x1="width/2-3" y1="height/2-5" x2="width/2+4" y2="height/2-5"/>',
                       f'<line color="{c}" x1="width/2+4" y1="height/2-5" x2="width/2+4" y2="height/2+2"/>'],
 "close": lambda c: [f'<line color="{c}" x1="width/2-4" y1="height/2-4" x2="width/2+4" y2="height/2+4"/>',
                     f'<line color="{c}" x1="width/2+4" y1="height/2-4" x2="width/2-4" y2="height/2+4"/>'],
}
for g, fn in glyphs.items():
    for k in ("f", "u", "h"):
        w(f'  <draw_ops name="g_{g}_{k}">')
        for l in fn(C["glyph_" + k]): w("    " + l)
        w('  </draw_ops>')
w(f'''  <draw_ops name="g_menu">
    <icon x="(width - mini_icon_width) / 2" y="(height - mini_icon_height) / 2" width="mini_icon_width" height="mini_icon_height"/>
  </draw_ops>

  <!-- ===================== Fundos de botão ===================== -->
  <draw_ops name="btn_hover">
    <rectangle color="{C['hover']}" x="0" y="0" width="width-1" height="height-1" filled="true"/>
    <rectangle color="{C['border_f']}" x="0" y="0" width="width-1" height="height-1" filled="false"/>
  </draw_ops>
  <draw_ops name="btn_press">
    <rectangle color="{C['press']}" x="0" y="0" width="width-1" height="height-1" filled="true"/>
    <line color="{C['amber']}" x1="0" y1="height-1" x2="width-1" y2="height-1"/>
  </draw_ops>
  <draw_ops name="btn_close_hover">
    <rectangle color="{C['red']}" x="0" y="0" width="width-1" height="height-1" filled="true"/>
  </draw_ops>
  <draw_ops name="btn_close_press">
    <rectangle color="{C['red_p']}" x="0" y="0" width="width-1" height="height-1" filled="true"/>
  </draw_ops>
''')
# composite button ops
w('  <!-- ===================== Botões compostos ===================== -->')
for g in ("min", "max", "restore", "close"):
    hov = "btn_close_hover" if g == "close" else "btn_hover"
    prs = "btn_close_press" if g == "close" else "btn_press"
    w(f'''  <draw_ops name="b_{g}_f_normal"><include name="g_{g}_f"/></draw_ops>
  <draw_ops name="b_{g}_u_normal"><include name="g_{g}_u"/></draw_ops>
  <draw_ops name="b_{g}_prelight"><include name="{hov}"/><include name="g_{g}_h"/></draw_ops>
  <draw_ops name="b_{g}_pressed"><include name="{prs}"/><include name="g_{g}_h"/></draw_ops>''')
w(f'''  <draw_ops name="b_menu_normal"><include name="g_menu"/></draw_ops>
  <draw_ops name="b_menu_prelight"><include name="btn_hover"/><include name="g_menu"/></draw_ops>
  <draw_ops name="b_menu_pressed"><include name="btn_press"/><include name="g_menu"/></draw_ops>
  <draw_ops name="nothing"/>
''')
w('  <!-- ===================== Estilos de moldura ===================== -->')
def style(name, geom, k, maxed, outline, buttons=True):
    w(f'  <frame_style name="{name}" geometry="{geom}">')
    w(f'    <piece position="entire_background" draw_ops="bg_{k}"/>')
    w(f'    <piece position="titlebar" draw_ops="titlebar_{k}"/>')
    w(f'    <piece position="title" draw_ops="title_{k}"/>')
    w(f'    <piece position="overlay" draw_ops="{outline}"/>')
    funcs = [("close", "close"), ("maximize", "restore" if maxed else "max"), ("minimize", "min")]
    for fn, g in funcs:
        if buttons:
            w(f'    <button function="{fn}" state="normal" draw_ops="b_{g}_{k}_normal"/>')
            w(f'    <button function="{fn}" state="prelight" draw_ops="b_{g}_prelight"/>')
            w(f'    <button function="{fn}" state="pressed" draw_ops="b_{g}_pressed"/>')
        else:
            for st in ("normal", "prelight", "pressed"):
                w(f'    <button function="{fn}" state="{st}" draw_ops="nothing"/>')
    for st in ("normal", "prelight", "pressed"):
        w(f'    <button function="menu" state="{st}" draw_ops="{"b_menu_"+st if buttons else "nothing"}"/>')
    for fn in ("shade","above","stick","unshade","unabove","unstick"):
        for st in ("normal","prelight","pressed"):
            w(f'    <button function="{fn}" state="{st}" draw_ops="nothing"/>')
    w('  </frame_style>')
for k in ("f", "u"):
    style(f"normal_{k}", "normal", k, False, f"outline_{k}")
    style(f"max_{k}", "maximized", k, True, "outline_max")
    style(f"small_{k}", "small", k, False, f"outline_{k}")
for k in ("f", "u"):
    w(f'''  <frame_style name="border_{k}" geometry="border">
    <piece position="entire_background" draw_ops="bg_{k}"/>
    <piece position="overlay" draw_ops="outline_{k}"/>
    <button function="close" state="normal" draw_ops="nothing"/>
    <button function="close" state="prelight" draw_ops="nothing"/>
    <button function="close" state="pressed" draw_ops="nothing"/>
    <button function="maximize" state="normal" draw_ops="nothing"/>
    <button function="maximize" state="prelight" draw_ops="nothing"/>
    <button function="maximize" state="pressed" draw_ops="nothing"/>
    <button function="minimize" state="normal" draw_ops="nothing"/>
    <button function="minimize" state="prelight" draw_ops="nothing"/>
    <button function="minimize" state="pressed" draw_ops="nothing"/>
    <button function="menu" state="normal" draw_ops="nothing"/>
    <button function="menu" state="prelight" draw_ops="nothing"/>
    <button function="menu" state="pressed" draw_ops="nothing"/>''')
    for fn in ("shade","above","stick","unshade","unabove","unstick"):
        for st in ("normal","prelight","pressed"):
            w(f'    <button function="{fn}" state="{st}" draw_ops="nothing"/>')
    w('  </frame_style>')
w('')
def style_set(name, base):
    w(f'  <frame_style_set name="{name}">')
    for focus, k in (("yes", "f"), ("no", "u")):
        for rs in ("both", "vertical", "horizontal", "none"):
            w(f'    <frame focus="{focus}" state="normal" resize="{rs}" style="{base[0]}_{k}"/>')
        w(f'    <frame focus="{focus}" state="maximized" style="{base[1]}_{k}"/>')
        w(f'    <frame focus="{focus}" state="shaded" style="{base[0]}_{k}"/>')
        w(f'    <frame focus="{focus}" state="maximized_and_shaded" style="{base[1]}_{k}"/>')
    w('  </frame_style_set>')
style_set("normal_set", ("normal", "max"))
style_set("small_set", ("small", "small"))
style_set("border_set", ("border", "border"))
w('''
  <window type="normal" style_set="normal_set"/>
  <window type="dialog" style_set="normal_set"/>
  <window type="modal_dialog" style_set="normal_set"/>
  <window type="menu" style_set="small_set"/>
  <window type="utility" style_set="small_set"/>
  <window type="border" style_set="border_set"/>
</metacity_theme>''')
open(sys.argv[1], "w").write("\n".join(o) + "\n")
