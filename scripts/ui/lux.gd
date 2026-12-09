class_name LUX
## Losso-i Ludus menü bileşenleri: koyu taş zemin, bronz çerçeve, kızıl vurgulu, okçuklu
## menü düğmesi; sekmeler, portre kartları, nitelik çubukları, simge düğmeleri.

const RED := Color(0.56, 0.1, 0.06)
const RED_HI := Color(0.74, 0.17, 0.09)
const GOLD := Color(0.95, 0.78, 0.42)
const BRONZE := Color(0.6, 0.44, 0.24)
const DARK := Color(0.07, 0.05, 0.04, 0.84)
const TEXT := Color(0.96, 0.91, 0.82)
const DIM := Color(0.72, 0.66, 0.58)


static func panel_box(pad: int = 18, alpha: float = 0.86) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.045, 0.035, alpha)
	s.border_color = Color(0.46, 0.34, 0.2, 0.9)
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 10
	return s


static func panel(pad: int = 18, alpha: float = 0.86) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_box(pad, alpha))
	return p


## Başlık + altın ince çizgi.
static func heading(text: String, size: int = 24) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var l := UIK.label(text, size, GOLD)
	l.add_theme_font_override("font", UIK.body_font())
	v.add_child(l)
	var line := ColorRect.new()
	line.color = Color(0.6, 0.45, 0.25, 0.6)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	return v


static func big_button(text: String, cb: Callable, w: float = 260, h: float = 64, size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UIK.body_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(1, 0.94, 0.84))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.36, 0.2, 0.1), "hover": Color(0.46, 0.27, 0.13), "pressed": Color(0.28, 0.15, 0.07), "disabled": Color(0.2, 0.16, 0.13)}[st]
		s.border_color = GOLD if st != "disabled" else Color(0.4, 0.34, 0.28)
		s.set_border_width_all(2)
		s.set_corner_radius_all(3)
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 6
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func small_button(text: String, cb: Callable, w: float = 0, h: float = 46, size: int = 19) -> Button:
	var b := big_button(text, cb, w, h, size)
	return b


## Kare simge düğmesi (sağ üst: ödüller, ayarlar, çıkış).
static func icon_button(icon_name: String, cb: Callable, sz: float = 58.0, badge: bool = false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(sz, sz)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.09, 0.07, 0.06, 0.82), "hover": Color(0.2, 0.13, 0.08, 0.9), "pressed": Color(0.3, 0.1, 0.06, 0.9)}[st]
		s.border_color = Color(0.5, 0.38, 0.22)
		s.set_border_width_all(2)
		s.set_corner_radius_all(4)
		b.add_theme_stylebox_override(st, s)
	var ic := UIK.icon_rect(icon_name, sz * 0.6, Color(0.93, 0.88, 0.8))
	ic.custom_minimum_size = Vector2.ZERO
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = sz * 0.2
	ic.offset_top = sz * 0.2
	ic.offset_right = -sz * 0.2
	ic.offset_bottom = -sz * 0.2
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	if badge:
		var dot := Panel.new()
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color(0.86, 0.16, 0.08)
		ds.set_corner_radius_all(8)
		ds.border_color = Color(1, 0.85, 0.5)
		ds.set_border_width_all(2)
		dot.add_theme_stylebox_override("panel", ds)
		dot.size = Vector2(16, 16)
		dot.position = Vector2(sz - 14, -4)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
	b.pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## Denarius göstergesi (sikke + miktar).
static func wallet_chip() -> Dictionary:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UIK.icon_rect("coin", 30, Color(1, 0.84, 0.4)))
	var l := UIK.label("0", 26, Color(1, 0.94, 0.82))
	l.add_theme_font_override("font", UIK.body_font())
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(l)
	return {"box": h, "label": l}


static func fmt_money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ------------------------------------------------------------------ ana menü düğmesi
## Sol sütundaki menü öğesi. Seçili/üzerindeyken kızıl zemin ve sağda ok ucu.
class NavItem extends Button:
	var caption := ""
	var icon_tex: Texture2D
	var primary := false
	var hot := false

	func _init(text_: String, icon_name: String, primary_: bool = false) -> void:
		caption = text_
		icon_tex = UIK.icon(icon_name)
		primary = primary_
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(340, 50)
		mouse_entered.connect(func():
			hot = true
			queue_redraw())
		mouse_exited.connect(func():
			hot = false
			queue_redraw())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lit := primary or hot or button_pressed
		var tip := h * 0.42 if lit else 0.0
		var body_w := w - 34.0 if not lit else w - 6.0
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(body_w - tip, 0), Vector2(body_w, h * 0.5), Vector2(body_w - tip, h), Vector2(0, h)])
		var c0: Color
		var c1: Color
		if lit:
			c0 = Color(0.34, 0.05, 0.03, 0.95)
			c1 = (LUX.RED_HI if is_pressed() else LUX.RED).lerp(Color(0.8, 0.22, 0.1), 0.15 if hot else 0.0)
		else:
			c0 = Color(0.06, 0.045, 0.035, 0.82)
			c1 = Color(0.11, 0.08, 0.06, 0.78)
		draw_polygon(pts, PackedColorArray([c0, c1, c1, c1, c0]))
		var border := LUX.GOLD if lit else Color(0.42, 0.31, 0.18, 0.9)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, border, 2.0 if lit else 1.5, true)
		if lit:
			draw_line(Vector2(3, 3), Vector2(body_w - tip - 3, 3), Color(1, 0.8, 0.5, 0.35), 1.0)
		var isz := h - 18.0
		if icon_tex:
			draw_texture_rect(icon_tex, Rect2(Vector2(22, 9), Vector2(isz, isz)), false, Color(0.95, 0.9, 0.82) if lit else Color(0.86, 0.8, 0.72))
		var font := UIK.body_font()
		var fs := 23
		var txt := I18n.t(caption)
		var ty := h * 0.5 + font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.35
		draw_string(font, Vector2(22 + isz + 26, ty) + Vector2(1, 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(22 + isz + 26, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.86) if lit else LUX.TEXT)


# ------------------------------------------------------------------ üst sekme
class TabItem extends Button:
	var caption := ""
	var active := false

	func _init(text_: String, active_: bool) -> void:
		caption = text_
		active = active_
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(150, 60)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))

	func _draw() -> void:
		var font := UIK.body_font()
		var fs := 22
		var txt := I18n.t(caption)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (size.x - tw) * 0.5
		var y := size.y * 0.5 + font.get_ascent(fs) * 0.4
		var hov := is_hovered()
		if active:
			var g := PackedVector2Array([Vector2(x - 14, size.y - 3), Vector2(x + tw + 14, size.y - 3), Vector2(x + tw * 0.5, size.y - 16)])
			draw_rect(Rect2(x - 10, size.y - 3, tw + 20, 3), Color(0.85, 0.25, 0.1))
			draw_colored_polygon(g, Color(0.85, 0.25, 0.1, 0.25))
		draw_string(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.96, 0.88) if active else (LUX.GOLD if hov else LUX.DIM))


# ------------------------------------------------------------------ portre kartı
class PortraitCard extends Button:
	var caption := ""
	var tex: Texture2D
	var selected := false
	var locked := ""

	func _init(text_: String, tex_: Texture2D, sel: bool, locked_: String = "") -> void:
		caption = text_
		tex = tex_
		selected = sel
		locked = locked_
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(150, 104)
		pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.06, 0.05, 0.92))
		if tex:
			var ts := tex.get_size()
			# kapla: en-boy oranını koruyarak kırp
			var k := maxf(size.x / ts.x, size.y / ts.y)
			var src := Rect2((ts - size / k) * Vector2(0.5, 0.25), size / k)
			draw_texture_rect_region(tex, r.grow(-3), src, Color(0.45, 0.42, 0.4) if locked != "" else Color.WHITE)
		# alt yazı şeridi
		draw_rect(Rect2(3, size.y - 30, size.x - 6, 27), Color(0, 0, 0, 0.62))
		var font := UIK.body_font()
		var txt := I18n.t(caption)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string(font, Vector2((size.x - tw) * 0.5, size.y - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.95, 0.86) if locked == "" else LUX.DIM)
		if locked != "":
			var lk := UIK.icon("ico_lock")
			if lk:
				draw_texture_rect(lk, Rect2(size.x - 30, 8, 22, 22), false, Color(1, 0.85, 0.6, 0.9))
		if selected:
			draw_rect(r.grow(-1), Color(0.86, 0.2, 0.1), false, 3.0)
			draw_rect(r.grow(-4), Color(1, 0.7, 0.4, 0.35), false, 1.0)
		else:
			draw_rect(r.grow(-1), Color(0.45, 0.33, 0.2, 0.9), false, 1.5)


# ------------------------------------------------------------------ nitelik çubuğu
class StatBar extends Control:
	var value := 0.5
	var delta_v := 0.0 # önizlemede fark (yeşil/kırmızı)

	func _init(v: float, w: float = 220.0) -> void:
		value = clampf(v, 0.0, 1.0)
		custom_minimum_size = Vector2(w, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(0, 2), Vector2(size.x, size.y - 4))
		draw_rect(r, Color(0.03, 0.02, 0.02, 0.9))
		var fw := r.size.x * value
		if fw > 1.0:
			var pts := PackedVector2Array([r.position, r.position + Vector2(fw, 0), r.position + Vector2(fw, r.size.y), r.position + Vector2(0, r.size.y)])
			var a := Color(0.55, 0.08, 0.05)
			var b := Color(0.85, 0.45, 0.16).lerp(Color(0.95, 0.7, 0.3), value * 0.5)
			draw_polygon(pts, PackedColorArray([a, b, b, a]))
			draw_line(r.position + Vector2(0, 1), r.position + Vector2(fw, 1), Color(1, 0.8, 0.5, 0.35), 1.0)
		draw_rect(r, Color(0.35, 0.26, 0.16), false, 1.0)


## Nitelik satırı: simge, ad, çubuk.
static func stat_row(icon_name: String, title: String, v: float, value_text: String = "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UIK.icon_rect(icon_name, 26, Color(0.92, 0.86, 0.78)))
	var l := UIK.label(title, 19, TEXT)
	l.custom_minimum_size.x = 92
	h.add_child(l)
	var bar := StatBar.new(v, 170)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	if value_text != "":
		var vl := UIK.label(value_text, 17, DIM)
		vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		vl.custom_minimum_size.x = 44
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(vl)
	return h


## Donanım yuvası: koyu kare çerçevede simge; altında küçük ad.
static func slot_tile(icon_name: String, caption: String, sz: float = 74.0, tint: Color = Color(0.92, 0.86, 0.78)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.08, 0.06, 0.95)
	s.border_color = Color(0.5, 0.38, 0.22)
	s.set_border_width_all(1)
	s.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(sz, sz)
	p.tooltip_text = caption
	var ic := UIK.icon_rect(icon_name, sz - 14, tint)
	p.add_child(ic)
	return p
