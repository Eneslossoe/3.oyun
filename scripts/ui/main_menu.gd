extends Node3D
## LOSSO-I LUDUS ana menüsü — canlı 3B lobi:
## arena vitrini (seyirci, dalgalanan sancaklar, meşaleler, toz), kumda idman dövüşü yapan iki
## gladyatör, tribünde arkası dönük duran oyuncunun gladyatörü ve yavaş süzülen sinematik kamera.
## Bölümler: Hızlı Oyun, Çok Oyunculu, Gladyatörler, Ekipman, Mağaza, Ödüller, Ayarlar, Çıkış.

const A0 := 26.0 # arena.gd ile aynı
const B0 := 18.0
const PODIUM_H := 3.6
const HERO_ANG := -24.0 # kahramanın podyumdaki yeri (derece): batan güneşe karşı bakar
const STAGE_HERO := Vector3(13.0, 0.0, 7.5)
const STAGE_CAM := Vector3(11.44, 1.24, 5.42)
const SHOW_HOUR := 17.75
## Seçim sahnesinde kahramanın ekranda sola kayması (m): panellere yer açar.
const STAGE_SHIFT := {"stage": 0.39, "stage_eq": 0.26, "stage_left": 1.27}
const TABS := [["glad", "Gladyatörler"], ["equip", "Ekipman"], ["arena", "Arena"], ["shop", "Mağaza"], ["rewards", "Ödüller"]]

var ui: Control
var safe: Control
var root_ui: Control
var panel: Control
var cam: Camera3D
var arena: Node3D
var hero: Humanoid
var _hero_key := ""
var _drag_yaw := 0.0
var _screen := "lobby"
var _cam_mode := "lobby"
var duel_c := Vector3.ZERO
var _t := 0.0
var _fade: ColorRect
var _toasts: VBoxContainer
var _wallet_lbl: Label
var _countdown: Label
var _sel_class := ""
var _equip_slot := "weapon"
var _shop_tab := "weapon"
var _locked_img: TextureRect
# idman dövüşü
var duel: Array[Humanoid] = []
var _duel_t := 2.0
var _duel_ang := 0.4
var _duel_walk := 0.0
var _trainees: Array[Humanoid] = []
var _train_t := 1.0
# co-op
var _lobby_list: VBoxContainer
var _lobby_status: Label
var _lan_box: VBoxContainer
var _ip_edit: LineEdit
var _origin := "trak"


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Game.has_save():
		Game.load_game()
	_sel_class = String(Game.p.get("class", "murmillo")) if Game.has_save() else "murmillo"
	_build_scene()
	_build_ui()
	Game.crumb("ana menü")
	if not Game.last_crash.is_empty():
		_show_lobby()
		_show_crash()
	else:
		_show_lobby()
	Sfx.play_music("menu", 1.5, -8.0)
	Sfx.stop_amb("", 1.0)
	Sfx.amb("fire", -16.0, 2.0)
	Net.players_changed.connect(_refresh_lobby)
	Net.lan_list_changed.connect(_refresh_lan)
	Net.joined_ok.connect(func(): _show_lobby_room(false))
	Net.join_failed.connect(func(r):
		if _lobby_status and is_instance_valid(_lobby_status):
			_lobby_status.text = r)
	Services.message.connect(func(t: String, ok: bool): _toast(t, Color(0.6, 1, 0.6) if ok else Color(1, 0.6, 0.45)))
	Game.notify.connect(func(t: String, c: Color): _toast(t, c))
	Game.stats_changed.connect(_refresh_wallet)
	Meta.changed.connect(_on_meta_changed)
	Services.changed.connect(_on_meta_changed)

# ================================================================== 3B sahne

func _hero_lobby_pos() -> Vector3:
	var a := deg_to_rad(HERO_ANG)
	return Vector3(cos(a) * (A0 + 0.62), PODIUM_H, sin(a) * (B0 + 0.62))


func _lobby_basis() -> Array:
	var hp := _hero_lobby_pos()
	var out := Vector3(hp.x, 0, hp.z).normalized()
	var right := (-out).cross(Vector3.UP).normalized()
	return [hp, out, right]


func _build_scene() -> void:
	var lb := _lobby_basis()
	var hp: Vector3 = lb[0]
	var out: Vector3 = lb[1]
	var right: Vector3 = lb[2]
	arena = load("res://scripts/world/arena.gd").new()
	arena.name = "Arena"
	arena.set_meta("showcase", SHOW_HOUR)
	duel_c = hp - out * 10.0 + right * 5.5
	duel_c.y = 0.0
	arena.set("crowd_hole", hp + out * 2.4 + right * 0.6)
	arena.set("crowd_hole_r", 5.5)
	add_child(arena)
	_grade(arena.get("env"))
	# tribün önü: kahramanın yanında sıra, kalkan, kılıç, amfora ve mangal
	var wood := B.mat("wood", 0.5)
	# ahşap sıra: uzun kenarı sağa doğru; üstünde kılıç, önüne yaslı kalkan
	var bench_p := hp + right * 2.3 - out * 0.7
	var bench_r := atan2(-right.z, right.x)
	B.box(arena, Vector3(1.6, 0.46, 0.5), bench_p + Vector3(0, 0.23, 0), wood, false, bench_r)
	var sc := B.prop(arena, "scutum", bench_p + out * 0.36 + right * 0.25, atan2(out.x, out.z), 0.62, "none")
	sc.rotation.x = deg_to_rad(-16)
	var gl := B.prop(arena, "gladius", bench_p + Vector3(0, 0.48, 0) - right * 0.35, 0.0, 0.85, "none")
	gl.rotation = Vector3(0, bench_r + 0.25, deg_to_rad(90))
	B.prop(arena, "amphorae", hp - right * 2.2 + out * 0.9, 0.6, 0.9, "none")
	var br_p := hp + right * 3.6 - out * 0.9
	B.prop(arena, "brazier", br_p, 0.0, 0.9, "none")
	B.fire(arena, br_p + Vector3(0, 0.78, 0), 0.9)
	var br2 := hp - right * 4.5 - out * 0.2
	B.prop(arena, "brazier", br2, 0.0, 0.9, "none")
	B.fire(arena, br2 + Vector3(0, 0.78, 0), 0.9)
	# mızrak (sırığa yaslı)
	var spear := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.022
	cm.height = 2.4
	spear.mesh = cm
	spear.material_override = wood
	arena.add_child(spear)
	spear.position = hp + right * 2.75 - out * 0.35 + Vector3(0, 1.15, 0)
	spear.rotation = Vector3(0, atan2(right.x, right.z), deg_to_rad(-9))
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.045
	tm.height = 0.28
	tip.mesh = tm
	tip.material_override = B.mat("marble", 0.5, Color(0.6, 0.6, 0.62))
	tip.position = Vector3(0, 1.32, 0)
	spear.add_child(tip)
	# gladyatör seçim sahnesi (kumda): silah rafı, zırh askısı, sandıklar, talim direği
	var sh := STAGE_HERO
	var to_cam := (STAGE_CAM - sh)
	to_cam.y = 0
	to_cam = to_cam.normalized()
	var s_right := to_cam.cross(Vector3.UP).normalized() * -1.0
	B.prop(arena, "weaponrack", sh - s_right * 2.6 - to_cam * 1.8, atan2(to_cam.x, to_cam.z), 1.0, "none")
	B.prop(arena, "armorstand", sh + s_right * 2.5 - to_cam * 1.5, atan2(to_cam.x, to_cam.z) - 0.4, 1.0, "none")
	B.prop(arena, "crates", sh + s_right * 3.4 - to_cam * 0.2, 0.5, 1.0, "none")
	B.prop(arena, "amphorae", sh - s_right * 3.6 - to_cam * 0.4, 1.2, 1.0, "none")
	var sbr := sh + s_right * 1.6 - to_cam * 4.2
	B.prop(arena, "brazier", sbr, 0.0, 1.0, "none")
	B.fire(arena, sbr + Vector3(0, 0.85, 0), 1.0)
	for i in 2:
		var pp := sh - s_right * (1.8 - i * 4.6) - to_cam * (6.5 + i * 1.2)
		B.prop(arena, "palus", pp, 0.0, 1.0, "none")
		var tr := Humanoid.new()
		arena.add_child(tr)
		tr.setup("tiro" if i == 0 else "murmillo")
		var tpos := pp + (STAGE_CAM - pp).normalized() * 1.1
		tpos.y = 0
		tr.position = tpos
		var d := pp - tpos
		tr.rotation.y = atan2(-d.x, -d.z)
		tr.hold_weapon(Gear.weapon("rudis"))
		tr.play("combat_idle")
		_trainees.append(tr)
	# idman dövüşü
	for i in 2:
		var g := Humanoid.new()
		arena.add_child(g)
		g.setup("murmillo" if i == 0 else "hoplo")
		g.hold_weapon(Gear.weapon("gladius" if i == 0 else "spatha"))
		g.hold_shield(Gear.shield("scutum" if i == 0 else "aspis"))
		g.play("combat_idle")
		duel.append(g)
	_place_duel()
	cam = Camera3D.new()
	cam.fov = 52
	add_child(cam)
	cam.current = true
	Fx.motes(cam, 90)
	_apply_cam(true)


## Vitrin için sıcak, sinematik renk ayarı (altın saat).
func _grade(e: Dictionary) -> void:
	if e.is_empty() or not e.has("env"):
		return
	var en: Environment = e["env"]
	en.adjustment_enabled = true
	en.adjustment_saturation = 1.1
	en.adjustment_contrast = 1.06
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(0.0, 0.0, 0.01))
	g.set_offset(1, 1.0)
	g.set_color(1, Color(1.0, 0.96, 0.88))
	g.add_point(0.5, Color(0.55, 0.47, 0.39))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.width = 256
	en.adjustment_color_correction = gt
	if en.fog_enabled:
		en.fog_light_color = en.fog_light_color.lerp(Color(0.95, 0.7, 0.45), 0.5)


func _place_duel() -> void:
	var dir := Vector3(cos(_duel_ang), 0, sin(_duel_ang))
	for i in 2:
		var g := duel[i]
		var sgn := -1.0 if i == 0 else 1.0
		g.position = duel_c + dir * 1.05 * sgn
		var d := -dir * sgn
		g.rotation.y = atan2(-d.x, -d.z)

# ------------------------------------------------------------------ kahraman (önde duran gladyatör)

## Gösterilecek görünüm: [model, ton, silah, kalkan, boya, sınıf]
func _hero_look() -> Array:
	var cls := _sel_class if _screen == "glad" else String(Game.p.get("class", "tiro"))
	if not Game.has_save():
		if _screen != "glad":
			cls = "murmillo"
		var c: Dictionary = DB.CLASSES.get(cls, DB.CLASSES["murmillo"])
		return [String(c.get("model", "")), Color.WHITE, String(c.get("weapon", "gladius")), String(c.get("shield", "scutum")), Color.WHITE, cls]
	if _cam_mode == "lobby" and cls == "tiro":
		# lobide acemi yerine arenanın simgesi Murmillo durur
		return ["murmillo", Color.WHITE, "gladius", "scutum", Game.look_color("costume"), "murmillo"]
	var own := cls == String(Game.p.get("class", "tiro"))
	if own:
		var bm := Game.body_model()
		return [bm[0], bm[1], Game.eq_weapon(), Game.eq_shield(), Game.look_color("costume"), cls]
	# başka sınıf: o sınıfın gövdesi + oyuncunun kendi teçhizatı (seçince olacağı gibi)
	var bm2 := Game.body_model_for(cls, String(Game.p.get("armor", "rags")))
	if String(DB.CLASSES.get(cls, {}).get("model", "")) == "":
		bm2 = ["", Color.WHITE]
	return [bm2[0], bm2[1], Game.eq_weapon(), Game.eq_shield(), Game.look_color("costume"), cls]


func _refresh_hero() -> void:
	var lk := _hero_look()
	var key := str(lk) + Game.look_key() + ("L" if _cam_mode == "lobby" else "S")
	if key == _hero_key and hero and is_instance_valid(hero):
		_position_hero()
		return
	_hero_key = key
	if hero and is_instance_valid(hero):
		hero.queue_free()
	hero = null
	if _locked_img and is_instance_valid(_locked_img):
		_locked_img.visible = false
	if String(lk[0]) == "":
		return
	hero = Humanoid.new()
	arena.add_child(hero)
	hero.setup(lk[0], lk[1])
	hero.set_dye(lk[4])
	var w := String(lk[2])
	var s := String(lk[3])
	if w != "" and w != "fists":
		hero.hold_weapon(Gear.weapon(w, Game.look_color("weapon_finish") if Game.has_save() else Color.WHITE))
	if s != "" and s != "none":
		hero.hold_shield(Gear.shield(s, false, Game.look_color("shield_paint") if Game.has_save() else Color.WHITE))
	hero.play("breath" if _cam_mode == "lobby" else "idle")
	_position_hero()


func _position_hero() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if _cam_mode == "lobby":
		var hp := _hero_lobby_pos()
		hero.position = hp
		var d := duel_c - hp
		hero.rotation.y = atan2(-d.x, -d.z) + 0.25
	else:
		hero.position = STAGE_HERO
		var d2 := STAGE_CAM - STAGE_HERO
		hero.rotation.y = atan2(-d2.x, -d2.z) + 0.18 + _drag_yaw

# ------------------------------------------------------------------ kamera

func _cam_target(t: float) -> Array:
	if _cam_mode == "lobby":
		var lb := _lobby_basis()
		var hp: Vector3 = lb[0]
		var out: Vector3 = lb[1]
		var right: Vector3 = lb[2]
		var pos := hp + out * 2.0 + Vector3.UP * 2.05 + right * 0.35
		pos += right * sin(t * 0.07) * 0.22 + Vector3.UP * sin(t * 0.11) * 0.06 + out * sin(t * 0.05) * 0.18
		var look := hp - out * 10.0 + right * (1.8 + sin(t * 0.045) * 0.7) + Vector3.UP * (2.05 - 2.8)
		return [pos, look]
	var to_cam := STAGE_CAM - STAGE_HERO
	to_cam.y = 0
	to_cam = to_cam.normalized()
	var side := to_cam.cross(Vector3.UP).normalized()
	# kameranın sağı = -side; ikisini birlikte kaydırınca kahraman ekranda sola kayar
	var sh: float = STAGE_SHIFT.get(_cam_mode, 0.45)
	var pos2 := STAGE_CAM - side * sh
	var look2 := STAGE_HERO + Vector3(0, 0.98, 0) - side * sh
	pos2 += side * sin(t * 0.1) * 0.08 + Vector3.UP * sin(t * 0.13) * 0.03
	return [pos2, look2]


func _apply_cam(snap: bool) -> void:
	var tg := _cam_target(_t)
	var p: Vector3 = tg[0]
	var l: Vector3 = tg[1]
	if snap:
		cam.position = p
		cam.set_meta("look", l)
	else:
		var k := 0.06
		cam.position = cam.position.lerp(p, k)
		cam.set_meta("look", (cam.get_meta("look", l) as Vector3).lerp(l, k))
	cam.look_at(cam.get_meta("look"), Vector3.UP)


## Kamera kipini değiştir; lobi <-> seçim sahnesi arasında kararıp geçer.
func _set_cam_mode(m: String) -> void:
	if m == _cam_mode:
		_refresh_hero()
		return
	var far := (m == "lobby") != (_cam_mode == "lobby")
	if far:
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.18)
		tw.tween_callback(func():
			_cam_mode = m
			_refresh_hero()
			_apply_cam(true))
		tw.tween_property(_fade, "color:a", 0.0, 0.3)
	else:
		_cam_mode = m
		_refresh_hero()


func _process(delta: float) -> void:
	_t += delta
	_apply_cam(false)
	_position_hero()
	_update_duel(delta)
	_update_trainees(delta)
	if _countdown and is_instance_valid(_countdown):
		var s := Meta.seconds_to_next_day()
		_countdown.text = ("%s: %02d:%02d:%02d" % [I18n.t("Sonraki ödül"), s / 3600, (s / 60) % 60, s % 60]) if s >= 0 else ""

# ------------------------------------------------------------------ idman dövüşü (koreografi)

func _update_duel(delta: float) -> void:
	if duel.size() < 2:
		return
	_duel_t -= delta
	if _duel_walk > 0.0:
		_duel_walk -= delta
		_duel_ang += delta * 0.35
		_place_duel()
		if _duel_walk <= 0.0:
			for g in duel:
				g.play("combat_idle", 0.25)
	if _duel_t > 0.0:
		return
	if randf() < 0.28:
		# çember çiz: iki dövüşçü birbirini kollayarak yan adım
		_duel_walk = randf_range(1.2, 2.2)
		for g in duel:
			g.play("fight_walk", 0.25, 0.7)
		_duel_t = _duel_walk + randf_range(0.6, 1.2)
		return
	var ai := randi() % 2
	var a := duel[ai]
	var d := duel[1 - ai]
	var anims := ["attack", "slash", "sword_attack", "heavy"]
	var an: String = anims[randi() % anims.size()]
	var heavy := an == "heavy"
	var windup := 0.75 if heavy else 0.5
	var spd := clampf(a.anim_length(an) * 0.45 / windup, 0.6, 2.0)
	a.play_once(an, "combat_idle", 0.12, spd)
	if heavy:
		Sfx.play_at("grunt", a.global_position + Vector3.UP * 1.6, -8.0, 40.0, 6.0)
	var roll := randf()
	var outcome := "block" if roll < 0.68 else ("hit" if roll < 0.86 else "dodge")
	var tw := create_tween()
	tw.tween_interval(maxf(0.05, windup - 0.22))
	tw.tween_callback(func():
		if outcome == "block":
			d.play_once("block", "combat_idle", 0.08, 1.3)
		elif outcome == "dodge":
			d.play_once("roll", "combat_idle", 0.1, 1.4) if d.has_anim("roll") else null)
	tw.tween_interval(0.22)
	tw.tween_callback(func(): _duel_impact(a, d, outcome, heavy))
	_duel_t = windup + randf_range(0.9, 1.8)


func _duel_impact(a: Humanoid, d: Humanoid, outcome: String, heavy: bool) -> void:
	if not is_instance_valid(a) or not is_instance_valid(d):
		return
	var n := a.global_position - d.global_position
	n.y = 0
	n = n.normalized()
	var core := d.global_position + Vector3(0, 1.3, 0) + n * 0.35
	var st := 1.4 if heavy else 1.0
	var cr: Node = arena.get("crowd")
	var ca: Node = arena.get("crowd_audio")
	match outcome:
		"block":
			Fx.sparks(core + n * 0.1, n, st)
			Sfx.play_at("block" if not heavy else "clang", core, -4.0, 45.0, 7.0)
			d.flinch(-n, "torso", 0.3 * st)
			if heavy and cr:
				cr.call("cheer", 0.35)
		"hit":
			Fx.dust(d.global_position + Vector3(0, 0.1, 0), 0.8)
			Sfx.play_at("flesh_hit", core, -6.0, 45.0, 7.0)
			d.flinch(-n, "torso", 1.0 * st)
			d.play_once("hit", "combat_idle", 0.08, 1.2)
			if cr:
				cr.call("cheer", 0.7)
			if ca:
				ca.call("bump", 0.35)
				ca.call("play", "cheer", -14.0)
		_:
			Sfx.play_at("swing", core, -8.0, 40.0, 6.0)
			Fx.dust(d.global_position, 0.6)


func _update_trainees(delta: float) -> void:
	_train_t -= delta
	if _train_t > 0.0 or _trainees.is_empty():
		return
	_train_t = randf_range(0.9, 1.7)
	var t: Humanoid = _trainees[randi() % _trainees.size()]
	if is_instance_valid(t):
		t.play_once(["attack", "slash", "sword_attack"][randi() % 3], "combat_idle", 0.12, 1.0)
		var tw := create_tween()
		tw.tween_interval(0.42)
		tw.tween_callback(func(): Sfx.play_at("wood_hit", t.global_position + Vector3.UP * 1.2, -10.0, 25.0, 4.0))

# ------------------------------------------------------------------ sürükleyerek döndürme

func _unhandled_input(e: InputEvent) -> void:
	if _cam_mode == "lobby":
		return
	if e is InputEventScreenDrag:
		_drag_yaw += (e as InputEventScreenDrag).relative.x * 0.012
	elif e is InputEventMouseMotion and not Game.is_mobile() and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_drag_yaw += (e as InputEventMouseMotion).relative.x * 0.012

# ================================================================== arayüz iskeleti

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.theme = UIK.theme()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	# okunabilirlik için kenar karartmaları (sol ve alt)
	var vg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.55))
	gr.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(0.42, 0.5)
	vg.texture = gt
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(vg)
	safe = Control.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(safe)
	get_viewport().size_changed.connect(_apply_safe)
	_apply_safe()
	root_ui = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(root_ui)
	_toasts = UIK.vbox(4)
	_toasts.custom_minimum_size = Vector2(640, 0)
	_put(_toasts, 0.5, 1.0, 0, -150, 640, 0)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_toasts)
	var fl := CanvasLayer.new()
	fl.layer = 50
	add_child(fl)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(_fade)
	_locked_img = TextureRect.new()
	_locked_img.visible = false


func _apply_safe() -> void:
	var m := Vector4.ZERO
	if Game.is_mobile():
		var win := DisplayServer.window_get_size()
		var sa := DisplayServer.get_display_safe_area()
		if win.x > 0 and sa.size.x > 0:
			var k := get_viewport().get_visible_rect().size / Vector2(win)
			m = Vector4(clampf(sa.position.x * k.x, 0, 90), clampf(sa.position.y * k.y, 0, 90),
				clampf((win.x - sa.end.x) * k.x, 0, 90), clampf((win.y - sa.end.y) * k.y, 0, 90))
	safe.offset_left = m.x
	safe.offset_top = m.y
	safe.offset_right = -m.z
	safe.offset_bottom = -m.w


func _clear_all() -> void:
	panel = null
	_countdown = null
	_wallet_lbl = null
	for c in root_ui.get_children():
		c.queue_free()


func _toast(text: String, c: Color = Color.WHITE) -> void:
	var l := UIK.label(text, 21, c, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 640
	_toasts.add_child(l)
	while _toasts.get_child_count() > 3:
		_toasts.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _refresh_wallet() -> void:
	if _wallet_lbl and is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = LUX.fmt_money(int(Game.p.get("denarii", 0))) if Game.has_save() else "—"


func _on_meta_changed() -> void:
	_refresh_wallet()
	if _screen in ["rewards", "shop"]:
		_rebuild_later()


var _rebuild_pending := false

func _rebuild_later() -> void:
	if _rebuild_pending:
		return
	_rebuild_pending = true
	await get_tree().process_frame
	_rebuild_pending = false
	match _screen:
		"rewards":
			_show_rewards()
		"shop":
			_show_shop()


## Bir köşeye/kenara sabitle: (ax, ay) çapa (0, 0.5 ya da 1); x, y çapaya göre o köşenin konumu.
## Sağa/alta çapalıda x/y öğenin sağ/alt kenarıdır; içerik daha büyükse çapadan içe doğru büyür.
func _put(c: Control, ax: float, ay: float, x: float, y: float, w: float = 0.0, h: float = 0.0) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	if ax >= 1.0:
		c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		c.offset_left = x - w
		c.offset_right = x
	elif ax > 0.0:
		c.grow_horizontal = Control.GROW_DIRECTION_BOTH
		c.offset_left = x - w * 0.5
		c.offset_right = x + w * 0.5
	else:
		c.grow_horizontal = Control.GROW_DIRECTION_END
		c.offset_left = x
		c.offset_right = x + w
	if ay >= 1.0:
		c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		c.offset_top = y - h
		c.offset_bottom = y
	elif ay > 0.0:
		c.grow_vertical = Control.GROW_DIRECTION_BOTH
		c.offset_top = y - h * 0.5
		c.offset_bottom = y + h * 0.5
	else:
		c.grow_vertical = Control.GROW_DIRECTION_END
		c.offset_top = y
		c.offset_bottom = y + h


## Onay penceresi.
func _confirm(title: String, text: String, yes: Callable, yes_text: String = "Evet") -> void:
	var m := UIK.modal(ui, title, 560, 0)
	var box: VBoxContainer = m["box"]
	var l := UIK.label(text, 21, LUX.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 500
	box.add_child(l)
	var row := UIK.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var root: Control = m["root"]
	row.add_child(LUX.small_button("Vazgeç", func(): root.queue_free(), 200, 52))
	row.add_child(LUX.small_button(yes_text, func():
		root.queue_free()
		yes.call(), 200, 52))
	box.add_child(row)

# ================================================================== lobi (ana ekran)

func _logo(parent: Control, pos: Vector2, scale_k: float = 1.0) -> void:
	var c := Control.new()
	c.position = pos
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.scale = Vector2.ONE * scale_k
	parent.add_child(c)
	var plaque := Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.035, 0.03, 0.55)
	ps.set_corner_radius_all(10)
	ps.shadow_color = Color(0, 0, 0, 0.35)
	ps.shadow_size = 14
	plaque.add_theme_stylebox_override("panel", ps)
	plaque.position = Vector2(72, 84)
	plaque.size = Vector2(236, 120)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(plaque)
	var la := TextureRect.new()
	la.texture = UIK.icon("laurel")
	la.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	la.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	la.position = Vector2(20, 22)
	la.size = Vector2(340, 216)
	la.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(la)
	var hm := TextureRect.new()
	hm.texture = UIK.icon("logo_helmet")
	hm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hm.position = Vector2(142, -6)
	hm.size = Vector2(96, 96)
	hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(hm)
	for spec in [["Losso-i", 38, 86.0], ["LUDUS", 74, 118.0]]:
		var l := Label.new()
		l.text = spec[0]
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_override("font", UIK.title_font())
		l.add_theme_font_size_override("font_size", spec[1])
		l.add_theme_color_override("font_color", Color(0.98, 0.84, 0.5))
		l.add_theme_color_override("font_outline_color", Color(0.22, 0.1, 0.03))
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_y", 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(20, spec[2])
		l.size = Vector2(340, 80)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(l)


func _show_lobby() -> void:
	_screen = "lobby"
	_drag_yaw = 0.0
	_set_cam_mode("lobby")
	_clear_all()
	_logo(root_ui, Vector2(4, 8), 0.86)
	var nav := UIK.vbox(6)
	nav.position = Vector2(30, 222)
	root_ui.add_child(nav)
	var items := [
		["Hızlı Oyun", "ico_quick", _show_quick, true],
		["Çok Oyunculu", "ico_multi", _show_coop, false],
		["Gladyatörler", "ico_glad", func(): _show_glad(), false],
		["Ekipman", "ico_equip", func(): _show_equip(), false],
		["Mağaza", "ico_shop", func(): _show_shop(), false],
		["Ayarlar", "ico_settings", _open_settings, false],
		["Çıkış", "ico_exit", _ask_quit, false],
	]
	for it in items:
		var b := LUX.NavItem.new(it[0], it[1], it[3])
		b.custom_minimum_size = Vector2(300, 45)
		b.pressed.connect(it[2])
		nav.add_child(b)
	# sağ üst: cüzdan + ödüller / ayarlar / çıkış
	var tr := UIK.hbox(10)
	tr.alignment = BoxContainer.ALIGNMENT_END
	root_ui.add_child(tr)
	_put(tr, 1.0, 0.0, -24, 20)
	if Game.has_save():
		var wc := LUX.wallet_chip()
		_wallet_lbl = wc["label"]
		var wp := LUX.panel(10, 0.7)
		wp.add_child(wc["box"])
		tr.add_child(wp)
		if Meta.is_vip():
			var vip := LUX.panel(8, 0.7)
			var vh := UIK.hbox(6)
			vh.add_child(UIK.icon_rect("ico_vip", 26, LUX.GOLD))
			vh.add_child(UIK.label("VIP", 22, LUX.GOLD))
			vip.add_child(vh)
			tr.add_child(vip)
	tr.add_child(LUX.icon_button("ico_gift", func(): _show_rewards(), 58, Meta.daily_block_reason() == "" or Meta.pending_count() > 0))
	tr.add_child(LUX.icon_button("ico_settings", _open_settings, 58))
	if not OS.has_feature("web"):
		tr.add_child(LUX.icon_button("ico_power", _ask_quit, 58))
	_refresh_wallet()
	if Game.has_save():
		var who := UIK.label("%s · %s %d · %s" % [Game.p["name"], I18n.t("Sv."), int(Game.p["level"]), Game.rank_name()], 18, LUX.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		who.add_theme_constant_override("outline_size", 6)
		who.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		root_ui.add_child(who)
		_put(who, 1.0, 0.0, -24, 88, 600, 26)
	# sol alt: haber kartı
	root_ui.add_child(_news_card())
	# sağ alt: sürüm
	var ver := UIK.label("Losso-i Ludus v%s" % ProjectSettings.get_setting("application/config/version", ""), 17, Color(0.9, 0.84, 0.74, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)
	ver.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	root_ui.add_child(ver)
	_put(ver, 1.0, 1.0, -22, -14, 400, 26)


func _news_card() -> Control:
	var title := "Arena'da Zafer Zamanı!"
	var sub := "Efsane olmak için savaş."
	var icon := "ico_arena"
	var act: Callable = _show_quick
	if Game.has_save() and Meta.daily_block_reason() == "":
		title = "Günlük Ödül Hazır!"
		sub = "%d. gün ödülünü topla." % Meta.next_streak()
		icon = "ico_gift"
		act = func(): _show_rewards()
	elif not Game.has_save():
		title = "Ludus Seni Bekliyor"
		sub = "Yeni bir kariyere başla."
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(420, 78)
	_put(b, 0.0, 1.0, 30, -20, 420, 78)
	var bg := LUX.panel(6, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var h := UIK.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(h)
	var th := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.34, 0.07, 0.04)
	ts.border_color = LUX.BRONZE
	ts.set_border_width_all(1)
	ts.set_content_margin_all(6)
	th.add_theme_stylebox_override("panel", ts)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(UIK.icon_rect(icon, 52, LUX.GOLD))
	h.add_child(th)
	var v := UIK.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t1 := UIK.label(title, 22, Color(1, 0.94, 0.84))
	t1.add_theme_font_override("font", UIK.body_font())
	v.add_child(t1)
	v.add_child(UIK.label(sub, 17, LUX.DIM))
	h.add_child(v)
	h.add_child(UIK.icon_rect("ico_next", 26, LUX.GOLD))
	b.pressed.connect(func(): Sfx.play("ui_click", -4.0, 0.03))
	b.pressed.connect(act)
	return b


## Lobide sağda açılan panel (Hızlı Oyun, Çok Oyunculu, yeni kariyer...).
func _clear() -> VBoxContainer:
	if panel and is_instance_valid(panel):
		panel.queue_free()
	var p := LUX.panel(22, 0.88)
	p.custom_minimum_size = Vector2(540, 0)
	root_ui.add_child(p)
	_put(p, 1.0, 0.5, -40, 0)
	panel = p
	var v := UIK.vbox(10)
	p.add_child(v)
	return v


func _panel_title(v: VBoxContainer, text: String) -> void:
	var row := UIK.hbox(8)
	var t := UIK.label(text, 30, LUX.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var x := LUX.icon_button("ico_back", func():
		Net.stop_lan_scan()
		if panel and is_instance_valid(panel):
			panel.queue_free()
		panel = null, 44)
	row.add_child(x)
	v.add_child(row)


func _show_quick() -> void:
	if _screen != "lobby":
		_show_lobby()
	var v := _clear()
	_panel_title(v, "HIZLI OYUN")
	if Game.has_save():
		v.add_child(UIK.label("%s · %s %d %s · %s %d" % [Game.p["name"], I18n.t("Sv."), int(Game.p["level"]), Game.rank_name(), I18n.t("Gün"), int(Game.p.get("day", 1))], 18, LUX.DIM))
		v.add_child(LUX.big_button("Kariyere Devam Et", func():
			Net.leave()
			Game.goto_scene("res://scenes/ludus.tscn", "cell"), 0, 62, 24))
		v.add_child(LUX.big_button("Hızlı Arena Dövüşü", _quick_fight, 0, 62, 24))
		v.add_child(UIK.label("Gösteri dövüşü: tek tur, seviyene uygun rakip. Kazanırsan denarius ve ün.", 16, LUX.DIM))
		v.add_child(LUX.small_button("Yeni Kariyer", func(): _show_new(false), 0, 50))
	else:
		v.add_child(UIK.label("Ephesus'taki gladyatör okuluna yeni bir tiro (acemi) olarak gir. Antrenman, ihtiyaçlar, turnuvalar ve özgürlük yolu seni bekliyor.", 18, LUX.TEXT))
		(v.get_child(v.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(LUX.big_button("Yeni Kariyer Başlat", func(): _show_new(false), 0, 62, 24))
	v.add_child(LUX.small_button("Nasıl Oynanır", _show_help, 0, 46, 18))


func _quick_fight() -> void:
	if not Game.has_save():
		_show_new(false)
		return
	Game.p["hp"] = Game.max_hp()
	Game.save_game(true)
	Net.leave()
	Game.goto_scene("res://scenes/arena.tscn", "exhibition")


func _open_settings() -> void:
	SettingsPanel.open(ui)


func _ask_quit() -> void:
	if OS.has_feature("web"):
		return
	_confirm("ÇIKIŞ", "Oyundan çıkmak istiyor musun?", func(): get_tree().quit(), "Çık")

## Önceki oturum çöktüyse: son adımlar ve hata satırları.
func _show_crash() -> void:
	var v := _clear()
	panel.custom_minimum_size = Vector2(900, 0)
	v.add_child(UIK.label("OYUN GEÇEN SEFER BEKLENMEDİK ŞEKİLDE KAPANDI", 24, Color(1, 0.6, 0.4), HORIZONTAL_ALIGNMENT_LEFT, true))
	var info := UIK.label("Bu ekranın görüntüsünü gönderirsen sorunu bulmamı çok kolaylaştırır. Kapanmadan önceki son adımlar:", 17, UIK.C_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 850
	v.add_child(info)
	var lg := UIK.label("\n".join(Game.last_crash), 13, Color(0.95, 0.9, 0.8))
	lg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lg.custom_minimum_size.x = 850
	v.add_child(lg)
	if Game.crash_lowered_quality:
		var q := UIK.label("Güvenli kip: grafik kalitesi \"Düşük\"e alındı (3B ağaçlar ve gölgeler kapalı). Oyun böyle açılıyorsa bunu da yaz; Ayarlar'dan geri açabilirsin.", 16, UIK.C_GOLD)
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.custom_minimum_size.x = 850
		v.add_child(q)
	v.add_child(LUX.small_button("Tamam", func():
		Game.last_crash = PackedStringArray()
		panel.queue_free()
		panel = null, 220, 52))


func _show_new(for_coop: bool) -> void:
	if _screen != "lobby":
		_show_lobby()
	var v := _clear()
	panel.custom_minimum_size = Vector2(620, 0)
	_panel_title(v, "YENİ GLADYATÖR")
	v.add_child(UIK.label("Adın:", 20))
	var name_edit := LineEdit.new()
	name_edit.text = ["Spartakos", "Kelados", "Priskos", "Tetraites", "Flamma", "Marcus"][randi() % 6]
	name_edit.max_length = 18
	name_edit.custom_minimum_size.y = 52
	v.add_child(name_edit)
	v.add_child(UIK.label("Nereden geldin?", 20))
	var desc := UIK.label("", 17, UIK.C_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 570
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var btns := {}
	for k in DB.ORIGINS:
		var o: Dictionary = DB.ORIGINS[k]
		var key: String = k
		var b := UIK.button(o["tr"], Callable(), 280, 50, 19)
		b.toggle_mode = true
		b.button_pressed = key == _origin
		btns[key] = b
		b.pressed.connect(func():
			_origin = key
			for kk in btns:
				btns[kk].button_pressed = kk == key
			desc.text = DB.ORIGINS[key]["desc"])
		grid.add_child(b)
	v.add_child(grid)
	desc.text = DB.ORIGINS[_origin]["desc"]
	v.add_child(desc)
	if Game.has_save() and not for_coop:
		v.add_child(UIK.label("Uyarı: mevcut kayıt silinecek.", 16, Color(1, 0.55, 0.4)))
	var start := LUX.big_button("Ludus'a Gir" if not for_coop else "Karakteri Oluştur", func():
		var nm := name_edit.text.strip_edges()
		if nm == "":
			nm = "Gladyatör"
		Game.new_profile(nm, _origin)
		Game.save_game(true)
		Meta.apply_pending()
		if for_coop:
			_show_coop()
		else:
			Net.leave()
			Game.goto_scene("res://scenes/ludus.tscn", "cell"), 0, 60, 24)
	v.add_child(start)


func _show_help() -> void:
	var v := _clear()
	panel.custom_minimum_size = Vector2(720, 0)
	_panel_title(v, "NASIL OYNANIR")
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.fit_content = true
	txt.custom_minimum_size = Vector2(680, 0)
	txt.add_theme_font_size_override("normal_font_size", 17)
	txt.add_theme_font_size_override("bold_font_size", 17)
	txt.text = """[b][color=#f0c060]Telefonda:[/color][/b] Sol alttaki joystick ile yürü, ekranın sağını sürükleyerek etrafına bak. Kılıç düğmesi: dokun = hafif saldırı, basılı tut = ağır saldırı. Kalkan: basılı tut (tam zamanında basarsan SAVUŞTURMA). Ok: kaçınma, yukarı ok: zıpla, şimşek: koş. El düğmesi yakındaki kişi ve nesnelerle etkileşim içindir.
[b][color=#f0c060]Bilgisayarda:[/color][/b] WASD, fare, Sol tık saldırı (basılı = ağır), Sağ tık kalkan, Boşluk zıpla, Shift koş, Q kaçın, E etkileşim, C karakter, Esc menü.

[b][color=#f0c060]Ludus hayatı:[/color][/b] 07:00 içtima, sonra Doktore'nin görevleri (palus, dönen direk, taş, değirmen, atlar, idman dövüşü). Yemeğini mutfakta ye, tuvaleti kullan, gece yatağında uyu (oyun kaydedilir). Açlık, enerji ve tuvalet ihtiyacını ihmal etme.
[b][color=#f0c060]Gelişim:[/color][/b] Nitelikler kullandıkça gelişir; seviye atladıkça puan dağıtırsın. Seviye 3'te turnuvalara katılabilirsin; Doktore'nin güvenini (20) de kazanınca kasabaya çıkabilirsin. Turnuvalar her 3 günde bir. Silah ve zırhlar seviyeyle açılır — Spartalı zırhı için seviye 16!
[b][color=#f0c060]Co-op:[/color][/b] Aynı Wi-Fi ağındaki 4 kişiye kadar oyuncu. Biri oda kurar ve ekranındaki ODA KODUNU söyler; diğerleri Çok Oyunculu → Koda katıl ile bu kodu girer (ya da yakındaki odalar listesinden seçer)."""
	v.add_child(txt)

# ================================================================== alt ekran çerçevesi (üst sekmeler)

func _frame(tab: String) -> void:
	_screen = tab
	_clear_all()
	var bar := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.05, 0.035, 0.03, 0.9)
	bs.border_color = Color(0.45, 0.33, 0.2, 0.8)
	bs.border_width_bottom = 2
	bs.set_content_margin_all(0)
	bs.content_margin_left = 20
	bs.content_margin_right = 20
	bar.add_theme_stylebox_override("panel", bs)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size.y = 66
	root_ui.add_child(bar)
	var h := UIK.hbox(6)
	bar.add_child(h)
	var lg := Control.new()
	lg.custom_minimum_size = Vector2(210, 66)
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var la := TextureRect.new()
	la.texture = UIK.icon("laurel")
	la.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	la.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	la.size = Vector2(64, 52)
	la.position = Vector2(0, 6)
	lg.add_child(la)
	var hm := TextureRect.new()
	hm.texture = UIK.icon("logo_helmet")
	hm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hm.size = Vector2(34, 34)
	hm.position = Vector2(15, 12)
	lg.add_child(hm)
	var lt := UIK.label("LUDUS", 34, Color(0.96, 0.82, 0.5), HORIZONTAL_ALIGNMENT_LEFT, true)
	lt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lt.position = Vector2(74, 8)
	lg.add_child(lt)
	h.add_child(lg)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sp)
	for t in TABS:
		var key: String = t[0]
		var ti := LUX.TabItem.new(t[1], key == tab)
		ti.custom_minimum_size = Vector2(146, 66)
		ti.pressed.connect(func(): _goto_tab(key))
		h.add_child(ti)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sp2)
	var wc := LUX.wallet_chip()
	_wallet_lbl = wc["label"]
	(wc["box"] as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(wc["box"])
	var gap := Control.new()
	gap.custom_minimum_size.x = 12
	h.add_child(gap)
	var gb := LUX.icon_button("ico_settings", _open_settings, 50)
	gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(gb)
	_refresh_wallet()
	# sol alt: geri
	var back := Button.new()
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(150, 52)
	_put(back, 0.0, 1.0, 20, -12, 150, 52)
	var bh := UIK.hbox(10)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(UIK.icon_rect("ico_back", 30, LUX.TEXT))
	var bl := UIK.label("Geri", 24, LUX.TEXT)
	bl.add_theme_font_override("font", UIK.body_font())
	bh.add_child(bl)
	bh.position = Vector2(8, 10)
	back.add_child(bh)
	back.pressed.connect(func():
		Sfx.play("ui_click", -4.0, 0.03)
		_show_lobby())
	root_ui.add_child(back)


func _goto_tab(key: String) -> void:
	match key:
		"glad":
			_show_glad()
		"equip":
			_show_equip()
		"arena":
			_show_arena_tab()
		"shop":
			_show_shop()
		"rewards":
			_show_rewards()


## Kariyer yoksa gösterilen uyarı + düğme.
func _need_career(v: VBoxContainer) -> bool:
	if Game.has_save():
		return false
	var l := UIK.label("Bu bölüm için bir kariyer gerekli: ilerlemen, paran ve teçhizatın kariyerinde tutulur.", 18, LUX.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	v.add_child(LUX.small_button("Yeni Kariyer Başlat", func(): _show_new(false), 0, 52))
	return true

# ================================================================== GLADYATÖRLER

func _class_portrait(id: String) -> Texture2D:
	match id:
		"murmillo":
			return UIK.portrait("murmillo")
		"hoplomachus":
			return UIK.portrait("hoplo")
		"tiro":
			return UIK.portrait("tiro")
	return UIK.icon("locked_" + id)


func _show_glad() -> void:
	_frame("glad")
	_set_cam_mode("stage")
	# sol: kadro kartları
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	sc.offset_top = 82
	sc.offset_bottom = -72
	sc.offset_left = 24
	sc.offset_right = 24 + 170
	root_ui.add_child(sc)
	var col := UIK.vbox(8)
	sc.add_child(col)
	for id in DB.CLASS_ORDER:
		var c: Dictionary = DB.CLASSES[id]
		var lock := Game.class_lock(id) if Game.has_save() else ("Yakında" if c.get("soon", false) else "")
		var card := LUX.PortraitCard.new(c["tr"].split(" ")[0], _class_portrait(id), id == _sel_class, lock)
		card.custom_minimum_size = Vector2(156, 88)
		var cid: String = id
		card.pressed.connect(func():
			_sel_class = cid
			_drag_yaw = 0.0
			_show_glad())
		col.add_child(card)
	# orta: kilitli sınıfta siluet
	var cls: Dictionary = DB.CLASSES[_sel_class]
	if cls.get("soon", false):
		var li := TextureRect.new()
		li.texture = UIK.icon("locked_" + _sel_class)
		li.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		li.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_put(li, 0.5, 0.5, -110, -40, 300, 300)
		li.modulate = Color(1, 1, 1, 0.92)
		li.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_ui.add_child(li)
		var sl := UIK.label("Yakında", 34, LUX.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		_put(sl, 0.5, 0.5, -110, 136, 300, 50)
		root_ui.add_child(sl)
	# sağ: bilgi paneli
	var p := LUX.panel(20, 0.86)
	p.custom_minimum_size = Vector2(410, 0)
	root_ui.add_child(p)
	_put(p, 1.0, 0.0, -24, 82)
	var v := UIK.vbox(10)
	p.add_child(v)
	var hr := UIK.hbox(12)
	var em := TextureRect.new()
	em.texture = UIK.icon("laurel")
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	em.custom_minimum_size = Vector2(62, 50)
	hr.add_child(em)
	var nm := UIK.label(String(cls["tr"]), 34, Color(1, 0.93, 0.8), HORIZONTAL_ALIGNMENT_LEFT, true)
	hr.add_child(nm)
	v.add_child(hr)
	var line := ColorRect.new()
	line.color = Color(0.6, 0.45, 0.25, 0.6)
	line.custom_minimum_size.y = 1
	v.add_child(line)
	var d := UIK.label(String(cls["desc"]), 17, LUX.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 370
	v.add_child(d)
	v.add_child(LUX.heading("Özellikler", 22))
	var st := Game.class_stats(_sel_class)
	v.add_child(LUX.stat_row("ico_heart", "Sağlık", float(st["health"]) / 320.0, str(int(st["health"]))))
	v.add_child(LUX.stat_row("ico_quick", "Saldırı", float(st["attack"]) / 90.0, str(int(st["attack"]))))
	v.add_child(LUX.stat_row("ico_shield", "Savunma", float(st["defense"]) / 110.0, str(int(st["defense"]))))
	v.add_child(LUX.stat_row("ico_run", "Hız", float(st["speed"]) / 170.0, str(int(st["speed"]))))
	v.add_child(LUX.heading("Donanım", 22))
	var gr := UIK.hbox(10)
	var own := Game.has_save() and _sel_class == String(Game.p.get("class", ""))
	var w_id := Game.eq_weapon() if Game.has_save() else String(cls.get("weapon", ""))
	var s_id := Game.eq_shield() if Game.has_save() else String(cls.get("shield", ""))
	var a_id := String(Game.p.get("armor", "rags")) if Game.has_save() else "rags"
	gr.add_child(LUX.slot_tile("ico_glad", I18n.t(String(DB.CLASS_HELMET.get(_sel_class, ""))), 78))
	gr.add_child(LUX.slot_tile("ico_equip", I18n.t(String(DB.item(a_id).get("tr", "—"))), 78))
	gr.add_child(LUX.slot_tile("ico_shield", I18n.t(String(DB.item(s_id).get("tr", "—"))) if s_id != "" else "—", 78))
	gr.add_child(LUX.slot_tile("ico_sword", I18n.t(String(DB.item(w_id).get("tr", "—"))) if w_id != "" else "—", 78))
	v.add_child(gr)
	var lock2 := Game.class_lock(_sel_class) if Game.has_save() else ""
	if lock2 != "":
		v.add_child(UIK.label(lock2 if lock2 != "Yakında" else "Bu sınıfın modeli ve dövüş seti hazırlanıyor.", 17, Color(1, 0.7, 0.5)))
	# sağ alt: ‹ Seç ›
	var row := UIK.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_ui.add_child(row)
	_put(row, 1.0, 1.0, -40, -16)
	row.add_child(LUX.icon_button("ico_back", func(): _cycle_class(-1), 54))
	var sel_text := "Seç"
	var can := true
	if not Game.has_save():
		sel_text = "Kariyer Başlat"
	elif own:
		sel_text = "Seçili"
		can = false
	elif lock2 != "":
		can = false
	var sb := LUX.big_button(sel_text, func():
		if not Game.has_save():
			_show_new(false)
			return
		var r := Game.set_class(_sel_class)
		if r == "OK":
			_toast("%s seçildi" % I18n.t(String(DB.CLASSES[_sel_class]["tr"])), Color(0.7, 1, 0.7))
			_hero_key = ""
			_show_glad()
		else:
			_toast(r, Color(1, 0.6, 0.45)), 260, 64, 30)
	sb.disabled = not can
	row.add_child(sb)
	row.add_child(LUX.icon_button("ico_next", func(): _cycle_class(1), 54))
	_refresh_hero()


func _cycle_class(dir: int) -> void:
	var i := DB.CLASS_ORDER.find(_sel_class)
	_sel_class = DB.CLASS_ORDER[(i + dir + DB.CLASS_ORDER.size()) % DB.CLASS_ORDER.size()]
	_drag_yaw = 0.0
	_show_glad()

# ================================================================== EKİPMAN

const EQUIP_SLOTS := [
	["helmet", "Miğfer", "ico_glad"], ["armor", "Zırh", "ico_equip"], ["weapon", "Silah", "ico_sword"],
	["shield", "Kalkan", "ico_shield"], ["costume", "Kostüm Boyası", "ico_paint"],
	["weapon_finish", "Kılıç Cilası", "ico_quick"], ["shield_paint", "Kalkan Boyası", "ico_paint"],
]


func _slot_current(slot: String) -> String:
	match slot:
		"helmet":
			return I18n.t(String(DB.CLASS_HELMET.get(String(Game.p.get("class", "tiro")), "")))
		"armor", "weapon", "shield":
			var id := String(Game.p.get(slot, ""))
			var lv := Game.item_level(id)
			return I18n.t(String(DB.item(id).get("tr", "—"))) + ("  +%d" % lv if lv > 0 else "")
	return I18n.t(String(DB.COSMETICS[Game.look(slot)]["tr"]))


func _show_equip() -> void:
	_frame("equip")
	_set_cam_mode("stage_eq")
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	sc.offset_top = 82
	sc.offset_bottom = -76
	sc.offset_left = 24
	sc.offset_right = 24 + 300
	root_ui.add_child(sc)
	var col := UIK.vbox(6)
	sc.add_child(col)
	var p := LUX.panel(18, 0.86)
	p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_top = 82
	p.offset_bottom = -24
	p.offset_left = -470
	p.offset_right = -24
	root_ui.add_child(p)
	var v := UIK.vbox(8)
	p.add_child(v)
	if _need_career(v):
		_refresh_hero()
		return
	for s in EQUIP_SLOTS:
		var key: String = s[0]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(290, 62)
		b.toggle_mode = true
		b.button_pressed = key == _equip_slot
		for stn in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.32, 0.07, 0.04, 0.92) if (stn == "pressed") else Color(0.07, 0.05, 0.04, 0.86 if stn == "normal" else 0.95)
			sb.border_color = Color(0.86, 0.3, 0.12) if stn == "pressed" else Color(0.45, 0.33, 0.2)
			sb.set_border_width_all(2 if stn == "pressed" else 1)
			b.add_theme_stylebox_override(stn, sb)
		var h := UIK.hbox(10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.position = Vector2(10, 6)
		h.add_child(UIK.icon_rect(s[2], 44, Color(0.92, 0.86, 0.78)))
		var tv := UIK.vbox(0)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(UIK.label(s[1], 15, LUX.GOLD))
		var cur := UIK.label(_slot_current(key), 18, LUX.TEXT)
		cur.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cur.clip_text = true
		cur.custom_minimum_size.x = 220
		tv.add_child(cur)
		h.add_child(tv)
		b.add_child(h)
		b.pressed.connect(func():
			Sfx.play("ui_click", -4.0, 0.03)
			_equip_slot = key
			_show_equip())
		col.add_child(b)
	_equip_options(v)
	_refresh_hero()


func _equip_options(v: VBoxContainer) -> void:
	var slot_tr := ""
	for s in EQUIP_SLOTS:
		if s[0] == _equip_slot:
			slot_tr = s[1]
	v.add_child(LUX.heading(slot_tr, 26))
	if _equip_slot == "helmet":
		var l := UIK.label("Miğfer gladyatör sınıfınla gelir: %s." % I18n.t(String(DB.CLASS_HELMET.get(String(Game.p.get("class", "tiro")), ""))), 18, LUX.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
		v.add_child(LUX.small_button("Gladyatörler", func(): _show_glad(), 0, 50))
		return
	var sc := UIK.scroll(420)
	v.add_child(sc)
	var list := UIK.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	if _equip_slot in ["armor", "weapon", "shield"]:
		var cur := String(Game.p.get(_equip_slot, ""))
		# geliştirme kutusu
		if not cur in ["fists", "none", "rags"]:
			var lv := Game.item_level(cur)
			var up := LUX.panel(12, 0.6)
			var uv := UIK.vbox(6)
			up.add_child(uv)
			var eff: String = {"weapon": "hasar", "shield": "savunma", "armor": "zırh"}[_equip_slot]
			uv.add_child(UIK.label("%s  %s" % [I18n.t(String(DB.item(cur)["tr"])), "★".repeat(lv) + "☆".repeat(DB.UPGRADE_MAX - lv)], 19, LUX.GOLD))
			uv.add_child(UIK.label("Her geliştirme %%%d %s" % [int(DB.UPGRADE_STEP * 100), I18n.t(eff)], 16, LUX.DIM))
			if lv < DB.UPGRADE_MAX:
				var cost := DB.upgrade_cost(cur, lv)
				uv.add_child(LUX.small_button("Geliştir (+%d)  —  %d denarius" % [lv + 1, cost], func():
					_confirm("GELİŞTİR", "%s +%d seviyesine geliştirilsin mi? Bedel: %d denarius" % [I18n.t(String(DB.item(cur)["tr"])), lv + 1, cost], func():
						var r := Game.upgrade_item(cur)
						_toast("Geliştirildi!" if r == "OK" else r, Color(0.7, 1, 0.7) if r == "OK" else Color(1, 0.6, 0.45))
						_show_equip()), 0, 48))
			else:
				uv.add_child(UIK.label("En yüksek seviyede", 16, LUX.DIM))
			list.add_child(up)
		var ids: Array = []
		for id in DB.ITEMS:
			if String(DB.ITEMS[id]["type"]) == _equip_slot:
				ids.append(id)
		for id in ids:
			list.add_child(_item_row(String(id)))
	else:
		for id in DB.COSMETICS:
			if String(DB.COSMETICS[id]["slot"]) == _equip_slot:
				list.add_child(_cosmetic_row(String(id)))
		if _equip_slot == "costume":
			var n := UIK.label("Kostüm boyası miğfer sorgucunu ve pelerini boyar (Murmillo ve Hoplomachus'ta görünür).", 15, LUX.DIM)
			n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(n)


func _row_box() -> Array:
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.075, 0.06, 0.9)
	s.border_color = Color(0.36, 0.27, 0.17)
	s.set_border_width_all(1)
	s.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", s)
	var h := UIK.hbox(10)
	pc.add_child(h)
	var v := UIK.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	return [pc, h, v]


func _item_row(id: String) -> Control:
	var it := DB.item(id)
	var rb := _row_box()
	var h: HBoxContainer = rb[1]
	var v: VBoxContainer = rb[2]
	var owned: bool = id in Game.p.get("owned", [])
	var equipped := String(Game.p.get(_equip_slot, "")) == id
	var lv := Game.item_level(id)
	v.add_child(UIK.label(I18n.t(String(it["tr"])) + ("  +%d" % lv if lv > 0 else ""), 19, LUX.GOLD if equipped else LUX.TEXT))
	var stl := UIK.label(UIK.item_stats_text(it), 15, LUX.DIM)
	stl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stl)
	if equipped:
		h.add_child(UIK.icon_rect("ico_check", 30, Color(0.6, 1, 0.6)))
	elif owned:
		h.add_child(LUX.small_button("Kuşan", func():
			Game.equip(id)
			Game.save_game(true)
			Sfx.play("equip")
			_show_equip(), 110, 44, 18))
	elif int(Game.p.get("level", 1)) < int(it.get("lv", 1)):
		h.add_child(UIK.label("Sv. %d" % int(it.get("lv", 1)), 17, Color(1, 0.6, 0.45)))
	elif int(it.get("price", 0)) > 0:
		h.add_child(LUX.small_button("%d ₯" % int(it["price"]), func(): _buy_item(id, _show_equip), 110, 44, 18))
	else:
		h.add_child(UIK.label("Doktore verir", 15, LUX.DIM))
	return rb[0]


func _cosmetic_row(id: String) -> Control:
	var c: Dictionary = DB.COSMETICS[id]
	var rb := _row_box()
	var h: HBoxContainer = rb[1]
	var v: VBoxContainer = rb[2]
	var sw := ColorRect.new()
	sw.color = c["color"] if c["color"] != Color.WHITE else Color(0.55, 0.5, 0.45)
	sw.custom_minimum_size = Vector2(34, 34)
	h.move_child(h.get_child(0), 0)
	h.add_child(sw)
	h.move_child(sw, 0)
	var name_l := UIK.label(String(c["tr"]), 19, LUX.TEXT)
	v.add_child(name_l)
	if c.get("vip", false):
		v.add_child(UIK.label("VIP'e özel", 15, LUX.GOLD))
	var equipped := Game.look(String(c["slot"])) == id
	if equipped:
		h.add_child(UIK.icon_rect("ico_check", 30, Color(0.6, 1, 0.6)))
	elif Game.has_cosmetic(id):
		h.add_child(LUX.small_button("Kuşan", func():
			Game.set_look(id)
			Sfx.play("equip")
			_hero_key = ""
			_rebuild_current(), 110, 44, 18))
	elif c.get("vip", false):
		h.add_child(LUX.small_button("VIP", func():
			_shop_tab = "vip"
			_show_shop(), 110, 44, 18))
	else:
		h.add_child(LUX.small_button("%d ₯" % int(c["price"]), func():
			_confirm("SATIN AL", "%s satın alınsın mı? Fiyat: %d denarius" % [I18n.t(String(c["tr"])), int(c["price"])], func():
				var r := Game.buy_cosmetic(id)
				_toast("Satın alındı" if r == "OK" else r, Color(0.7, 1, 0.7) if r == "OK" else Color(1, 0.6, 0.45))
				_hero_key = ""
				_rebuild_current()), 110, 44, 18))
	return rb[0]


func _rebuild_current() -> void:
	match _screen:
		"equip":
			_show_equip()
		"shop":
			_show_shop()


func _buy_item(id: String, after: Callable) -> void:
	var it := DB.item(id)
	_confirm("SATIN AL", "%s satın alınsın mı? Fiyat: %d denarius" % [I18n.t(String(it["tr"])), int(it["price"])], func():
		var r := Game.buy(id)
		if r == "OK":
			Game.save_game(true)
			_toast("%s satın alındı ve kuşanıldı" % I18n.t(String(it["tr"])), Color(0.7, 1, 0.7))
			_hero_key = ""
		else:
			_toast(r, Color(1, 0.6, 0.45))
		after.call())

# ================================================================== MAĞAZA

const SHOP_TABS := [["weapon", "Silahlar"], ["shield", "Kalkanlar"], ["armor", "Zırhlar"], ["cosmetic", "Kozmetik"], ["vip", "VIP ve Paketler"]]


func _show_shop() -> void:
	_frame("shop")
	_set_cam_mode("stage_left")
	var p := LUX.panel(18, 0.88)
	p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_top = 82
	p.offset_bottom = -24
	p.offset_left = -720
	p.offset_right = -24
	root_ui.add_child(p)
	var v := UIK.vbox(10)
	p.add_child(v)
	var tabs := UIK.hbox(6)
	for t in SHOP_TABS:
		var key: String = t[0]
		var b := UIK.button(t[1], func():
			_shop_tab = key
			_show_shop(), 0, 44, 17)
		b.toggle_mode = true
		b.button_pressed = key == _shop_tab
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	v.add_child(tabs)
	if _shop_tab == "vip":
		_shop_vip(v)
		_refresh_hero()
		return
	if _need_career(v):
		_refresh_hero()
		return
	var sc := UIK.scroll(470)
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	if _shop_tab == "cosmetic":
		for id in DB.COSMETICS:
			var c: Dictionary = DB.COSMETICS[id]
			if int(c["price"]) == 0 and not c.get("vip", false):
				continue
			grid.add_child(_shop_card_cosmetic(String(id)))
	else:
		for id in DB.SHOP_ARMORER:
			if String(DB.ITEMS[id]["type"]) == _shop_tab:
				grid.add_child(_shop_card_item(String(id)))
	_refresh_hero()


func _card() -> Array:
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.075, 0.06, 0.92)
	s.border_color = Color(0.42, 0.31, 0.19)
	s.set_border_width_all(1)
	s.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", s)
	pc.custom_minimum_size = Vector2(320, 132)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UIK.vbox(4)
	pc.add_child(v)
	return [pc, v]


func _shop_card_item(id: String) -> Control:
	var it := DB.item(id)
	var cd := _card()
	var v: VBoxContainer = cd[1]
	var top := UIK.hbox(8)
	top.add_child(UIK.icon_rect({"weapon": "ico_sword", "shield": "ico_shield", "armor": "ico_equip"}[String(it["type"])], 34, LUX.GOLD))
	var nl := UIK.label(String(it["tr"]), 19, LUX.TEXT)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(nl)
	v.add_child(top)
	var st := UIK.label(UIK.item_stats_text(it), 15, LUX.DIM)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(st)
	var row := UIK.hbox(8)
	var owned: bool = id in Game.p.get("owned", [])
	var need := int(it.get("lv", 1))
	var info := UIK.label("", 16, LUX.DIM)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	if owned:
		info.text = I18n.t("Sende var")
		info.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	elif int(Game.p.get("level", 1)) < need:
		info.text = I18n.t("Seviye %d gerekli") % need
		info.add_theme_color_override("font_color", Color(1, 0.6, 0.45))
	else:
		var b := LUX.small_button("%d ₯" % int(it["price"]), func(): _buy_item(id, _show_shop), 130, 44, 18)
		b.disabled = int(Game.p.get("denarii", 0)) < int(it["price"])
		row.add_child(b)
	v.add_child(row)
	return cd[0]


func _shop_card_cosmetic(id: String) -> Control:
	var c: Dictionary = DB.COSMETICS[id]
	var cd := _card()
	var v: VBoxContainer = cd[1]
	var top := UIK.hbox(8)
	var sw := ColorRect.new()
	sw.color = c["color"]
	sw.custom_minimum_size = Vector2(30, 30)
	top.add_child(sw)
	var nl := UIK.label(String(c["tr"]), 19, LUX.TEXT)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nl)
	v.add_child(top)
	v.add_child(UIK.label(String(DB.COSMETIC_SLOT_TR[c["slot"]]), 15, LUX.DIM))
	var row := UIK.hbox(8)
	var info := UIK.label("", 16, LUX.DIM)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	if Game.has_cosmetic(id):
		info.text = I18n.t("Sende var")
		info.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	elif c.get("vip", false):
		info.text = I18n.t("VIP'e özel")
		info.add_theme_color_override("font_color", LUX.GOLD)
	else:
		var b := LUX.small_button("%d ₯" % int(c["price"]), func():
			_confirm("SATIN AL", "%s satın alınsın mı? Fiyat: %d denarius" % [I18n.t(String(c["tr"])), int(c["price"])], func():
				var r := Game.buy_cosmetic(id)
				_toast("Satın alındı" if r == "OK" else r, Color(0.7, 1, 0.7) if r == "OK" else Color(1, 0.6, 0.45))
				_hero_key = ""
				_show_shop()), 130, 44, 18)
		b.disabled = int(Game.p.get("denarii", 0)) < int(c["price"])
		row.add_child(b)
	v.add_child(row)
	return cd[0]


func _shop_vip(v: VBoxContainer) -> void:
	var sc := UIK.scroll(470)
	v.add_child(sc)
	var box := UIK.vbox(10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	var hr := UIK.hbox(10)
	hr.add_child(UIK.icon_rect("ico_vip", 44, LUX.GOLD))
	hr.add_child(UIK.label("LUDUS VIP", 30, LUX.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	box.add_child(hr)
	if Meta.is_vip():
		box.add_child(UIK.label("VIP etkin. Teşekkürler!", 19, Color(0.6, 1, 0.6)))
	for b in ["Her gün +%d denarius ek günlük ödül" % Meta.vip_daily_bonus(), "+%%%d deneyim puanı" % int(Meta.vip_xp_bonus() * 100), "VIP'e özel kozmetikler: Altın Yaldız kılıç, İmparator Moru kalkan, Altın Sırma kostüm"]:
		var l := UIK.label("•  " + I18n.t(b), 17, LUX.TEXT)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	var prods := [[Services.vip_sub_id(), "VIP — Aylık abonelik"], [Services.vip_lifetime_id(), "VIP — Ömür boyu"]]
	for k in Services.packs():
		prods.append([String(k), "%d denarius paketi" % int(Services.packs()[k])])
	for pr in prods:
		var pid: String = pr[0]
		if pid == "":
			continue
		var rb := _row_box()
		var h: HBoxContainer = rb[1]
		var vv: VBoxContainer = rb[2]
		vv.add_child(UIK.label(pr[1], 19, LUX.TEXT))
		var why := Services.purchase_block_reason(pid)
		var price := Services.product_price(pid)
		if why != "":
			var wl := UIK.label(why, 14, LUX.DIM)
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vv.add_child(wl)
		var b := LUX.small_button(price if price != "" else "Satın Al", func(): Services.buy(pid), 150, 46, 18)
		b.disabled = why != ""
		h.add_child(b)
		box.add_child(rb[0])
	box.add_child(LUX.small_button("Satın Alımları Geri Yükle", func(): Services.restore(), 0, 46, 18))
	var note := UIK.label("Ödemeler yalnızca Google Play üzerinden yapılır ve Google tarafından doğrulanır. Bekleyen ödemelerde ödül, ödeme onaylanınca verilir.", 14, LUX.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	if Services.billing_note != "":
		var bn := UIK.label(Services.billing_note, 14, Color(1, 0.7, 0.5))
		bn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(bn)

# ================================================================== ÖDÜLLER

func _show_rewards() -> void:
	_frame("rewards")
	_set_cam_mode("lobby")
	Meta.sync_time()
	var p := LUX.panel(22, 0.9)
	p.custom_minimum_size = Vector2(980, 0)
	root_ui.add_child(p)
	_put(p, 0.5, 0.5, 0, 24)
	var v := UIK.vbox(12)
	p.add_child(v)
	v.add_child(LUX.heading("Günlük Ödüller", 28))
	var nxt := Meta.next_streak()
	var cur_i := (nxt - 1) % DB.DAILY_REWARDS.size()
	var claimable := Meta.daily_block_reason() == ""
	var claimed_today := Meta.today() >= 0 and Meta.today() == int(Meta.d["daily"]["last_day"])
	var days := UIK.hbox(10)
	days.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in DB.DAILY_REWARDS.size():
		var r: Dictionary = DB.DAILY_REWARDS[i]
		var done := i < cur_i or (claimed_today and i == cur_i)
		var today := i == cur_i and not claimed_today
		var pc := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.32, 0.07, 0.04, 0.95) if today else Color(0.1, 0.075, 0.06, 0.92)
		s.border_color = LUX.GOLD if today else Color(0.42, 0.31, 0.19)
		s.set_border_width_all(2 if today else 1)
		s.set_content_margin_all(8)
		pc.add_theme_stylebox_override("panel", s)
		pc.custom_minimum_size = Vector2(120, 140)
		var dv := UIK.vbox(4)
		dv.alignment = BoxContainer.ALIGNMENT_CENTER
		pc.add_child(dv)
		dv.add_child(UIK.label("%d. Gün" % (i + 1), 17, LUX.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var ic := UIK.icon_rect("ico_check" if done else ("ico_gift" if r.has("item") else "coin"), 40, Color(0.6, 1, 0.6) if done else Color(1, 0.84, 0.4))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dv.add_child(ic)
		dv.add_child(UIK.label("%d ₯" % int(r["denarii"]), 18, LUX.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		if r.has("item"):
			var il := UIK.label("+ " + I18n.t(String(DB.item(String(r["item"]))["tr"])), 13, LUX.DIM, HORIZONTAL_ALIGNMENT_CENTER)
			il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			il.custom_minimum_size.x = 104
			dv.add_child(il)
		days.add_child(pc)
	v.add_child(days)
	var row := UIK.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var cb := LUX.big_button("Ödülü Al", func():
		var r := Meta.claim_daily()
		if r == "OK":
			Sfx.play("coin")
			_toast("Günlük ödül alındı!", Color(0.7, 1, 0.7))
		else:
			_toast(r, Color(1, 0.6, 0.45))
		_show_rewards(), 260, 60, 26)
	cb.disabled = not claimable
	row.add_child(cb)
	var iv := UIK.vbox(2)
	iv.add_child(UIK.label("Seri: %d gün" % Meta.streak(), 19, LUX.TEXT))
	if Meta.is_vip():
		iv.add_child(UIK.label("VIP bonusu: +%d denarius" % Meta.vip_daily_bonus(), 16, LUX.GOLD))
	var why := Meta.daily_block_reason()
	if why != "":
		iv.add_child(UIK.label(why, 16, Color(1, 0.72, 0.5)))
	_countdown = UIK.label("", 16, LUX.DIM)
	_countdown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	iv.add_child(_countdown)
	row.add_child(iv)
	v.add_child(row)
	# alt: reklam ödülü + geçmiş
	var bottom := UIK.hbox(16)
	var ad := LUX.panel(14, 0.6)
	ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var av := UIK.vbox(6)
	ad.add_child(av)
	var ah := UIK.hbox(10)
	ah.add_child(UIK.icon_rect("ico_ad", 36, LUX.GOLD))
	ah.add_child(UIK.label("Reklam izle, ödül kazan", 20, LUX.GOLD))
	av.add_child(ah)
	av.add_child(UIK.label("Kısa bir reklamı sonuna dek izle: +%d denarius  ·  Bugün kalan: %d" % [Meta.ad_reward_amount(), Meta.ads_left_today()], 16, LUX.TEXT))
	var adw := Services.ad_block_reason()
	if adw != "":
		var al := UIK.label(adw, 15, Color(1, 0.72, 0.5))
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_child(al)
	if Services.available() and Services.test_ads():
		av.add_child(UIK.label("Test reklamları etkin (geliştirme modu).", 14, LUX.DIM))
	var ab := LUX.small_button("İzle", func(): Services.show_rewarded(), 160, 46, 19)
	ab.disabled = adw != ""
	av.add_child(ab)
	bottom.add_child(ad)
	var hist := LUX.panel(14, 0.6)
	hist.custom_minimum_size.x = 380
	var hv := UIK.vbox(4)
	hist.add_child(hv)
	hv.add_child(UIK.label("Geçmiş", 20, LUX.GOLD))
	var hs := Meta.history()
	if hs.is_empty():
		hv.add_child(UIK.label("Henüz ödül alınmadı.", 15, LUX.DIM))
	for i in mini(5, hs.size()):
		var e: Dictionary = hs[i]
		var dt := Time.get_date_string_from_unix_time(int(e["day"]) * 86400)
		var txt := "%s  ·  %d. gün  ·  +%d ₯" % [dt, int(e["streak"]), int(e["denarii"]) + int(e.get("vip", 0))]
		var hl := UIK.label(txt, 15, LUX.TEXT)
		hl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		hv.add_child(hl)
	bottom.add_child(hist)
	v.add_child(bottom)

# ================================================================== ARENA sekmesi

func _show_arena_tab() -> void:
	_frame("arena")
	_set_cam_mode("lobby")
	var p := LUX.panel(22, 0.9)
	p.custom_minimum_size = Vector2(560, 0)
	root_ui.add_child(p)
	_put(p, 1.0, 0.5, -40, 24)
	var v := UIK.vbox(10)
	p.add_child(v)
	v.add_child(LUX.heading("Arena", 28))
	if _need_career(v):
		return
	v.add_child(LUX.big_button("Hızlı Arena Dövüşü", _quick_fight, 0, 62, 24))
	v.add_child(UIK.label("Turnuvalar (ludus'ta turnuva günlerinde Doktore'den katılırsın):", 17, LUX.DIM))
	for t in DB.TOURNAMENTS:
		var ok := int(Game.p.get("level", 1)) >= int(t["lv"])
		var won: bool = t["id"] in Game.p.get("tournaments_won", [])
		var l := UIK.label("%s  ·  %s %d  ·  %d ₯%s" % [I18n.t(String(t["tr"])), I18n.t("Sv."), int(t["lv"]), int(t["reward"]), "  ✓" if won else ""], 17, LUX.TEXT if ok else LUX.DIM)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(l)
	v.add_child(LUX.small_button("Kariyere Devam Et", func():
		Net.leave()
		Game.goto_scene("res://scenes/ludus.tscn", "cell"), 0, 50))

# ================================================================== co-op (çok oyunculu)

func _show_coop() -> void:
	if _screen != "lobby":
		_show_lobby()
	if not Game.has_save():
		_show_new(true)
		return
	Game.load_game()
	var v := _clear()
	panel.custom_minimum_size = Vector2(620, 0)
	_panel_title(v, "ÇOK OYUNCULU")
	v.add_child(UIK.label("Karakterin: %s · Sv.%d %s" % [Game.p["name"], int(Game.p["level"]), Game.rank_name()], 19, UIK.C_TEXT))
	var info := UIK.label("Herkes aynı Wi-Fi ağında olmalı. Ev sahibinin dünyası (gün, saat) kullanılır; herkes kendi karakteriyle oynar.", 16, UIK.C_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	v.add_child(LUX.big_button("Oda Kur (Ev Sahibi)", func():
		var r := Net.host_game()
		if r != "OK":
			_toast(r, Color(1, 0.5, 0.4))
			return
		_show_lobby_room(true), 0, 58, 22))
	v.add_child(UIK.label("Yakındaki odalar:", 20, UIK.C_GOLD))
	_lan_box = UIK.vbox(6)
	v.add_child(_lan_box)
	Net.start_lan_scan()
	_refresh_lan()
	v.add_child(UIK.label("Koda katıl:", 20, UIK.C_GOLD))
	var row := UIK.hbox(8)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "Oda kodu (ör. KHT-4QM)"
	_ip_edit.max_length = 11
	_ip_edit.custom_minimum_size = Vector2(400, 56)
	_ip_edit.add_theme_font_size_override("font_size", 26)
	_ip_edit.text_changed.connect(func(t: String):
		# yazarken büyük harfe çevir
		var up := t.to_upper()
		if up != t:
			var cpos := _ip_edit.caret_column
			_ip_edit.text = up
			_ip_edit.caret_column = cpos)
	_ip_edit.text_submitted.connect(func(t: String): _join_code(t))
	row.add_child(_ip_edit)
	row.add_child(LUX.small_button("Katıl", func(): _join_code(_ip_edit.text), 150, 56))
	v.add_child(row)
	_lobby_status = UIK.label("", 17, Color(1, 0.7, 0.5))
	v.add_child(_lobby_status)
	v.add_child(LUX.small_button("Karakteri Değiştir (Yeni)", func(): _show_new(true), 0, 46, 18))


## Oda koduyla katıl (kod, yayında bulunan odayla ya da çözülen adresle eşleşir).
func _join_code(code: String) -> void:
	var c := Net.normalize_code(code)
	if c == "":
		_lobby_status.text = I18n.t("Arkadaşının ekranındaki oda kodunu gir ya da listeden seç.")
		return
	_lobby_status.text = I18n.t("Bağlanılıyor: %s ...") % Net.format_code(c)
	var r := Net.join_code(c)
	if r != "OK":
		_lobby_status.text = I18n.t(r)


## Listedeki odaya doğrudan katıl.
func _join(ip: String) -> void:
	_lobby_status.text = I18n.t("Bağlanılıyor...")
	var r := Net.join_game(ip)
	if r != "OK":
		_lobby_status.text = I18n.t(r)


func _refresh_lan() -> void:
	if _lan_box == null or not is_instance_valid(_lan_box):
		return
	for c in _lan_box.get_children():
		c.queue_free()
	if Net.lan_hosts.is_empty():
		_lan_box.add_child(UIK.label("Aranıyor... (oda bulunamadı)", 17, UIK.C_DIM))
		return
	for ip in Net.lan_hosts:
		var h: Dictionary = Net.lan_hosts[ip]
		var addr: String = ip
		var b := UIK.button("%s  ·  %d/4  ·  %s" % [h["name"], int(h["count"]), Net.format_code(String(h.get("code", "")))], func(): _join(addr), 0, 50, 19)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_lan_box.add_child(b)


func _show_lobby_room(host: bool) -> void:
	Net.stop_lan_scan()
	if _screen != "lobby":
		_show_lobby()
	var v := _clear()
	panel.custom_minimum_size = Vector2(580, 0)
	v.add_child(UIK.label("LOBİ", 36, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	if host:
		if Net.room_code != "":
			v.add_child(UIK.label("Odan açık. Arkadaşların Çok Oyunculu → Koda katıl bölümüne bu kodu girsin:", 18, UIK.C_DIM))
			var cr := UIK.hbox(12)
			var cl := UIK.label(Net.format_code(Net.room_code), 52, LUX.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
			cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cr.add_child(cl)
			cr.add_child(LUX.small_button("Kopyala", func():
				DisplayServer.clipboard_set(Net.format_code(Net.room_code))
				_toast("Oda kodu kopyalandı", Color(0.7, 1, 0.7)), 150, 50, 18))
			v.add_child(cr)
			v.add_child(UIK.label("Herkes aynı Wi-Fi ağında (ya da ev sahibinin hotspot'unda) olmalı.", 15, LUX.DIM))
		else:
			var nw := UIK.label("Oda kodu üretilemedi: Wi-Fi ağına bağlı görünmüyorsun. Wi-Fi'a bağlanıp odayı yeniden kur.", 18, Color(1, 0.7, 0.5))
			nw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(nw)
	else:
		v.add_child(UIK.label("Odaya katıldın. Ev sahibinin başlatması bekleniyor...", 18, UIK.C_DIM))
	v.add_child(UIK.label("Gladyatörler:", 20, UIK.C_GOLD))
	_lobby_list = UIK.vbox(4)
	v.add_child(_lobby_list)
	_refresh_lobby()
	if host:
		v.add_child(LUX.big_button("LUDUS'A GİR (Herkes)", func():
			Game.save_game()
			Net.travel("res://scenes/ludus.tscn", "cell"), 0, 62, 24))
	v.add_child(LUX.small_button("Ayrıl", func():
		Net.leave()
		_show_coop(), 0, 48))


func _refresh_lobby() -> void:
	if _lobby_list == null or not is_instance_valid(_lobby_list):
		return
	for c in _lobby_list.get_children():
		c.queue_free()
	for id in Net.players:
		var info: Dictionary = Net.players[id]
		var tag := " (ev sahibi)" if id == 1 else ""
		_lobby_list.add_child(UIK.label("• %s — Sv.%d %s%s" % [info.get("name", "?"), int(info.get("level", 1)), DB.ORIGINS.get(info.get("origin", "trak"), {}).get("tr", ""), tag], 20))
