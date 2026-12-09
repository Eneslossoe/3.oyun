class_name Hud
extends CanvasLayer
## Oyun içi arayüz: durum çubukları, ihtiyaçlar, saat, bildirimler, altyazı, etkileşim,
## hedef çubuğu, diyalog, dükkan, karakter ve duraklatma pencereleri.

var player: Node
var touch: TouchControls

var _hp: ProgressBar
var _st: ProgressBar
var _xp: ProgressBar
var _hp_txt: Label
var _name_lbl: Label
var _need_bars := {}
var _time_lbl: Label
var _phase_lbl: Label
var _money_lbl: Label
var _obj_lbl: Label
var _obj_box: PanelContainer
var _portrait: TextureRect
var _toasts: VBoxContainer
var _sub: RichTextLabel
## Altyazı satırları (en çok iki konuşan aynı anda: sunucu ve rakip gibi): [konuşan, metin, kalan süre]
var _subs: Array = []
var _prompt: Label
var _cross: Control
var _hitmark_t := 0.0
var _target_box: Control
var _target_name: Label
var _target_bar: ProgressBar
var _target_t := 0.0
var _target_poise: ProgressBar
var _star: CombatStar
var _focus: Node3D
var _focus_t := 0.0
var _ctext: Label
var _ctext_t := 0.0
var _banner: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_t := 0.0
var _round_lbl: Label
var _goals: VBoxContainer
const FIGHT_STATES := ["fight", "windup", "recover", "block", "stagger"]
var _progress_box: Control
var _progress_title: Label
var _progress_bar: ProgressBar
var _progress_hint: Label
var _flash: ColorRect
var _vignette: TextureRect
## Ağır darbede ekran kenarına sıçrayan kan ve darbenin geldiği yönü gösteren kırmızı yaylar.
var _blood: TextureRect
var _dmg: Control
var _dmg_marks: Array = [] # [dünya konumu, kalan süre]
var _big: Label
var _big_sub: Label
var _big_t := 0.0
var _modal: Control
var _modal_kind := ""
var _players_lbl: Label
var _wp: Waypoints
var _safe: Control
## Testler için: boş değilse cihazın güvenli alanı yerine bu kenar boşlukları (sol, üst, sağ, alt) kullanılır.
static var debug_safe := Vector4.ZERO

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIK.theme()
	add_child(root)
	_build_effects(root)
	_wp = Waypoints.new()
	_wp.hud = self
	root.add_child(_wp)
	# çentik/kamera deliği olan telefonlarda paneller güvenli alanın içinde kalsın
	_safe = Control.new()
	_safe.name = "Safe"
	_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_safe)
	_build_status(_safe)
	_build_clock(_safe)
	_build_center(_safe)
	_build_bottom(_safe)
	touch = TouchControls.new()
	touch.hud = self
	root.add_child(touch)
	touch.visible = bool(Game.settings.get("touch", Game.is_mobile()))
	Game.notify.connect(toast)
	Game.banner.connect(banner)
	Game.subtitle.connect(subtitle)
	Game.stats_changed.connect(refresh)
	Net.players_changed.connect(_refresh_players)
	Net.chat.connect(func(from, text): subtitle(from, text, 4.0))
	refresh()
	_refresh_players()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

# ------------------------------------------------------------------ yapı
## Cihazın güvenli alanı (çentik, yuvarlak köşe) -> tuval birimlerinde kenar boşlukları.
func safe_margins() -> Vector4:
	if debug_safe != Vector4.ZERO:
		return debug_safe
	if not Game.is_mobile():
		return Vector4.ZERO
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var sa := DisplayServer.get_display_safe_area()
	if sa.size.x <= 0 or sa.size.y <= 0:
		return Vector4.ZERO
	var k := get_viewport().get_visible_rect().size / Vector2(win)
	var cap := 90.0
	return Vector4(
		clampf(sa.position.x * k.x, 0.0, cap),
		clampf(sa.position.y * k.y, 0.0, cap),
		clampf((win.x - sa.end.x) * k.x, 0.0, cap),
		clampf((win.y - sa.end.y) * k.y, 0.0, cap))

func _apply_safe_area() -> void:
	var m := safe_margins()
	_safe.offset_left = m.x
	_safe.offset_top = m.y
	_safe.offset_right = -m.z
	_safe.offset_bottom = -m.w
	TouchControls.safe = m
	if touch:
		touch.apply_layout()

func _build_effects(root: Control) -> void:
	_vignette = TextureRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.5, 0, 0, 0))
	gr.set_color(1, Color(0.55, 0, 0, 0.85))
	gr.add_point(0.55, Color(0.5, 0, 0, 0))
	g.gradient = gr
	_vignette.texture = g
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.modulate.a = 0.0
	root.add_child(_vignette)
	_blood = TextureRect.new()
	_blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blood.texture = load("res://assets/textures/fx/blood_screen.png")
	_blood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_blood.stretch_mode = TextureRect.STRETCH_SCALE
	_blood.modulate.a = 0.0
	_blood.visible = false
	root.add_child(_blood)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.7, 0.05, 0.02, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	_dmg = Control.new()
	_dmg.set_anchors_preset(Control.PRESET_CENTER)
	_dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg.draw.connect(_draw_dmg)
	root.add_child(_dmg)

## Darbenin geldiği yön: ekran merkezinin çevresinde, saldırana doğru kırmızı bir yay.
func _draw_dmg() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var r := minf(vs.x, vs.y) * 0.2
	for m in _dmg_marks:
		var d: Vector3 = cam.global_transform.affine_inverse() * (m[0] as Vector3)
		var ang := atan2(d.x, -d.z)
		var a := clampf(float(m[1]) / 0.5, 0.0, 1.0)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var n := 10
		for i in n + 1:
			var t := ang - 0.42 + 0.84 * i / n
			pts.append(Vector2(sin(t), -cos(t)) * r)
		for i in range(n, -1, -1):
			var t := ang - 0.42 + 0.84 * i / n
			var w := 1.0 - absf(float(i) / n - 0.5) * 1.2
			pts.append(Vector2(sin(t), -cos(t)) * (r + 14.0 * w + 4.0))
		for i in pts.size():
			cols.append(Color(0.85, 0.06, 0.03, 0.75 * a))
		_dmg.draw_polygon(pts, cols)

func damage_dir(from_pos: Vector3) -> void:
	_dmg_marks.append([from_pos, 1.1])
	if _dmg_marks.size() > 4:
		_dmg_marks.pop_front()

## Ekran kenarlarına kan sıçraması (0..1), birkaç saniyede kurur.
func blood_splash(strength: float = 0.6) -> void:
	_blood.visible = true
	_blood.flip_h = randf() < 0.5
	_blood.flip_v = randf() < 0.3
	_blood.modulate.a = clampf(maxf(_blood.modulate.a, 0.35 + strength * 0.6), 0.0, 0.95)

func _build_status(root: Control) -> void:
	var h := UIK.hbox(10)
	h.position = Vector2(14, 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	# yuvarlak tunç çerçevede gladyatör portresi
	var ring := Panel.new()
	ring.custom_minimum_size = Vector2(86, 86)
	ring.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0.62, 0.46, 0.24)
	rs.set_corner_radius_all(43)
	rs.shadow_color = Color(0, 0, 0, 0.45)
	rs.shadow_size = 6
	ring.add_theme_stylebox_override("panel", rs)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ring)
	var mask := Panel.new()
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(0.1, 0.06, 0.05)
	ms.set_corner_radius_all(40)
	mask.add_theme_stylebox_override("panel", ms)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.offset_left = 3
	mask.offset_top = 3
	mask.offset_right = -3
	mask.offset_bottom = -3
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(mask)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(_portrait)
	var v := UIK.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_name_lbl = UIK.label("", 17, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_outline(_name_lbl, 4)
	v.add_child(_name_lbl)
	_hp = _vital_bar(Color(0.74, 0.08, 0.05), Color(0.98, 0.35, 0.22), 22, 260)
	_hp_txt = UIK.label("", 14, Color(1, 0.95, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_hp_txt, 4)
	_hp_txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp.add_child(_hp_txt)
	v.add_child(_hp)
	_st = _vital_bar(Color(0.86, 0.66, 0.16), Color(1, 0.88, 0.45), 12, 220)
	v.add_child(_st)
	_xp = _vital_bar(Color(0.55, 0.42, 0.75), Color(0.75, 0.62, 0.95), 5, 220)
	v.add_child(_xp)
	var needs := UIK.hbox(10)
	needs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in [["hunger", Color(0.9, 0.62, 0.3)], ["energy", Color(0.55, 0.7, 1.0)], ["bladder", Color(0.5, 0.85, 0.95)]]:
		var hb := UIK.hbox(3)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(UIK.icon_rect(n[0], 18, n[1]))
		var b := _vital_bar(n[1].darkened(0.3), n[1], 7, 56)
		hb.add_child(b)
		_need_bars[n[0]] = b
		needs.add_child(hb)
	v.add_child(needs)
	_players_lbl = UIK.label("", 15, Color(0.7, 0.9, 1.0))
	_outline(_players_lbl, 4)
	v.add_child(_players_lbl)

## Koyu çerçeveli, üstü parlak çizgili yaşam/dayanıklılık çubuğu.
func _vital_bar(fill: Color, hi: Color, h: float, w: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.max_value = 100
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.03, 0.02, 0.78)
	bg.border_color = Color(0.5, 0.37, 0.2, 0.95)
	bg.set_border_width_all(1 if h < 10 else 2)
	bg.set_corner_radius_all(3)
	bg.shadow_color = Color(0, 0, 0, 0.35)
	bg.shadow_size = 3
	b.add_theme_stylebox_override("background", bg)
	var fs := StyleBoxFlat.new()
	fs.bg_color = fill
	fs.border_color = hi
	fs.border_width_top = 2 if h >= 10 else 1
	fs.set_corner_radius_all(2)
	fs.set_expand_margin_all(-1.0 if h < 10 else -2.0)
	b.add_theme_stylebox_override("fill", fs)
	return b

func _build_clock(root: Control) -> void:
	var box := UIK.vbox(6)
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-330, 10)
	box.custom_minimum_size.x = 316
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var top := UIK.hbox(8)
	top.alignment = BoxContainer.ALIGNMENT_END
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_money_lbl = UIK.label("", 20, UIK.C_GOLD)
	_outline(_money_lbl, 4)
	var ci := UIK.icon_rect("coin", 22, UIK.C_GOLD)
	ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ci)
	top.add_child(_money_lbl)
	top.add_child(LUX.icon_button("ico_glad", open_character, 54))
	top.add_child(LUX.icon_button("ico_pause", open_pause, 54))
	box.add_child(top)
	# saat plakası
	var tp := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.05, 0.035, 0.03, 0.62)
	ts.border_color = Color(0.5, 0.37, 0.2, 0.7)
	ts.border_width_bottom = 2
	ts.set_corner_radius_all(4)
	ts.set_content_margin_all(6)
	ts.content_margin_left = 12
	ts.content_margin_right = 12
	tp.add_theme_stylebox_override("panel", ts)
	tp.size_flags_horizontal = Control.SIZE_SHRINK_END
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := UIK.vbox(0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tp.add_child(tv)
	_time_lbl = UIK.label("", 24, UIK.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	tv.add_child(_time_lbl)
	_phase_lbl = UIK.label("", 15, UIK.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	tv.add_child(_phase_lbl)
	box.add_child(tp)
	# görev kutusu: "Görev: ◇ ..."
	_obj_box = PanelContainer.new()
	var os_ := StyleBoxFlat.new()
	os_.bg_color = Color(0.06, 0.04, 0.03, 0.72)
	os_.border_color = Color(0.58, 0.43, 0.24, 0.9)
	os_.set_border_width_all(1)
	os_.border_width_left = 3
	os_.set_corner_radius_all(4)
	os_.set_content_margin_all(10)
	_obj_box.add_theme_stylebox_override("panel", os_)
	_obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_box.visible = false
	var ov := UIK.vbox(4)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_box.add_child(ov)
	var oh := UIK.hbox(8)
	oh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oh.add_child(UIK.label("Görev:", 16, UIK.C_GOLD))
	var di := UIK.icon_rect("ico_diamond", 16, Color(0.95, 0.72, 0.35))
	di.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oh.add_child(di)
	ov.add_child(oh)
	_obj_lbl = UIK.label("", 16, Color(1, 0.94, 0.82))
	_obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_lbl.custom_minimum_size.x = 292
	ov.add_child(_obj_lbl)
	# yan hedefler (arena): yıldız yanınca tamam
	_goals = UIK.vbox(2)
	_goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(_goals)
	box.add_child(_obj_box)
	_outline(_time_lbl, 5)
	_outline(_phase_lbl, 4)

func _outline(l: Label, w: int) -> void:
	l.add_theme_constant_override("outline_size", w)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.01, 0.9))

func _icon_button(icon_name: String, cb: Callable) -> Button:
	var b := Button.new()
	b.icon = UIK.icon(icon_name)
	b.expand_icon = true
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.play("ui_click", -4.0))
	b.pressed.connect(cb)
	return b

func _build_center(root: Control) -> void:
	_toasts = UIK.vbox(4)
	_toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toasts.position = Vector2(-300, 14)
	_toasts.custom_minimum_size.x = 600
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)

	# rakip: ekranın üst ortasında adı, seviyesi, canı ve dengesi
	var tp := UIK.panel(8, Color(0.06, 0.04, 0.03, 0.6))
	tp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tp.position = Vector2(-215, 8)
	tp.custom_minimum_size = Vector2(430, 0)
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_box = tp
	var tv := UIK.vbox(3)
	tp.add_child(tv)
	_target_name = UIK.label("", 20, Color(1, 0.86, 0.72), HORIZONTAL_ALIGNMENT_CENTER, true)
	_target_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_target_name.custom_minimum_size.x = 410
	tv.add_child(_target_name)
	_target_bar = UIK.bar(Color(0.75, 0.12, 0.08), 14, 410)
	tv.add_child(_target_bar)
	_target_poise = UIK.bar(Color(0.95, 0.85, 0.55), 5, 410)
	tv.add_child(_target_poise)
	_target_box.visible = false
	root.add_child(_target_box)

	_star = CombatStar.new()
	root.add_child(_star)

	# arena tur sayacı: rakip çubuğunun hemen altında
	_round_lbl = UIK.label("", 21, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_round_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_round_lbl.position = Vector2(-200, 82)
	_round_lbl.custom_minimum_size.x = 400
	_round_lbl.add_theme_constant_override("outline_size", 6)
	_round_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.0, 0.95))
	_round_lbl.visible = false
	root.add_child(_round_lbl)

	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	root.add_child(_cross)

	_prompt = UIK.label("", 22, Color(1, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.position = Vector2(-300, 40)
	_prompt.custom_minimum_size.x = 600
	root.add_child(_prompt)

	# iş/idman ilerlemesi: ekranın üst ortasında (düğmelerle ve ipuçlarıyla çakışmaz)
	var pp := UIK.panel(8, Color(0.07, 0.05, 0.03, 0.72))
	pp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pp.position = Vector2(-230, 104)
	pp.custom_minimum_size = Vector2(460, 0)
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_box = pp
	var pv := UIK.vbox(4)
	pp.add_child(pv)
	_progress_title = UIK.label("", 19, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_progress_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_progress_title.custom_minimum_size.x = 440
	pv.add_child(_progress_title)
	_progress_bar = UIK.bar(Color(0.85, 0.65, 0.2), 14, 440)
	pv.add_child(_progress_bar)
	_progress_hint = UIK.label("", 16, Color(1, 0.95, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_progress_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_progress_hint.custom_minimum_size.x = 440
	pv.add_child(_progress_hint)
	_progress_box.visible = false
	_safe.add_child(_progress_box)

	_big = UIK.label("", 72, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_big.set_anchors_preset(Control.PRESET_CENTER)
	_big.position = Vector2(-500, -170)
	_big.custom_minimum_size.x = 1000
	_big.add_theme_constant_override("outline_size", 8)
	_big.add_theme_color_override("font_outline_color", Color(0.2, 0.02, 0.0))
	_big.modulate.a = 0.0
	root.add_child(_big)
	_big_sub = UIK.label("", 26, UIK.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_big_sub.set_anchors_preset(Control.PRESET_CENTER)
	_big_sub.position = Vector2(-500, -80)
	_big_sub.custom_minimum_size.x = 1000
	_big_sub.modulate.a = 0.0
	root.add_child(_big_sub)

	# vuruş yazısı (KOMBO!, USTACA VURUŞ!...): nişangâhın hemen altında
	_ctext = UIK.label("", 25, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, true)
	_ctext.set_anchors_preset(Control.PRESET_CENTER)
	_ctext.position = Vector2(-300, 74)
	_ctext.custom_minimum_size.x = 600
	_ctext.add_theme_constant_override("outline_size", 7)
	_ctext.add_theme_color_override("font_outline_color", Color(0.12, 0.03, 0.0, 0.95))
	_ctext.pivot_offset = Vector2(300, 20)
	_ctext.modulate.a = 0.0
	root.add_child(_ctext)

	# şerit duyuru: "Antrenman Tamamlandı!  +20 Deneyim", yeni yetenek...
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UIK.sb(Color(0.08, 0.05, 0.03, 0.86), UIK.C_BRONZE, 2, 4, 14))
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-330, -238)
	_banner.custom_minimum_size = Vector2(660, 0)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bv := UIK.vbox(2)
	_banner.add_child(bv)
	_banner_title = UIK.label("", 38, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_banner_title.add_theme_constant_override("outline_size", 5)
	_banner_title.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.0))
	bv.add_child(_banner_title)
	_banner_sub = UIK.label("", 22, UIK.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(_banner_sub)
	_banner.modulate.a = 0.0
	_banner.visible = false
	root.add_child(_banner)

func _draw_cross() -> void:
	var c := Color(1, 1, 1, 0.75)
	_cross.draw_circle(Vector2.ZERO, 3.0, c)
	if _hitmark_t > 0.0:
		var a := Color(1, 0.4, 0.3, clampf(_hitmark_t * 4.0, 0, 1))
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(d * 8.0, d * 16.0, a, 3.0)

func _build_bottom(root: Control) -> void:
	_sub = RichTextLabel.new()
	_sub.bbcode_enabled = true
	_sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # _render_subs çevirir
	_sub.fit_content = true
	_sub.scroll_active = false
	_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub.position = Vector2(-430, -175)
	_sub.custom_minimum_size = Vector2(860, 0)
	_sub.add_theme_font_size_override("normal_font_size", 24)
	_sub.add_theme_font_size_override("bold_font_size", 24)
	_sub.add_theme_font_override("bold_font", UIK.title_font())
	_sub.add_theme_constant_override("outline_size", 6)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.visible = false
	root.add_child(_sub)

# ------------------------------------------------------------------ güncelleme
func refresh() -> void:
	var p: Dictionary = Game.p
	if p.is_empty():
		return
	_name_lbl.text = "%s  ·  Sv. %d  %s" % [p["name"], int(p["level"]), Game.rank_name()]
	_hp.max_value = Game.max_hp()
	_st.max_value = Game.max_stamina()
	_xp.max_value = DB.xp_needed(int(p["level"]))
	_xp.value = float(p["xp"])
	_money_lbl.text = LUX.fmt_money(int(p["denarii"]))
	var pk := String(Game.body_model()[0])
	_portrait.texture = UIK.portrait("hoplo" if pk == "hoplo" else ("murmillo" if pk == "murmillo" else "tiro"))
	(_need_bars["hunger"] as ProgressBar).value = p["hunger"]
	(_need_bars["energy"] as ProgressBar).value = p["energy"]
	(_need_bars["bladder"] as ProgressBar).value = p["bladder"]

func _refresh_players() -> void:
	if not Net.online:
		_players_lbl.text = ""
		return
	var names: Array = []
	for id in Net.players:
		names.append(str(Net.players[id].get("name", "?")))
	_players_lbl.text = "Co-op: " + ", ".join(names)

func _process(delta: float) -> void:
	var p: Dictionary = Game.p
	if p.is_empty():
		return
	_hp.value = lerpf(_hp.value, float(p["hp"]), minf(1.0, delta * 10.0))
	_st.value = lerpf(_st.value, float(p["stamina"]), minf(1.0, delta * 14.0))
	_hp_txt.text = "%d/%d" % [int(p["hp"]), int(Game.max_hp())]
	_time_lbl.text = "%s  %s" % [I18n.t(Game.day_name()), Game.time_text()]
	_phase_lbl.text = I18n.t(Game.phase_text()) + (I18n.t("  ·  TURNUVA GÜNÜ") if Game.is_tournament_day() else "")
	var hp_frac := float(p["hp"]) / Game.max_hp()
	var low := clampf((0.35 - hp_frac) / 0.35, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
	_vignette.modulate.a = lerpf(_vignette.modulate.a, low * pulse, minf(1.0, delta * 5.0))
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.6)
	if _blood.visible:
		_blood.modulate.a = maxf(0.0, _blood.modulate.a - delta * 0.38)
		_blood.visible = _blood.modulate.a > 0.01
	if not _dmg_marks.is_empty():
		for m in _dmg_marks:
			m[1] = float(m[1]) - delta
		_dmg_marks = _dmg_marks.filter(func(m): return float(m[1]) > 0.0)
		_dmg.queue_redraw()
	if not _subs.is_empty():
		var n := _subs.size()
		for e in _subs:
			e[2] = float(e[2]) - delta
		_subs = _subs.filter(func(e): return float(e[2]) > 0.0)
		if _subs.is_empty():
			_sub.visible = false
		elif _subs.size() != n:
			_render_subs()
	_update_focus(delta)
	if _target_t > 0.0:
		_target_t -= delta
		if _target_t <= 0.0:
			_target_box.visible = false
	# bildirimler üstteki rakip çubuğunun ve iş çubuğunun altına iner
	var ty := 14.0
	if _target_box.visible:
		ty = 84.0
	if _round_lbl.visible:
		ty = 118.0
	if _progress_box.visible:
		ty = 200.0
	_toasts.position.y = lerpf(_toasts.position.y, ty, minf(1.0, delta * 10.0))
	if _ctext_t > 0.0:
		_ctext_t -= delta
		_ctext.modulate.a = clampf(_ctext_t * 3.0, 0.0, 1.0)
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(minf(_banner_t * 1.5, (3.6 - _banner_t) * 4.0), 0.0, 1.0)
		if _banner_t <= 0.0:
			_banner.visible = false
	if _hitmark_t > 0.0:
		_hitmark_t -= delta
		_cross.queue_redraw()
	if _big_t > 0.0:
		_big_t -= delta
		var a := clampf(_big_t, 0.0, 1.0)
		_big.modulate.a = a
		_big_sub.modulate.a = a
	# kritik ihtiyaç: çubuk kırmızı yanıp söner (simgesiyle birlikte)
	var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.008)
	for k in ["hunger", "energy", "bladder"]:
		var bad: bool = (float(p[k]) > 80.0) if k == "bladder" else (float(p[k]) < 20.0)
		var bar := _need_bars[k] as ProgressBar
		var col := Color(1, 0.35 * blink + 0.1, 0.3 * blink + 0.1) if bad else Color.WHITE
		bar.modulate = col
		bar.get_parent().get_child(0).modulate = col

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _modal:
			close_modal()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("character") and _modal == null:
		open_character()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ küçük öğeler
func toast(text: String, c: Color = Color.WHITE) -> void:
	var l := UIK.label(text, 20, c, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toasts.add_child(l)
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func subtitle(speaker: String, text: String, t: float = 4.0) -> void:
	# aynı konuşanın yeni sözü eskisinin yerine geçer; başka konuşan alta eklenir (en çok iki satır)
	var found := false
	for e in _subs:
		if e[0] == speaker:
			e[1] = text
			e[2] = t
			found = true
	if not found:
		_subs.append([speaker, text, t])
		while _subs.size() > 2:
			_subs.pop_front()
	_render_subs()
	_sub.visible = true

func _render_subs() -> void:
	var lines: PackedStringArray = []
	# iki satır birden kalıpla eşleşmez: konuşan ve söz burada tek tek çevrilir
	for e in _subs:
		var sp: String = e[0]
		var tx := I18n.t(String(e[1]))
		lines.append(("[b][color=#f0c060]%s:[/color][/b] %s" % [I18n.t(sp), tx]) if sp != "" else tx)
	_sub.text = "[center]%s[/center]" % "\n".join(lines)

func set_prompt(text: String) -> void:
	_prompt.text = ("[E] " + text) if (text != "" and not touch.visible) else text
	touch.set_interact_visible(text != "")

func set_target(tname: String, frac: float) -> void:
	_target_box.visible = true
	if _focus == null or not is_instance_valid(_focus) or _focus.get("display_name") != tname:
		_target_name.text = tname
		_target_poise.visible = false
	_target_bar.value = clampf(frac, 0.0, 1.0) * 100.0
	_target_t = 3.0

## Dövüşte odaktaki rakip: üst çubuk ve nişangâh yıldızı her kare ondan beslenir.
func _update_focus(delta: float) -> void:
	_focus_t -= delta
	if _focus_t <= 0.0:
		_focus_t = 0.1
		_focus = null
		if player and is_instance_valid(player) and player.has_method("focus_enemy") and not is_ui_open():
			_focus = player.focus_enemy()
	var f: Node3D = _focus if (_focus != null and is_instance_valid(_focus)) else null
	var engaged := false
	if f != null and str(f.get("state")) in FIGHT_STATES:
		# istemcide rakibin hedefi eşitlenmez: yakın ve dövüşüyorsa yeter
		engaged = f.get("opponent") == player or (Net.online and not Net.is_host())
	_star.update_from(player, f if engaged else null, delta)
	if not engaged:
		return
	_target_box.visible = true
	_target_t = maxf(_target_t, 0.6)
	var lv = f.get("level")
	_target_name.text = ("%s  ·  Sv. %d" % [f.get("display_name"), int(lv)]) if lv != null else str(f.get("display_name"))
	var frac := clampf(float(f.get("hp")) / maxf(1.0, float(f.get("max_hp"))), 0.0, 1.0)
	_target_bar.value = lerpf(_target_bar.value, frac * 100.0, minf(1.0, delta * 12.0))
	_target_poise.visible = f.has_method("poise_frac")
	if _target_poise.visible:
		_target_poise.value = lerpf(_target_poise.value, f.poise_frac() * 100.0, minf(1.0, delta * 12.0))

## Arena tur sayacı ("TUR 1/3 · 01:45"); boş metin gizler. `warn`: son saniyeler kırmızı.
func set_round_info(text: String, warn: bool = false) -> void:
	_round_lbl.visible = text != ""
	_round_lbl.text = text
	_round_lbl.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if warn else UIK.C_GOLD)

## Yan hedef listesi: [{"text", "done"}...]; boş dizi gizler.
func set_goals(goals: Array) -> void:
	for c in _goals.get_children():
		c.queue_free()
	for g in goals:
		var done := bool(g.get("done", false))
		var hb := UIK.hbox(6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(UIK.icon_rect("star", 16, UIK.C_GOLD if done else Color(0.5, 0.45, 0.4, 0.8)))
		var l := UIK.label(str(g.get("text", "")), 15, UIK.C_GREEN if done else UIK.C_TEXT)
		_outline(l, 4)
		hb.add_child(l)
		_goals.add_child(hb)
	_obj_box.visible = _obj_lbl.text != "" or not goals.is_empty()

## Vuruş sonucu yazısı (KOMBO!, MÜKEMMEL SAVUNMA!...)
func combat_text(text: String, c: Color = Color(1, 0.9, 0.6), t: float = 1.0) -> void:
	_ctext.text = text
	_ctext.add_theme_color_override("font_color", c)
	_ctext.modulate.a = 1.0
	_ctext_t = t
	_ctext.scale = Vector2(1.3, 1.3)
	var tw := _ctext.create_tween()
	tw.tween_property(_ctext, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Şerit duyuru: başlık + alt yazı, ~3.6 sn.
func banner(title: String, sub: String = "") -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	_banner_sub.visible = sub != ""
	_banner.visible = true
	_banner_t = 3.6
	_banner.modulate.a = 0.0

func hit_marker() -> void:
	_hitmark_t = 0.3
	_cross.queue_redraw()

## İlerleme çubuğu; `hint` altına küçük yazılır (`warn`: kırmızı uyarı).
func set_progress(title: String, frac: float, hint: String = "", warn: bool = false) -> void:
	if frac < 0.0:
		_progress_box.visible = false
		return
	_progress_box.visible = true
	_progress_title.text = title
	_progress_bar.value = frac * 100.0
	_progress_hint.text = hint
	_progress_hint.visible = hint != ""
	_progress_hint.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if warn else Color(1, 0.95, 0.8))

func damage_flash(strength: float = 0.35) -> void:
	_flash.color.a = clampf(maxf(_flash.color.a, strength), 0.0, 0.6)

func set_objective(text: String) -> void:
	_obj_lbl.text = text
	_obj_box.visible = text != "" or _goals.get_child_count() > 0

## Görev yeri işaretleri (ilki ana hedef). Boş dizi hepsini kaldırır.
func set_waypoints(marks: Array) -> void:
	_wp.set_marks(marks)

func big_message(title: String, sub: String = "", t: float = 3.0) -> void:
	_big.text = title
	_big_sub.text = sub
	_big_t = t
	_big.modulate.a = 1.0
	_big_sub.modulate.a = 1.0
	_big.scale = Vector2(1.15, 1.15)
	_big.pivot_offset = Vector2(500, 40)
	var tw := create_tween()
	tw.tween_property(_big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------------ pencereler
func is_ui_open() -> bool:
	return _modal != null

func _open_modal(kind: String, title: String, w: float = 820, h: float = 600) -> VBoxContainer:
	close_modal()
	var m := UIK.modal($Root, title, w, h)
	_modal = m["root"]
	_modal_kind = kind
	if not Net.online:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	touch.release_all()
	return m["box"]

func close_modal() -> void:
	Voice.stop("ui")
	if _modal:
		_modal.queue_free()
		_modal = null
		_modal_kind = ""
	get_tree().paused = false
	if player and player.has_method("recapture_mouse"):
		player.recapture_mouse()

## Diyalog: options = [[etiket, Callable], ...]
## Konuşanın portresi: okul arkadaşı adı, sahnedeki aynı adlı NPC'nin modeli ya da unvanı.
func _portrait_key(speaker: String) -> String:
	var low := speaker.to_lower()
	for c in DB.COMRADES:
		if low.begins_with(String(c["name"]).to_lower()):
			return String(c["name"]).to_lower()
	var sc := get_tree().current_scene
	var npcs = sc.get("npcs") if sc else null
	if typeof(npcs) == TYPE_DICTIONARY:
		for k in npcs:
			var a = npcs[k]
			if is_instance_valid(a) and a.display_name == speaker and a.body:
				return a.body.model_id
	for kw in [["doktore", "doctore"], ["lanista", "lanista"], ["prokonsül", "lanista"], ["filozof", "lanista"], ["nöbetçi", "guard"], ["silahtar", "guard"], ["hekim", "townsman"], ["aşçı", "townsman"], ["praeco", "townsman"]]:
		if low.find(kw[0]) >= 0:
			return kw[1]
	return ""

func dialog(speaker: String, text: String, options: Array = []) -> void:
	var box := _open_modal("dialog", "", 940, 0)
	Voice.speak(Voice.voice_for_name(speaker), text)
	var row := UIK.hbox(16)
	box.add_child(row)
	var tex := UIK.portrait(_portrait_key(speaker))
	if tex:
		var fr := UIK.portrait_frame(tex, 150)
		fr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(fr)
	var col := UIK.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var nm := UIK.label(speaker, 30, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	col.add_child(nm)
	var tl := UIK.label(text, 24, UIK.C_TEXT)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 900 - (172 if tex else 0)
	col.add_child(tl)
	box.add_child(UIK.vbox(4))
	if options.is_empty():
		options = [["Tamam", Callable()]]
	for o in options:
		var cb: Callable = o[1]
		box.add_child(UIK.button(o[0], func():
			close_modal()
			if cb.is_valid():
				cb.call(), 0, 52, 20))

func shop(title: String, greet: String, ids: Array) -> void:
	var box := _open_modal("shop", title, 900, 620)
	Voice.speak(Voice.voice_for_name(title), greet)
	var g := UIK.label(greet, 19, UIK.C_DIM)
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.custom_minimum_size.x = 860
	box.add_child(g)
	var money := UIK.label("", 22, UIK.C_GOLD)
	box.add_child(money)
	var sc := UIK.scroll(380)
	box.add_child(sc)
	var list := UIK.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var R := {}
	R["f"] = func():
		money.text = "Keseniz: %d denarius   ·   Seviye %d" % [int(Game.p["denarii"]), int(Game.p["level"])]
		for c in list.get_children():
			c.queue_free()
		for id in ids:
			var it := DB.item(id)
			var row := UIK.panel(8, Color(0.1, 0.07, 0.05, 0.9))
			var h := UIK.hbox(10)
			row.add_child(h)
			var info := UIK.vbox(0)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var locked := int(Game.p["level"]) < int(it.get("lv", 1))
			info.add_child(UIK.label(it["tr"] + ("   (Sv. %d)" % int(it["lv"]) if locked else ""), 21, Color(0.6, 0.55, 0.5) if locked else UIK.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
			info.add_child(UIK.label(UIK.item_stats_text(it), 16, UIK.C_GOLD))
			var d := UIK.label(it.get("desc", ""), 15, UIK.C_DIM)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size.x = 560
			info.add_child(d)
			h.add_child(info)
			var owned: bool = id in Game.p["owned"]
			var equipped: bool = Game.p.get(it["type"], "") == id
			var b: Button
			if owned:
				b = UIK.button("Kuşanıldı" if equipped else "Kuşan", func():
					Game.equip(id)
					Net.update_my_info()
					R["f"].call(), 150, 50, 18)
				b.disabled = equipped
			else:
				var cnt := int(Game.p["inventory"].get(id, 0))
				b = UIK.button("%d den." % int(it["price"]) + (" (%d)" % cnt if cnt > 0 else ""), func():
					var r := Game.buy(id)
					if r != "OK":
						toast(r, Color(1, 0.5, 0.4))
					else:
						toast("%s satın alındı" % it["tr"], Color(0.6, 1, 0.6))
						Net.update_my_info()
					R["f"].call(), 150, 50, 18)
				b.disabled = locked
			h.add_child(b)
			list.add_child(row)
	R["f"].call()
	box.add_child(UIK.button("Kapat", close_modal, 0, 50))

func open_pause() -> void:
	var box := _open_modal("pause", "DURAKLATILDI", 520, 0)
	box.add_child(UIK.label("%s  ·  %s" % [I18n.t(Game.day_name()), Game.time_text()], 20, UIK.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	if Net.online:
		box.add_child(UIK.label(("Oda kodu: %s" % Net.format_code(Net.room_code)) if Net.is_host() and Net.room_code != "" else "Co-op oturumundasın", 18, Color(0.7, 0.9, 1), HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UIK.button("Devam Et", close_modal))
	box.add_child(UIK.button("Karakter", func():
		close_modal()
		open_character()))
	box.add_child(UIK.button("Ayarlar", func():
		SettingsPanel.open($Root)))
	if Net.online:
		box.add_child(UIK.button("Hızlı Mesaj", _quick_chat))
	var sv := UIK.button("Kaydet", func():
		Game.save_game()
		close_modal())
	box.add_child(sv)
	box.add_child(UIK.button("Ana Menüye Dön", func():
		Game.save_game()
		close_modal()
		Net.leave()
		Game.goto_scene("res://scenes/main_menu.tscn")))

func _quick_chat() -> void:
	var box := _open_modal("chat", "HIZLI MESAJ", 520, 0)
	for t in ["Ave! Selam kardeşlerim!", "Buraya gelin!", "Yardım edin!", "Arenaya gidelim!", "İdman dövüşü yapalım mı?", "Yemek vakti!", "Uyuyorum, sabah görüşürüz."]:
		var text: String = t
		box.add_child(UIK.button(text, func():
			Net.send_chat(text)
			close_modal(), 0, 48, 18))
	box.add_child(UIK.button("Kapat", close_modal, 0, 48))

func open_character() -> void:
	var box := _open_modal("char", "", 980, 640)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(940, 540)
	box.add_child(tabs)
	var R := {}
	var stats_tab := UIK.vbox(8)
	stats_tab.name = "Nitelikler"
	tabs.add_child(stats_tab)
	var gear_tab := UIK.vbox(6)
	gear_tab.name = "Teçhizat"
	tabs.add_child(gear_tab)
	var bag_tab := UIK.vbox(6)
	bag_tab.name = "Çanta"
	tabs.add_child(bag_tab)
	var task_tab := UIK.vbox(6)
	task_tab.name = "Görevler"
	tabs.add_child(task_tab)
	var roster_tab := UIK.vbox(6)
	roster_tab.name = "Gladyatörler"
	tabs.add_child(roster_tab)
	R["f"] = func():
		for t in [stats_tab, gear_tab, bag_tab, task_tab, roster_tab]:
			for c in t.get_children():
				c.queue_free()
		var rf: Callable = R["f"]
		_fill_stats(stats_tab, rf)
		_fill_gear(gear_tab, rf)
		_fill_bag(bag_tab, rf)
		_fill_tasks(task_tab)
		_fill_roster(roster_tab)
	R["f"].call()
	box.add_child(UIK.button("Kapat", close_modal, 0, 50))

func _fill_stats(tab: VBoxContainer, rf: Callable) -> void:
	var p: Dictionary = Game.p
	var o: Dictionary = DB.ORIGINS.get(p["origin"], {})
	var sc := UIK.scroll(470)
	tab.add_child(sc)
	var t := UIK.vbox(8)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(t)
	var head := UIK.hbox(14)
	t.add_child(head)
	var ptex := UIK.portrait(String(o.get("model", "tiro")))
	if ptex:
		head.add_child(UIK.portrait_frame(ptex, 112))
	var hv := UIK.vbox(4)
	head.add_child(hv)
	hv.add_child(UIK.label("%s — %s, %s" % [p["name"], o.get("tr", ""), Game.rank_name()], 26, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	hv.add_child(UIK.label("Seviye %d   ·   TP %d / %d   ·   Şöhret %d   ·   Doktore'nin güveni %d/100" % [int(p["level"]), int(p["xp"]), DB.xp_needed(int(p["level"])), int(p["fame"]), int(p["trust"])], 18, UIK.C_DIM))
	hv.add_child(UIK.label("Galibiyet %d  ·  Mağlubiyet %d  ·  İdman zaferi %d  ·  Turnuva %d" % [int(p["wins"]), int(p["losses"]), int(p["spar_wins"]), p["tournaments_won"].size()], 18, UIK.C_DIM))
	if int(p["points"]) > 0:
		t.add_child(UIK.label("Dağıtılacak nitelik puanı: %d" % int(p["points"]), 20, UIK.C_GREEN))
	var names := {"str": ["Güç", "Hasar, ağır saldırı, taş kaldırma"], "agi": ["Çeviklik", "Saldırı hızı, dayanıklılık (stamina)"], "end": ["Dayanıklılık", "Azami can ve stamina"], "tec": ["Teknik", "Kalkan savunması, savuşturma"]}
	for k in ["str", "agi", "end", "tec"]:
		var row := UIK.hbox(10)
		var l := UIK.label("%s: %d" % [names[k][0], int(p[k])], 24, UIK.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.custom_minimum_size.x = 260
		row.add_child(l)
		var need := 20.0 + float(p[k]) * 8.0
		var b := UIK.bar(Color(0.5, 0.75, 0.4), 10, 160)
		b.max_value = need
		b.value = float(p["stat_xp"].get(k, 0.0))
		row.add_child(b)
		var d := UIK.label(names[k][1], 16, UIK.C_DIM)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(d)
		if int(p["points"]) > 0:
			var stat: String = k
			row.add_child(UIK.button("+", func():
				Game.spend_point(stat)
				rf.call(), 56, 44))
		t.add_child(row)
	t.add_child(UIK.label("Can %d  ·  Stamina %d  ·  Hasar %.0f  ·  Zırh %%%d  ·  Kalkan %%%d" % [int(Game.max_hp()), int(Game.max_stamina()), float(Game.weapon().get("dmg", 8)) * (1.0 + float(p["str"]) * 0.07), int(Game.damage_reduction() * 100), int(Game.block_factor() * 100)], 18, UIK.C_GOLD))
	var tip := UIK.label("Nitelikler kullandıkça gelişir: palusa vur (Güç), kaç ve zıpla (Çeviklik), koş ve çalış (Dayanıklılık), savuştur (Teknik).", 15, UIK.C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 880
	t.add_child(tip)
	# yetenekler: nitelik eşiğine ulaşınca kendiliğinden açılır
	t.add_child(UIK.label("Yetenekler", 22, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	for pk in DB.PERKS:
		var have := Game.has_perk(pk["id"])
		var pr := UIK.hbox(8)
		pr.add_child(UIK.icon_rect("star", 18, UIK.C_GOLD if have else Color(0.45, 0.4, 0.36)))
		var nl := UIK.label(String(pk["tr"]), 18, UIK.C_GREEN if have else UIK.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		nl.custom_minimum_size.x = 190
		pr.add_child(nl)
		var req := UIK.label("%s %d" % [DB.STAT_TR[pk["stat"]], int(pk["lv"])], 15, UIK.C_GREEN if have else UIK.C_DIM)
		req.custom_minimum_size.x = 120
		pr.add_child(req)
		var dl := UIK.label(String(pk["desc"]), 15, UIK.C_TEXT if have else UIK.C_DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 540
		pr.add_child(dl)
		t.add_child(pr)

const ROUTINE_TR := {"sleep": "Uyuyor", "line": "Yoklamada", "spar": "İdman dövüşünde", "palus": "Palusa vuruyor", "stone": "Taş kaldırıyor", "run": "Koşuyor", "eat": "Yemekte", "mill": "Değirmende", "horses": "Atlara bakıyor", "chat": "Sohbet ediyor", "rest": "Dinleniyor"}

## Okul arkadaşları: portre, sınıf, seviye, can, şu anki işi ve nitelik çubukları.
func _fill_roster(t: VBoxContainer) -> void:
	var sc := UIK.scroll(470)
	t.add_child(sc)
	var list := UIK.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var live: Array = []
	var scn := get_tree().current_scene
	if scn and scn.get("comrades") != null:
		live = scn.get("comrades")
	for i in DB.COMRADES.size():
		var c: Dictionary = DB.COMRADES[i]
		var node = live[i] if i < live.size() and is_instance_valid(live[i]) else null
		var card := UIK.panel(8, Color(0.1, 0.07, 0.05, 0.85))
		list.add_child(card)
		var row := UIK.hbox(14)
		card.add_child(row)
		var tex := UIK.portrait(String(c["name"]).to_lower())
		if tex:
			row.add_child(UIK.portrait_frame(tex, 96))
		var v := UIK.vbox(3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var lv := int(node.level) if node else int(c["lv"])
		v.add_child(UIK.label("%s  ·  %s  ·  Sv. %d" % [c["name"], c["class"], lv], 22, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
		var info := String(c["origin"])
		if node:
			info += "   ·   Can %d/%d" % [int(node.hp), int(node.max_hp)]
			var r := String(node.get("routine"))
			if node.get("sleeping"):
				r = "sleep"
			if ROUTINE_TR.has(r):
				info += "   ·   " + String(ROUTINE_TR[r])
		v.add_child(UIK.label(info, 16, UIK.C_DIM))
		var bars := UIK.hbox(12)
		v.add_child(bars)
		var keys := ["str", "agi", "end", "tec"]
		for k in 4:
			var hb := UIK.hbox(4)
			var nl := UIK.label("%s %d" % [String(DB.STAT_TR[keys[k]]).substr(0, 3), int(c["stats"][k])], 15, UIK.C_TEXT)
			nl.custom_minimum_size.x = 64
			hb.add_child(nl)
			var b := UIK.bar(Color(0.78, 0.58, 0.3), 8, 110)
			b.max_value = 10
			b.value = int(c["stats"][k])
			hb.add_child(b)
			bars.add_child(hb)
	var note := UIK.label("Ludus yönetimi (kadro, eğitim programı, arena kayıtları) bir sonraki adımda geliyor.", 15, UIK.C_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 880
	list.add_child(note)

func _fill_gear(t: VBoxContainer, rf: Callable) -> void:
	var sc := UIK.scroll(440)
	t.add_child(sc)
	var list := UIK.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for type_name in [["weapon", "Silah"], ["shield", "Kalkan"], ["armor", "Zırh"]]:
		list.add_child(UIK.label(type_name[1], 22, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
		for id in Game.p["owned"]:
			var it := DB.item(id)
			if it.get("type", "") != type_name[0]:
				continue
			var row := UIK.hbox(10)
			var info := UIK.label("%s   —   %s" % [it["tr"], UIK.item_stats_text(it)], 18)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			var equipped: bool = Game.p[type_name[0]] == id
			var iid: String = id
			var b := UIK.button("Kuşanıldı" if equipped else "Kuşan", func():
				Game.equip(iid)
				Net.update_my_info()
				if player and player.has_method("refresh_gear"):
					player.refresh_gear()
				rf.call(), 150, 44, 18)
			b.disabled = equipped
			row.add_child(b)
			list.add_child(row)

func _fill_bag(t: VBoxContainer, rf: Callable) -> void:
	var inv: Dictionary = Game.p["inventory"]
	if inv.is_empty():
		t.add_child(UIK.label("Çantan boş. Agora'daki tezgâhlardan yiyecek ve ilaç alabilirsin.", 20, UIK.C_DIM))
		return
	for id in inv.keys():
		var it := DB.item(id)
		var row := UIK.hbox(10)
		var l := UIK.label("%s  x%d   —   %s" % [it["tr"], int(inv[id]), UIK.item_stats_text(it)], 20)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var iid: String = id
		row.add_child(UIK.button("Kullan", func():
			Game.use_item(iid)
			rf.call(), 140, 44, 18))
		t.add_child(row)

func _fill_tasks(t: VBoxContainer) -> void:
	t.add_child(UIK.label("Doktore'nin bugünkü emirleri", 24, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	for task in Game.p.get("tasks", []):
		var done: bool = task["done"]
		t.add_child(UIK.label(("✔ " if done else "• ") + "%s   (%d/%d)" % [task["text"], int(task["prog"]), int(task["goal"])], 21, UIK.C_GREEN if done else UIK.C_TEXT))
	t.add_child(HSeparator.new())
	t.add_child(UIK.label("Günlük düzen", 22, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	t.add_child(UIK.label("07:00 İçtima (avluda sıraya gir) · 08-12 İdman · 12-13 Öğle yemeği\n13-18 Çalışma / serbest idman · 18-19 Akşam yemeği · 22:00 Uyku", 17, UIK.C_DIM))
	t.add_child(UIK.label("Turnuvalar her 3 günde bir yapılır (Gün 3, 6, 9...). Lanista ile konuş.", 17, UIK.C_DIM))
	var nxt := ""
	for tr in DB.TOURNAMENTS:
		if not (tr["id"] in Game.p["tournaments_won"]):
			nxt = "Sıradaki hedef: %s (Seviye %d)" % [tr["tr"], int(tr["lv"])]
			break
	if nxt != "":
		t.add_child(UIK.label(nxt, 19, Color(1, 0.75, 0.5)))
