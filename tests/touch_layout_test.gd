extends SceneTree
## Geliştirme: dokunmatik düğme düzenleyicisini dene. Ludus'u aç, düzenleyicide Saldırı düğmesini
## sürükle ve büyüt, kaydet; oyundaki düğmenin yeni yerini/boyutunu doğrula. Ekran görüntüsü için
## xvfb altında çalıştır: godot --path . --script res://tests/touch_layout_test.gd -- out_prefix
## (headless sürücüde dokunma olayları işlenmez: xvfb altında çalıştırın)

var t := 0.0
var step := 0
var ed # TouchLayoutEditor (sınıf adları autoload'lardan önce derlenmesin diye yüklenerek)
var prefix := ""
var ok := true

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else ""
	var g = root.get_node("Game")
	g.p["intro_seen"] = true
	g.settings["touch"] = true
	g.settings.erase("touch_layout")
	g.settings.erase("touch_alpha")
	change_scene_to_file("res://scenes/ludus.tscn")

func _shot(n: String) -> void:
	if prefix != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_%s.png" % [prefix, n])

func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

func _drag(idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	Input.parse_input_event(e)

func _attack_btn(sc) -> Dictionary:
	for b in sc.hud.touch._buttons:
		if b["id"] == "attack":
			return b
	return {}

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc and sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if t < 2.0:
		return false
	var sz: Vector2 = root.get_visible_rect().size
	match step:
		0:
			var b := _attack_btn(sc)
			var n: Control = b["node"]
			print("[touch] varsayılan saldırı merkezi=", n.position + n.size * 0.5, " r=", b["r"])
			ed = load("res://scripts/ui/touch_layout_editor.gd").open(self)
			step = 1
		1:
			var c: Vector2 = ed._items["attack"]["c"]
			_touch(0, c, true)
			step = 2
		2:
			_drag(0, Vector2(420, 430))
			step = 3
		3:
			_touch(0, Vector2(420, 430), false)
			ed._resize(0.1)
			ed._resize(0.1)
			ed._resize(0.1)
			ed._select("joy")
			ed._items["joy"]["c"] = Vector2(230, sz.y - 200)
			ed._apply("joy")
			step = 4
		4, 5, 6:
			step += 1
		7:
			_shot("editor")
			ed._save()
			step = 8
		8, 9, 10:
			step += 1
		11:
			var b := _attack_btn(sc)
			var n: Control = b["node"]
			var c: Vector2 = n.position + n.size * 0.5
			print("[touch] kayıttan sonra saldırı merkezi=", c, " r=", b["r"], " düzen=", root.get_node("Game").settings.get("touch_layout"))
			if c.distance_to(Vector2(420, 430)) > 2.0 or absf(float(b["r"]) - 82.0 * 1.3) > 0.5:
				ok = false
				print("[touch] HATA: düğme yeni yerinde/boyutunda değil")
			var tc = sc.hud.touch
			print("[touch] joystick merkezi=", tc._joy_center, " yarıçap=", tc._joy_radius)
			if tc._joy_center.distance_to(Vector2(230, sz.y - 200)) > 2.0:
				ok = false
				print("[touch] HATA: joystick yeni yerinde değil")
			# encode/decode gidiş-dönüş
			var TC = load("res://scripts/ui/touch_controls.gd")
			var e: Dictionary = TC.encode(Vector2(100, 600), 1.2, sz)
			var d: Vector2 = TC.decode(e, sz)
			if d.distance_to(Vector2(100, 600)) > 0.2:
				ok = false
				print("[touch] HATA: encode/decode ", e, " -> ", d)
			_shot("after")
			step = 12
		12:
			print("[touch] ", "TAMAM" if ok else "BAŞARISIZ")
			# testin ayarları kalıcı olmasın
			var g = root.get_node("Game")
			g.settings.erase("touch_layout")
			g.settings.erase("touch_alpha")
			g.save_settings()
			quit(0 if ok else 1)
			return true
	return false
