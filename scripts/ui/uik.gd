class_name UIK
## Arayüz yardımcıları: Roma temalı tema (koyu bronz/kızıl), yazı tipleri, hazır bileşenler.

const C_BG := Color(0.07, 0.05, 0.04, 0.9)
const C_BG2 := Color(0.13, 0.09, 0.07, 0.95)
const C_BRONZE := Color(0.78, 0.58, 0.3)
const C_GOLD := Color(1.0, 0.84, 0.45)
const C_TEXT := Color(0.96, 0.91, 0.82)
const C_DIM := Color(0.72, 0.66, 0.58)
const C_RED := Color(0.62, 0.12, 0.08)
const C_GREEN := Color(0.45, 0.85, 0.45)

static var _theme: Theme
static var _title_font: Font
static var _body_font: Font
static var _icons := {}

static func _font(primary: String, ext: String) -> Font:
	var f: FontFile = load(primary)
	if f == null:
		return ThemeDB.fallback_font
	var fe: FontFile = load(ext)
	if fe:
		f.fallbacks = [fe]
	return f

static func title_font() -> Font:
	if _title_font == null:
		_title_font = _font("res://assets/fonts/cinzel_700.woff2", "res://assets/fonts/cinzel_700_ext.woff2")
	return _title_font

static func body_font() -> Font:
	if _body_font == null:
		_body_font = _font("res://assets/fonts/marcellus.woff2", "res://assets/fonts/marcellus_ext.woff2")
	return _body_font

static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var path := "res://assets/ui/%s.png" % name
		_icons[name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[name]

## Pişirilmiş karakter portresi (tools/bake_portraits.gd); yoksa null.
static func portrait(key: String) -> Texture2D:
	if key == "":
		return null
	var k := "portrait/" + key
	if not _icons.has(k):
		var path := "res://assets/textures/portraits/%s.png" % key
		_icons[k] = load(path) if ResourceLoader.exists(path) else null
	return _icons[k]

## Portre çerçevesi: koyu sıcak zemin + bronz kenar.
static func portrait_frame(tex: Texture2D, sz: float) -> PanelContainer:
	var f := PanelContainer.new()
	var st := sb(Color(0.2, 0.14, 0.1, 1.0), C_BRONZE, 2, 6, 2)
	f.add_theme_stylebox_override("panel", st)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(tr)
	return f

static func sb(bg: Color, border: Color = C_BRONZE, bw: int = 2, radius: int = 6, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 22
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.7))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	# Buton
	t.set_stylebox("normal", "Button", sb(Color(0.2, 0.12, 0.08, 0.95), C_BRONZE, 2, 6, 12))
	t.set_stylebox("hover", "Button", sb(Color(0.34, 0.16, 0.1, 0.98), C_GOLD, 2, 6, 12))
	t.set_stylebox("pressed", "Button", sb(Color(0.5, 0.12, 0.08, 1.0), C_GOLD, 3, 6, 12))
	t.set_stylebox("disabled", "Button", sb(Color(0.12, 0.1, 0.09, 0.8), Color(0.35, 0.3, 0.25), 2, 6, 12))
	t.set_stylebox("focus", "Button", sb(Color(0, 0, 0, 0), C_GOLD, 2, 6, 12))
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_GOLD)
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.42))
	t.set_font("font", "Button", title_font())
	t.set_font_size("font_size", "Button", 22)
	# Panel
	t.set_stylebox("panel", "PanelContainer", sb(C_BG, C_BRONZE, 2, 8, 16))
	t.set_stylebox("panel", "Panel", sb(C_BG, C_BRONZE, 2, 8, 16))
	# LineEdit
	t.set_stylebox("normal", "LineEdit", sb(Color(0.05, 0.04, 0.03, 0.95), C_BRONZE, 2, 4, 10))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.05, 0.04, 0.03, 0.95), C_GOLD, 2, 4, 10))
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_font_size("font_size", "LineEdit", 24)
	# ProgressBar
	t.set_stylebox("background", "ProgressBar", sb(Color(0, 0, 0, 0.6), Color(0.3, 0.22, 0.14), 1, 3, 0))
	t.set_stylebox("fill", "ProgressBar", sb(C_RED, Color(0, 0, 0, 0), 0, 3, 0))
	# Kaydırma ve sekmeler
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("tab_selected", "TabBar", sb(Color(0.4, 0.14, 0.08, 1), C_GOLD, 2, 4, 10))
	t.set_stylebox("tab_unselected", "TabBar", sb(Color(0.14, 0.1, 0.08, 0.95), C_BRONZE, 1, 4, 10))
	t.set_stylebox("tab_hovered", "TabBar", sb(Color(0.25, 0.12, 0.08, 1), C_GOLD, 1, 4, 10))
	t.set_stylebox("panel", "TabContainer", sb(C_BG2, C_BRONZE, 2, 6, 14))
	t.set_stylebox("tab_selected", "TabContainer", sb(Color(0.4, 0.14, 0.08, 1), C_GOLD, 2, 4, 10))
	t.set_stylebox("tab_unselected", "TabContainer", sb(Color(0.14, 0.1, 0.08, 0.95), C_BRONZE, 1, 4, 10))
	t.set_stylebox("tab_hovered", "TabContainer", sb(Color(0.25, 0.12, 0.08, 1), C_GOLD, 1, 4, 10))
	t.set_font("font", "TabContainer", title_font())
	t.set_font_size("font_size", "TabContainer", 20)
	t.set_color("font_selected_color", "TabContainer", C_GOLD)
	t.set_color("font_unselected_color", "TabContainer", C_DIM)
	# Kaydırıcı / onay kutusu
	t.set_stylebox("slider", "HSlider", sb(Color(0, 0, 0, 0.6), C_BRONZE, 1, 4, 4))
	t.set_stylebox("grabber_area", "HSlider", sb(C_RED, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(Color(0.8, 0.2, 0.1), Color(0, 0, 0, 0), 0, 4, 4))
	t.set_color("font_color", "CheckBox", C_TEXT)
	t.set_color("font_color", "OptionButton", C_TEXT)
	t.set_font_size("font_size", "RichTextLabel", 22)
	t.set_color("default_color", "RichTextLabel", C_TEXT)
	_theme = t
	return t

# ------------------------------------------------------------------ bileşenler
static func label(text: String, size: int = 22, c: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, title: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = align
	if title:
		l.add_theme_font_override("font", title_font())
	return l

static func button(text: String, cb: Callable, min_w: float = 0, min_h: float = 56, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func panel(pad: int = 16, bg: Color = C_BG) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(bg, C_BRONZE, 2, 8, pad))
	return p

static func bar(fill: Color, h: float = 16.0, w: float = 220.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.max_value = 100
	b.add_theme_stylebox_override("fill", sb(fill, Color(0, 0, 0, 0), 0, 3, 0))
	return b

static func icon_rect(name: String, sz: float = 28.0, tint: Color = C_TEXT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.custom_minimum_size = Vector2(sz, sz)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Tam ekran karartma + ortada panel. Döndürülen sözlük: {root, box}
static func modal(parent: Node, title: String, w: float = 760, h: float = 560) -> Dictionary:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var p := panel(18, C_BG2)
	p.custom_minimum_size = Vector2(w, h)
	cc.add_child(p)
	var box := vbox(10)
	p.add_child(box)
	if title != "":
		var t := label(title, 32, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		box.add_child(t)
		var sep := HSeparator.new()
		sep.add_theme_stylebox_override("separator", sb(C_BRONZE, Color(0, 0, 0, 0), 0, 0, 0))
		sep.custom_minimum_size.y = 2
		box.add_child(sep)
	return {"root": root, "box": box, "panel": p}

static func scroll(min_h: float = 300) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = min_h
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return s

static func item_stats_text(it: Dictionary) -> String:
	var parts: Array = []
	if it.has("dmg"):
		parts.append(I18n.t("Hasar %d") % int(it["dmg"]))
		parts.append(I18n.t("Hız %.2f") % float(it["speed"]))
		parts.append(I18n.t("Menzil %.1f") % float(it["reach"]))
	if it.has("block"):
		parts.append(I18n.t("Savunma %%%d") % int(float(it["block"]) * 100))
	if it.has("armor"):
		parts.append(I18n.t("Zırh %d") % int(it["armor"]))
	if it.has("hunger"):
		parts.append(I18n.t("Tokluk +%d") % int(it["hunger"]))
	if it.has("energy"):
		parts.append(I18n.t("Enerji +%d") % int(it["energy"]))
	if it.has("heal"):
		parts.append(I18n.t("Can +%d") % int(it["heal"]))
	return "  ·  ".join(parts)
