class_name TouchControls
extends Control
## Mobil dokunmatik kontroller: sol sanal joystick, sağda bakış alanı ve eylem düğmeleri.
## Düğmeler Input eylemlerini tetikler, böylece oyuncu kodu klavye/fare ile aynı yolu kullanır.

## (id, eylem, ikon, sağ-alt köşeden merkeze uzaklık, yarıçap) — varsayılan yerleşim
const DEFAULTS := [
	["attack", "attack", "attack", Vector2(150, 150), 82.0],
	["block", "block", "block", Vector2(330, 120), 62.0],
	["dodge", "dodge", "dodge", Vector2(120, 330), 56.0],
	["jump", "jump", "jump", Vector2(270, 290), 52.0],
	["sprint", "sprint", "sprint", Vector2(430, 260), 46.0],
	["interact", "interact", "interact", Vector2(470, 120), 64.0],
]
const NAMES := {"attack": "Saldırı", "block": "Kalkan", "dodge": "Kaçınma", "jump": "Zıpla", "sprint": "Koşma", "interact": "Etkileşim", "joy": "Joystick"}
const JOY_HOME := Vector2(170, 170) # sol-alt köşeden
const JOY_R0 := 100.0
## Güvenli alan kenar boşlukları (sol, üst, sağ, alt): varsayılan yerleşim çentikten uzak durur.
static var safe := Vector4.ZERO

var hud: Hud
var move := Vector2.ZERO # x: sağ, y: ileri(-)/geri(+)
var look_delta := Vector2.ZERO
var sprint_on := false
## Saldırı düğmesine basılıyken parmağın kaydığı yön (piksel, basış noktasından): saldırı yönünü seçer.
var attack_swipe := Vector2.ZERO
var _atk_touch := -1
var _atk_start := Vector2.ZERO

var _joy_center := Vector2.ZERO
var _joy_index := -1
var _joy_radius := 90.0
var _look_index := -1
var _look_last := Vector2.ZERO
var _btn_touch := {} # touch index -> button id
var _buttons := [] # {id, action, icon, pos(anchor offset from bottom-right), r, node}
var _joy_base: TextureRect
var _joy_knob: TextureRect
var _interact_visible := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base = TextureRect.new()
	_joy_base.texture = UIK.icon("joy_base")
	_joy_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_joy_base.size = Vector2(200, 200)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.modulate.a = 0.55
	add_child(_joy_base)
	_joy_knob = TextureRect.new()
	_joy_knob.texture = UIK.icon("joy_knob")
	_joy_knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_joy_knob.size = Vector2(90, 90)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.modulate = Color(0.95, 0.8, 0.55, 0.7)
	add_child(_joy_knob)
	for d in DEFAULTS:
		_add_button(d[0], d[1], d[2], d[3], d[4])
	add_to_group("touch_controls")
	resized.connect(apply_layout)
	apply_layout()
	set_interact_visible(false)

# ------------------------------------------------------------------ yerleşim (ayarlardan)
static func _entry(id: String) -> Dictionary:
	var lay = Game.settings.get("touch_layout", {})
	if typeof(lay) != TYPE_DICTIONARY:
		return {}
	var e = lay.get(id, {})
	return e if typeof(e) == TYPE_DICTIONARY else {}

static func default_center(id: String, sz: Vector2) -> Vector2:
	if id == "joy":
		return Vector2(JOY_HOME.x + safe.x, sz.y - JOY_HOME.y - safe.w)
	for d in DEFAULTS:
		if d[0] == id:
			return sz - (d[3] as Vector2) - Vector2(safe.z, safe.w)
	return sz * 0.5

## Düğmenin ekrandaki merkezi: ayarlarda özelleştirildiyse o, yoksa varsayılan.
static func center_of(id: String, sz: Vector2) -> Vector2:
	var e := _entry(id)
	if e.is_empty():
		return default_center(id, sz)
	return decode(e, sz)

static func scale_of(id: String) -> float:
	return clampf(float(_entry(id).get("s", 1.0)), 0.5, 2.0)

## Konum, en yakın yatay/dikey kenara göre saklanır: farklı ekran oranlarında da kenara yakın kalır.
static func encode(c: Vector2, sc: float, sz: Vector2) -> Dictionary:
	var ex := 0 if c.x < sz.x * 0.5 else 1
	var ey := 0 if c.y < sz.y * 0.5 else 1
	return {"ex": ex, "x": snappedf(c.x if ex == 0 else sz.x - c.x, 0.1), "ey": ey, "y": snappedf(c.y if ey == 0 else sz.y - c.y, 0.1), "s": snappedf(sc, 0.01)}

static func decode(e: Dictionary, sz: Vector2) -> Vector2:
	var x := float(e.get("x", 0.0))
	var y := float(e.get("y", 0.0))
	var c := Vector2(x if int(e.get("ex", 1)) == 0 else sz.x - x, y if int(e.get("ey", 1)) == 0 else sz.y - y)
	return c.clamp(Vector2(30, 30), sz - Vector2(30, 30))

static func size_button(holder: Control, r: float) -> void:
	holder.size = Vector2(r, r) * 2.0
	var bg := holder.get_child(0) as Control
	bg.size = holder.size
	var ic := holder.get_child(1) as Control
	ic.size = holder.size * 0.55
	ic.position = holder.size * 0.225
	holder.pivot_offset = holder.size * 0.5

## Düzenleyici açıkken oyundaki kontroller gizlenir (karışmasın).
func set_editing(on: bool) -> void:
	release_all()
	visible = (not on) and bool(Game.settings.get("touch", Game.is_mobile()))

## Ayarlardaki yerleşimi uygula (düzenleyici kaydedince grup çağrısıyla da gelir).
func apply_layout() -> void:
	var sz := get_viewport_rect().size
	for b in _buttons:
		b["r"] = float(b["r0"]) * scale_of(b["id"])
		var n: Control = b["node"]
		size_button(n, b["r"])
		n.position = center_of(b["id"], sz) - n.size * 0.5
	var js := scale_of("joy")
	_joy_radius = 90.0 * js
	_joy_base.size = Vector2(200, 200) * js
	_joy_knob.size = Vector2(90, 90) * js
	modulate.a = clampf(float(Game.settings.get("touch_alpha", 1.0)), 0.2, 1.0)
	if _joy_index < 0:
		_place_joy_home()

func _add_button(id: String, action: String, icon_name: String, off: Vector2, r: float) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(r, r) * 2.0
	var bg := TextureRect.new()
	bg.texture = UIK.icon("btn_round")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = holder.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	var ic := TextureRect.new()
	ic.texture = UIK.icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.size = holder.size * 0.55
	ic.position = holder.size * 0.225
	ic.modulate = Color(1, 0.92, 0.75, 0.95)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ic)
	holder.pivot_offset = holder.size * 0.5
	add_child(holder)
	_buttons.append({"id": id, "action": action, "off": off, "r": r, "r0": r, "node": holder})

func _place_joy_home() -> void:
	var sz := get_viewport_rect().size
	_joy_center = center_of("joy", sz)
	_update_joy_visual(Vector2.ZERO)

func _update_joy_visual(v: Vector2) -> void:
	_joy_base.position = _joy_center - _joy_base.size * 0.5
	_joy_knob.position = _joy_center + v * _joy_radius - _joy_knob.size * 0.5

func set_interact_visible(v: bool) -> void:
	_interact_visible = v
	for b in _buttons:
		if b["id"] == "interact":
			(b["node"] as Control).visible = v

## Ekranda dolu duran alanlar (görünür düğmeler + joystick): [merkez, yarıçap] listesi.
## Hedef işaretleri bunların üstüne çizilmez.
func occupied_circles() -> Array:
	var out: Array = []
	if not visible:
		return out
	for b in _buttons:
		var n: Control = b["node"]
		if n.visible:
			out.append([n.position + n.size * 0.5, float(b["r"])])
	if _joy_base:
		out.append([_joy_center, _joy_base.size.x * 0.5])
	return out

func _button_at(pos: Vector2) -> Dictionary:
	for b in _buttons:
		var n: Control = b["node"]
		if not n.visible:
			continue
		var c := n.position + n.size * 0.5
		if pos.distance_to(c) <= float(b["r"]) * 1.15:
			return b
	return {}

func _input(event: InputEvent) -> void:
	if not visible or (hud and hud.is_ui_open()):
		return
	var sz := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var b := _button_at(t.position)
			if not b.is_empty():
				_btn_touch[t.index] = b
				if b["id"] == "attack":
					_atk_touch = t.index
					_atk_start = t.position
					attack_swipe = Vector2.ZERO
				_press(b, true)
				get_viewport().set_input_as_handled()
			elif _joy_index < 0 and ((t.position.x < sz.x * 0.42 and t.position.y > sz.y * 0.3) or t.position.distance_to(center_of("joy", sz)) < _joy_radius * 1.4):
				_joy_index = t.index
				_joy_center = t.position
				_update_joy_visual(Vector2.ZERO)
				_joy_base.modulate.a = 0.85
				get_viewport().set_input_as_handled()
			elif t.position.x >= sz.x * 0.3 and _look_index < 0 and t.position.y > 90:
				_look_index = t.index
				_look_last = t.position
				get_viewport().set_input_as_handled()
		else:
			if _btn_touch.has(t.index):
				_press(_btn_touch[t.index], false)
				_btn_touch.erase(t.index)
			if t.index == _atk_touch:
				_atk_touch = -1
				# yön, bırakıştan hemen sonraki vuruşta da okunabilsin diye kısa süre tutulur
				get_tree().create_timer(0.15).timeout.connect(_clear_swipe)
			if t.index == _joy_index:
				_joy_index = -1
				move = Vector2.ZERO
				_joy_base.modulate.a = 0.55
				_place_joy_home()
			if t.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _atk_touch:
			attack_swipe = d.position - _atk_start
			get_viewport().set_input_as_handled()
		elif d.index == _joy_index:
			var v := (d.position - _joy_center) / _joy_radius
			if v.length() > 1.0:
				# taban parmağı takip eder (yüzen joystick)
				_joy_center += (d.position - _joy_center).normalized() * (v.length() - 1.0) * _joy_radius
				v = v.normalized()
			move = v
			_update_joy_visual(v)
			get_viewport().set_input_as_handled()
		elif d.index == _look_index:
			look_delta += d.position - _look_last
			_look_last = d.position
			get_viewport().set_input_as_handled()

func _press(b: Dictionary, down: bool) -> void:
	var n: Control = b["node"]
	n.scale = Vector2(0.9, 0.9) if down else Vector2.ONE
	var action: String = b["action"]
	if action == "sprint":
		if down:
			sprint_on = not sprint_on
			n.modulate = Color(1, 0.8, 0.4) if sprint_on else Color.WHITE
		return
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _clear_swipe() -> void:
	if _atk_touch < 0:
		attack_swipe = Vector2.ZERO

func consume_look() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d

func release_all() -> void:
	for idx in _btn_touch:
		_press(_btn_touch[idx], false)
	_btn_touch.clear()
	_atk_touch = -1
	attack_swipe = Vector2.ZERO
	_joy_index = -1
	_look_index = -1
	move = Vector2.ZERO
	_place_joy_home()
