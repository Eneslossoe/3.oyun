class_name TouchLayoutEditor
extends Control
## Dokunmatik düğme yerleşimi düzenleyicisi (Ayarlar > "Düğmeleri düzenle").
## Düğmeleri ve joystick'i parmakla sürükle, seçileni −/+ ile boyutlandır, saydamlığı ayarla.
## "Kaydet" ayarlara yazar ve oyundaki kontrolleri hemen günceller; "Varsayılan" fabrika yerleşimine döner.

const MIN_Y := 132.0 # üst araç çubuğunun altı

var _layer: CanvasLayer
var _items := {} # id -> {"node": Control, "r0": float, "s": float, "c": Vector2}
var _sel := ""
var _drag_index := -1
var _drag_off := Vector2.ZERO
var _alpha := 1.0
var _bar: Control
var _sel_lbl: Label
var _alpha_sl: HSlider

static func open(tree: SceneTree) -> TouchLayoutEditor:
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	var e := TouchLayoutEditor.new()
	e._layer = layer
	layer.add_child(e)
	return e

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIK.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.04, 0.82)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_alpha = clampf(float(Game.settings.get("touch_alpha", 1.0)), 0.2, 1.0)
	var sz := get_viewport_rect().size
	for d in TouchControls.DEFAULTS:
		_make_item(d[0], d[2], d[4], false)
	_make_item("joy", "joy_knob", TouchControls.JOY_R0, true)
	for id in _items:
		_items[id]["s"] = TouchControls.scale_of(id)
		_items[id]["c"] = TouchControls.center_of(id, sz)
		_apply(id)
	_build_bar()
	_select("attack")
	get_tree().call_group("touch_controls", "set_editing", true)

func _make_item(id: String, icon_name: String, r0: float, joy: bool) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := TextureRect.new()
	bg.texture = UIK.icon("joy_base" if joy else "btn_round")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	var ic := TextureRect.new()
	ic.texture = UIK.icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.modulate = Color(0.95, 0.8, 0.55, 0.8) if joy else Color(1, 0.92, 0.75, 0.95)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ic)
	var lbl := UIK.label(TouchControls.NAMES.get(id, id), 15, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)
	add_child(holder)
	_items[id] = {"node": holder, "r0": r0, "s": 1.0, "c": Vector2.ZERO}

func _apply(id: String) -> void:
	var it: Dictionary = _items[id]
	var n: Control = it["node"]
	var r: float = float(it["r0"]) * float(it["s"])
	TouchControls.size_button(n, r)
	var lbl := n.get_child(2) as Label
	lbl.size = Vector2(maxf(n.size.x, 120.0), 22)
	lbl.position = Vector2((n.size.x - lbl.size.x) * 0.5, n.size.y + 2.0)
	n.position = (it["c"] as Vector2) - n.size * 0.5
	n.modulate.a = _alpha
	queue_redraw()

func _build_bar() -> void:
	var p := UIK.panel(10, Color(0.1, 0.08, 0.06, 0.95))
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.position = Vector2(-560, 8)
	p.custom_minimum_size = Vector2(1120, 0)
	add_child(p)
	_bar = p
	var v := UIK.vbox(6)
	p.add_child(v)
	var h := UIK.hbox(8)
	v.add_child(h)
	_sel_lbl = UIK.label("", 20, UIK.C_GOLD)
	_sel_lbl.custom_minimum_size.x = 150
	h.add_child(_sel_lbl)
	h.add_child(UIK.button("−", func(): _resize(-0.1), 56, 48, 26))
	h.add_child(UIK.button("+", func(): _resize(0.1), 56, 48, 26))
	h.add_child(UIK.label("  Saydamlık", 18))
	_alpha_sl = HSlider.new()
	_alpha_sl.min_value = 0.25
	_alpha_sl.max_value = 1.0
	_alpha_sl.step = 0.05
	_alpha_sl.value = _alpha
	_alpha_sl.custom_minimum_size = Vector2(150, 40)
	_alpha_sl.value_changed.connect(func(val):
		_alpha = val
		for id in _items:
			_apply(id))
	h.add_child(_alpha_sl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(UIK.button("Varsayılan", _reset, 0, 48, 18))
	h.add_child(UIK.button("İptal", _close, 0, 48, 18))
	h.add_child(UIK.button("Kaydet", _save, 0, 48, 18))
	v.add_child(UIK.label("Düğmeye dokun ve sürükle. Seçili düğmeyi −/+ ile küçült/büyüt. Joystick, sol alttaki dokunma bölgesinin merkezidir.", 15, UIK.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))

func _select(id: String) -> void:
	_sel = id
	_sel_lbl.text = "%s  %d%%" % [TouchControls.NAMES.get(id, id), int(round(float(_items[id]["s"]) * 100.0))]
	queue_redraw()

func _resize(d: float) -> void:
	if _sel == "":
		return
	_items[_sel]["s"] = clampf(float(_items[_sel]["s"]) + d, 0.6, 1.8)
	_clamp_item(_sel)
	_apply(_sel)
	_select(_sel)

func _clamp_item(id: String) -> void:
	var sz := get_viewport_rect().size
	var r: float = float(_items[id]["r0"]) * float(_items[id]["s"]) * 0.6
	var c: Vector2 = _items[id]["c"]
	_items[id]["c"] = Vector2(clampf(c.x, r, sz.x - r), clampf(c.y, maxf(MIN_Y, r), sz.y - r))

func _item_at(pos: Vector2) -> String:
	var best := ""
	var bd := INF
	for id in _items:
		var it: Dictionary = _items[id]
		var d := pos.distance_to(it["c"])
		var r: float = float(it["r0"]) * float(it["s"]) * 1.1
		if d < r and d < bd:
			bd = d
			best = id
	return best

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _bar and _bar.get_global_rect().has_point(t.position):
				return
			var id := _item_at(t.position)
			if id != "" and _drag_index < 0:
				_select(id)
				_drag_index = t.index
				_drag_off = (_items[id]["c"] as Vector2) - t.position
				get_viewport().set_input_as_handled()
		elif t.index == _drag_index:
			_drag_index = -1
	elif event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index == _drag_index and _sel != "":
			_items[_sel]["c"] = dr.position + _drag_off
			_clamp_item(_sel)
			_apply(_sel)
			get_viewport().set_input_as_handled()

func _draw() -> void:
	if _sel == "" or not _items.has(_sel):
		return
	var it: Dictionary = _items[_sel]
	var r: float = float(it["r0"]) * float(it["s"])
	draw_arc(it["c"], r + 6.0, 0.0, TAU, 48, UIK.C_GOLD, 3.0, true)
	if _sel == "joy":
		# joystick dokunma bölgesi (yaklaşık)
		draw_arc(it["c"], 90.0 * float(it["s"]) * 1.4, 0.0, TAU, 48, Color(UIK.C_GOLD, 0.35), 2.0, true)

func _reset() -> void:
	var sz := get_viewport_rect().size
	for id in _items:
		_items[id]["s"] = 1.0
		_items[id]["c"] = TouchControls.default_center(id, sz)
	_alpha = 1.0
	_alpha_sl.set_value_no_signal(1.0)
	for id in _items:
		_apply(id)
	_select(_sel)

func layout_dict() -> Dictionary:
	var sz := get_viewport_rect().size
	var lay := {}
	for id in _items:
		var it: Dictionary = _items[id]
		var def := TouchControls.default_center(id, sz)
		# varsayılandan farklı olmayanları saklama (ekran oranı değişince varsayılan kendini uyarlar)
		if (it["c"] as Vector2).distance_to(def) < 1.0 and absf(float(it["s"]) - 1.0) < 0.001:
			continue
		lay[id] = TouchControls.encode(it["c"], float(it["s"]), sz)
	return lay

func _save() -> void:
	Game.settings["touch_layout"] = layout_dict()
	Game.settings["touch_alpha"] = _alpha
	Game.save_settings()
	get_tree().call_group("touch_controls", "apply_layout")
	Game.toast("Düğme yerleşimi kaydedildi.", Color(0.6, 1, 0.6))
	_close()

func _close() -> void:
	get_tree().call_group("touch_controls", "set_editing", false)
	if _layer:
		_layer.queue_free()
	else:
		queue_free()
