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
var _toasts: VBoxContainer
var _sub: RichTextLabel
var _sub_t := 0.0
var _prompt: Label
var _cross: Control
var _hitmark_t := 0.0
var _target_box: Control
var _target_name: Label
var _target_bar: ProgressBar
var _target_t := 0.0
var _progress_box: Control
var _progress_title: Label
var _progress_bar: ProgressBar
var _progress_hint: Label
var _flash: ColorRect
var _vignette: TextureRect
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
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.7, 0.05, 0.02, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

func _build_status(root: Control) -> void:
	var p := UIK.panel(10, Color(0.05, 0.04, 0.03, 0.55))
	p.position = Vector2(14, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	var v := UIK.vbox(4)
	p.add_child(v)
	_name_lbl = UIK.label("", 18, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(_name_lbl)
	var r1 := UIK.hbox(6)
	r1.add_child(UIK.icon_rect("heart", 22, Color(0.95, 0.3, 0.25)))
	_hp = UIK.bar(Color(0.72, 0.1, 0.06), 18, 230)
	r1.add_child(_hp)
	_hp_txt = UIK.label("", 15, UIK.C_TEXT)
	r1.add_child(_hp_txt)
	v.add_child(r1)
	var r2 := UIK.hbox(6)
	r2.add_child(UIK.icon_rect("stamina", 22, Color(1, 0.85, 0.3)))
	_st = UIK.bar(Color(0.85, 0.7, 0.18), 12, 230)
	r2.add_child(_st)
	v.add_child(r2)
	var r3 := UIK.hbox(6)
	r3.add_child(UIK.icon_rect("star", 18, UIK.C_GOLD))
	_xp = UIK.bar(Color(0.95, 0.75, 0.3), 6, 230)
	r3.add_child(_xp)
	v.add_child(r3)
	var needs := UIK.hbox(10)
	for n in [["hunger", Color(0.9, 0.62, 0.3)], ["energy", Color(0.55, 0.7, 1.0)], ["bladder", Color(0.5, 0.85, 0.95)]]:
		var hb := UIK.hbox(3)
		hb.add_child(UIK.icon_rect(n[0], 18, n[1]))
		var b := UIK.bar(n[1].darkened(0.25), 8, 60)
		hb.add_child(b)
		_need_bars[n[0]] = b
		needs.add_child(hb)
	v.add_child(needs)
	_players_lbl = UIK.label("", 15, Color(0.7, 0.9, 1.0))
	v.add_child(_players_lbl)

func _build_clock(root: Control) -> void:
	var box := UIK.vbox(2)
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-330, 12)
	box.custom_minimum_size.x = 316
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var top := UIK.hbox(8)
	top.alignment = BoxContainer.ALIGNMENT_END
	_money_lbl = UIK.label("", 20, UIK.C_GOLD)
	top.add_child(UIK.icon_rect("coin", 22, UIK.C_GOLD))
	top.add_child(_money_lbl)
	var b1 := _icon_button("helmet", open_character)
	var b2 := _icon_button("menu", open_pause)
	top.add_child(b1)
	top.add_child(b2)
	box.add_child(top)
	_time_lbl = UIK.label("", 24, UIK.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	box.add_child(_time_lbl)
	_phase_lbl = UIK.label("", 17, UIK.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	box.add_child(_phase_lbl)
	_obj_lbl = UIK.label("", 16, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_RIGHT)
	_obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_lbl.custom_minimum_size.x = 316
	box.add_child(_obj_lbl)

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

	_target_box = UIK.vbox(2)
	_target_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_box.position = Vector2(-170, 150)
	_target_box.custom_minimum_size.x = 340
	_target_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_name = UIK.label("", 18, Color(1, 0.8, 0.7), HORIZONTAL_ALIGNMENT_CENTER, true)
	_target_box.add_child(_target_name)
	_target_bar = UIK.bar(Color(0.75, 0.12, 0.08), 10, 340)
	_target_box.add_child(_target_bar)
	_target_box.visible = false
	root.add_child(_target_box)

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
	_money_lbl.text = str(int(p["denarii"]))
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
	_time_lbl.text = "%s  %s" % [Game.day_name(), Game.time_text()]
	_phase_lbl.text = Game.phase_text() + ("  ·  TURNUVA GÜNÜ" if Game.is_tournament_day() else "")
	var hp_frac := float(p["hp"]) / Game.max_hp()
	var low := clampf((0.35 - hp_frac) / 0.35, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
	_vignette.modulate.a = lerpf(_vignette.modulate.a, low * pulse, minf(1.0, delta * 5.0))
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.6)
	if _sub_t > 0.0:
		_sub_t -= delta
		if _sub_t <= 0.0:
			_sub.visible = false
	if _target_t > 0.0:
		_target_t -= delta
		if _target_t <= 0.0:
			_target_box.visible = false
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
	_sub.text = "[center][b][color=#f0c060]%s:[/color][/b] %s[/center]" % [speaker, text] if speaker != "" else "[center]%s[/center]" % text
	_sub.visible = true
	_sub_t = t

func set_prompt(text: String) -> void:
	_prompt.text = ("[E] " + text) if (text != "" and not touch.visible) else text
	touch.set_interact_visible(text != "")

func set_target(tname: String, frac: float) -> void:
	_target_box.visible = true
	_target_name.text = tname
	_target_bar.value = clampf(frac, 0.0, 1.0) * 100.0
	_target_t = 3.0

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
func dialog(speaker: String, text: String, options: Array = []) -> void:
	var box := _open_modal("dialog", "", 860, 0)
	Voice.speak(Voice.voice_for_name(speaker), text)
	var nm := UIK.label(speaker, 30, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	box.add_child(nm)
	var tl := UIK.label(text, 24, UIK.C_TEXT)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 820
	box.add_child(tl)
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
	box.add_child(UIK.label("%s  ·  %s" % [Game.day_name(), Game.time_text()], 20, UIK.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	if Net.online:
		var ips := ", ".join(Net.local_ips())
		box.add_child(UIK.label(("Oda IP: %s" % ips) if Net.is_host() else "Co-op oturumundasın", 18, Color(0.7, 0.9, 1), HORIZONTAL_ALIGNMENT_CENTER))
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
	R["f"] = func():
		for t in [stats_tab, gear_tab, bag_tab, task_tab]:
			for c in t.get_children():
				c.queue_free()
		var rf: Callable = R["f"]
		_fill_stats(stats_tab, rf)
		_fill_gear(gear_tab, rf)
		_fill_bag(bag_tab, rf)
		_fill_tasks(task_tab)
	R["f"].call()
	box.add_child(UIK.button("Kapat", close_modal, 0, 50))

func _fill_stats(t: VBoxContainer, rf: Callable) -> void:
	var p: Dictionary = Game.p
	var o: Dictionary = DB.ORIGINS.get(p["origin"], {})
	t.add_child(UIK.label("%s — %s, %s" % [p["name"], o.get("tr", ""), Game.rank_name()], 26, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	t.add_child(UIK.label("Seviye %d   ·   TP %d / %d   ·   Şöhret %d   ·   Doktore'nin güveni %d/100" % [int(p["level"]), int(p["xp"]), DB.xp_needed(int(p["level"])), int(p["fame"]), int(p["trust"])], 18, UIK.C_DIM))
	t.add_child(UIK.label("Galibiyet %d  ·  Mağlubiyet %d  ·  İdman zaferi %d  ·  Turnuva %d" % [int(p["wins"]), int(p["losses"]), int(p["spar_wins"]), p["tournaments_won"].size()], 18, UIK.C_DIM))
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
	tip.custom_minimum_size.x = 900
	t.add_child(tip)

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
