extends Node3D
## Ana menü: 3B arka plan (alacakaranlıkta ludus avlusu), yeni oyun / devam / co-op lobisi / ayarlar.

var ui: Control
var panel: Control
var cam: Camera3D
var _t := 0.0
var _lobby_list: VBoxContainer
var _lobby_status: Label
var _lan_box: VBoxContainer
var _ip_edit: LineEdit
var _origin := "trak"

func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_scene()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.theme = UIK.theme()
	layer.add_child(ui)
	Game.crumb("ana menü")
	if not Game.last_crash.is_empty():
		_show_crash()
	else:
		_show_main()
	Sfx.play_music("menu", 1.5, -6.0)
	Sfx.stop_amb("", 1.0)
	Sfx.amb("fire", -10.0, 2.0)
	Net.players_changed.connect(_refresh_lobby)
	Net.lan_list_changed.connect(_refresh_lan)
	Net.joined_ok.connect(func(): _show_lobby(false))
	Net.join_failed.connect(func(r):
		if _lobby_status:
			_lobby_status.text = r)

# ------------------------------------------------------------------ 3B arka plan
func _build_scene() -> void:
	var e := B.environment(self, Vector3(-12, 120, 0), 1.0)
	var env: Environment = e["env"]
	B.apply_time(e, 18.9, 3)
	(e["sun"] as DirectionalLight3D).light_energy = 0.7
	env.ambient_light_color = Color(0.5, 0.42, 0.45)
	env.ambient_light_energy = 0.5
	env.fog_light_color = Color(0.6, 0.35, 0.25)
	env.fog_density = 0.01
	B.ground(self, 200, B.mat("sand", 0.6))
	var wall := B.mat("sandstone", 0.35)
	B.box(self, Vector3(40, 5, 1), Vector3(0, 2.5, -12), wall)
	for i in 7:
		B.column(self, Vector3(-9 + i * 3, 0, -8), 4.6, 0.3)
	B.box(self, Vector3(22, 0.5, 0.6), Vector3(0, 4.85, -8), B.mat("plaster", 0.3), false)
	for x in [-6.0, 6.0]:
		B.prop(self, "brazier", Vector3(x, 0, -3))
		B.fire(self, Vector3(x, 0.85, -3), 1.1)
	for z in [-5.0, -1.0]:
		B.prop(self, "palus", Vector3(-8, 0, z))
	B.prop(self, "weaponrack", Vector3(8, 0, -6), -0.4)
	var d := Humanoid.new()
	add_child(d)
	d.setup("doctore")
	d.position = Vector3(0.3, 0, -4.5)
	d.rotation.y = 0.0
	d.play("breath")
	var g1 := Humanoid.new()
	add_child(g1)
	g1.setup("murmillo")
	g1.position = Vector3(-1.6, 0, -1.2)
	g1.rotation.y = -PI * 0.6
	g1.play("combat_idle")
	g1.hold_weapon(Gear.weapon("gladius"))
	g1.hold_shield(Gear.shield("scutum"))
	var g2 := Humanoid.new()
	add_child(g2)
	g2.setup("hoplo")
	g2.position = Vector3(1.8, 0, -1.0)
	g2.rotation.y = PI * 0.6
	g2.play("combat_idle")
	g2.hold_weapon(Gear.weapon("spatha"))
	g2.hold_shield(Gear.shield("aspis"))
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	cam.current = true
	_update_cam(0.0)

func _update_cam(t: float) -> void:
	var a := sin(t * 0.07) * 0.35
	cam.position = Vector3(sin(a) * 7.5 + 2.2, 1.7 + sin(t * 0.11) * 0.15, cos(a) * 7.5 + 1.0)
	cam.look_at(Vector3(-0.8, 1.2, -2.2), Vector3.UP)

func _process(delta: float) -> void:
	_t += delta
	_update_cam(_t)
	for l in get_tree().get_nodes_in_group("flicker"):
		(l as OmniLight3D).light_energy = 2.2 * (0.85 + 0.3 * randf())

# ------------------------------------------------------------------ paneller
func _clear() -> VBoxContainer:
	if panel:
		panel.queue_free()
	var p := UIK.panel(22, Color(0.06, 0.04, 0.03, 0.82))
	p.position = Vector2(40, 40)
	p.custom_minimum_size = Vector2(520, 0)
	ui.add_child(p)
	panel = p
	var v := UIK.vbox(10)
	p.add_child(v)
	return v

func _title(v: VBoxContainer) -> void:
	var t := UIK.label("LVDVS EPHESIVS", 60, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	t.add_theme_constant_override("outline_size", 6)
	t.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.02))
	v.add_child(t)
	v.add_child(UIK.label("Efes Gladyatörleri · MS 155, Asia Eyaleti", 20, UIK.C_DIM))

func _show_main() -> void:
	var v := _clear()
	_title(v)
	v.add_child(Control.new())
	if Game.has_save():
		v.add_child(UIK.button("Devam Et", func():
			if Game.load_game():
				Net.leave()
				Game.goto_scene("res://scenes/ludus.tscn", "cell"), 0, 64, 26))
	v.add_child(UIK.button("Yeni Oyun", func(): _show_new(false), 0, 64, 26))
	v.add_child(UIK.button("Co-op (Yerel Ağ, 4 kişi)", _show_coop, 0, 64, 26))
	v.add_child(UIK.button("Nasıl Oynanır", _show_help, 0, 56, 22))
	v.add_child(UIK.button("Ayarlar", func(): SettingsPanel.open(ui), 0, 56, 22))
	if not OS.has_feature("web"):
		v.add_child(UIK.button("Çıkış", func(): get_tree().quit(), 0, 52, 20))
	var c := UIK.label("Modeller: Meshy AI · Animasyonlar: Meshy + Quaternius (CC0) · Godot 4", 14, Color(0.7, 0.62, 0.55))
	v.add_child(c)

## Önceki oturum çöktüyse: son adımlar ve hata satırları (ekran görüntüsü alınsın diye).
func _show_crash() -> void:
	var v := _clear()
	panel.custom_minimum_size = Vector2(1000, 0)
	v.add_child(UIK.label("OYUN GEÇEN SEFER BEKLENMEDİK ŞEKİLDE KAPANDI", 26, Color(1, 0.6, 0.4), HORIZONTAL_ALIGNMENT_LEFT, true))
	var info := UIK.label("Bu ekranın görüntüsünü gönderirsen sorunu bulmamı çok kolaylaştırır. Kapanmadan önceki son adımlar:", 17, UIK.C_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 950
	v.add_child(info)
	var log := UIK.label("\n".join(Game.last_crash), 13, Color(0.95, 0.9, 0.8))
	log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log.custom_minimum_size.x = 950
	v.add_child(log)
	if Game.crash_lowered_quality:
		var q := UIK.label("Güvenli kip: grafik kalitesi \"Düşük\"e alındı (3B ağaçlar ve gölgeler kapalı). Oyun böyle açılıyorsa bunu da yaz; Ayarlar'dan geri açabilirsin.", 16, UIK.C_GOLD)
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.custom_minimum_size.x = 950
		v.add_child(q)
	v.add_child(UIK.button("Tamam", func():
		Game.last_crash = PackedStringArray()
		_show_main(), 220, 56))

func _show_new(for_coop: bool) -> void:
	var v := _clear()
	panel.custom_minimum_size = Vector2(640, 0)
	v.add_child(UIK.label("YENİ GLADYATÖR", 36, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIK.label("Adın:", 20))
	var name_edit := LineEdit.new()
	name_edit.text = ["Spartakos", "Kelados", "Priskos", "Tetraites", "Flamma", "Marcus"][randi() % 6]
	name_edit.max_length = 18
	name_edit.custom_minimum_size.y = 54
	v.add_child(name_edit)
	v.add_child(UIK.label("Nereden geldin?", 20))
	var desc := UIK.label("", 18, UIK.C_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 590
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var btns := {}
	for k in DB.ORIGINS:
		var o: Dictionary = DB.ORIGINS[k]
		var key: String = k
		var b := UIK.button(o["tr"], Callable(), 290, 54, 20)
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
	var row := UIK.hbox(10)
	row.add_child(UIK.button("Geri", _show_main, 180, 56))
	var start := UIK.button("Ludus'a Gir" if not for_coop else "Karakteri Oluştur", func():
		var nm := name_edit.text.strip_edges()
		if nm == "":
			nm = "Gladyatör"
		Game.new_profile(nm, _origin)
		Game.save_game()
		if for_coop:
			_show_coop()
		else:
			Net.leave()
			Game.goto_scene("res://scenes/ludus.tscn", "cell"), 300, 56)
	row.add_child(start)
	v.add_child(row)

func _show_help() -> void:
	var v := _clear()
	panel.custom_minimum_size = Vector2(760, 0)
	v.add_child(UIK.label("NASIL OYNANIR", 34, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.fit_content = true
	txt.custom_minimum_size = Vector2(720, 0)
	txt.add_theme_font_size_override("normal_font_size", 18)
	txt.add_theme_font_size_override("bold_font_size", 18)
	txt.text = """[b][color=#f0c060]Telefonda:[/color][/b] Sol alttaki joystick ile yürü, ekranın sağını sürükleyerek etrafına bak. Kılıç düğmesi: dokun = hafif saldırı, basılı tut = ağır saldırı. Kalkan: basılı tut (tam zamanında basarsan SAVUŞTURMA). Ok: kaçınma, yukarı ok: zıpla, şimşek: koş. El düğmesi yakındaki kişi ve nesnelerle etkileşim içindir.
[b][color=#f0c060]Bilgisayarda:[/color][/b] WASD, fare, Sol tık saldırı (basılı = ağır), Sağ tık kalkan, Boşluk zıpla, Shift koş, Q kaçın, E etkileşim, C karakter, Esc menü.

[b][color=#f0c060]Ludus hayatı:[/color][/b] 07:00 içtima, sonra Doktore'nin görevleri (palus, dönen direk, taş, değirmen, atlar, idman dövüşü). Yemeğini mutfakta ye, tuvaleti kullan, gece yatağında uyu (oyun kaydedilir). Açlık, enerji ve tuvalet ihtiyacını ihmal etme.
[b][color=#f0c060]Gelişim:[/color][/b] Nitelikler kullandıkça gelişir; seviye atladıkça puan dağıtırsın. Seviye 3'te turnuvalara katılabilirsin; Doktore'nin güvenini (20) de kazanınca kasabaya çıkabilirsin. Turnuvalar her 3 günde bir. Silah ve zırhlar seviyeyle açılır — Spartalı zırhı için seviye 16!
[b][color=#f0c060]Co-op:[/color][/b] Aynı Wi-Fi ağındaki 4 kişiye kadar oyuncu. Biri oda kurar, diğerleri listeden ya da IP ile katılır."""
	v.add_child(txt)
	v.add_child(UIK.button("Geri", _show_main, 0, 52))

# ------------------------------------------------------------------ co-op lobisi
func _show_coop() -> void:
	if not Game.has_save():
		_show_new(true)
		return
	Game.load_game()
	var v := _clear()
	panel.custom_minimum_size = Vector2(640, 0)
	v.add_child(UIK.label("CO-OP (YEREL AĞ)", 34, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIK.label("Karakterin: %s · Sv.%d %s" % [Game.p["name"], int(Game.p["level"]), Game.rank_name()], 19, UIK.C_TEXT))
	v.add_child(UIK.label("Herkes aynı Wi-Fi ağında olmalı. Ev sahibinin dünyası (gün, saat) kullanılır; herkes kendi karakteriyle oynar.", 16, UIK.C_DIM))
	v.add_child(UIK.button("Oda Kur (Ev Sahibi)", func():
		var r := Net.host_game()
		if r != "OK":
			Game.toast(r, Color(1, 0.5, 0.4))
			return
		_show_lobby(true), 0, 60, 24))
	v.add_child(UIK.label("Yakındaki odalar:", 20, UIK.C_GOLD))
	_lan_box = UIK.vbox(6)
	v.add_child(_lan_box)
	Net.start_lan_scan()
	_refresh_lan()
	var row := UIK.hbox(8)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "Ev sahibinin IP adresi (ör. 192.168.1.5)"
	_ip_edit.custom_minimum_size = Vector2(400, 54)
	row.add_child(_ip_edit)
	row.add_child(UIK.button("Bağlan", func(): _join(_ip_edit.text), 160, 54))
	v.add_child(row)
	_lobby_status = UIK.label("", 17, Color(1, 0.7, 0.5))
	v.add_child(_lobby_status)
	v.add_child(UIK.button("Karakteri Değiştir (Yeni)", func(): _show_new(true), 0, 48, 18))
	v.add_child(UIK.button("Geri", func():
		Net.stop_lan_scan()
		Net.leave()
		_show_main(), 0, 50))

func _join(ip: String) -> void:
	if ip.strip_edges() == "":
		_lobby_status.text = "Bir IP adresi gir ya da listeden seç."
		return
	_lobby_status.text = "Bağlanılıyor: %s ..." % ip
	var r := Net.join_game(ip)
	if r != "OK":
		_lobby_status.text = r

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
		_lan_box.add_child(UIK.button("%s'in odası  (%d/4)  —  %s" % [h["name"], int(h["count"]), addr], func(): _join(addr), 0, 52, 19))

func _show_lobby(host: bool) -> void:
	Net.stop_lan_scan()
	var v := _clear()
	panel.custom_minimum_size = Vector2(600, 0)
	v.add_child(UIK.label("LOBİ", 38, UIK.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	if host:
		var ips := Net.local_ips()
		v.add_child(UIK.label("Odan açık. Arkadaşların bu adresle katılabilir:", 18, UIK.C_DIM))
		v.add_child(UIK.label(", ".join(ips) if not ips.is_empty() else "(IP bulunamadı — Wi-Fi'a bağlı mısın?)", 26, Color(0.7, 0.95, 1.0), HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		v.add_child(UIK.label("Odaya katıldın. Ev sahibinin başlatması bekleniyor...", 18, UIK.C_DIM))
	v.add_child(UIK.label("Gladyatörler:", 20, UIK.C_GOLD))
	_lobby_list = UIK.vbox(4)
	v.add_child(_lobby_list)
	_refresh_lobby()
	if host:
		v.add_child(UIK.button("LUDUS'A GİR (Herkes)", func():
			Game.save_game()
			Net.travel("res://scenes/ludus.tscn", "cell"), 0, 64, 26))
	v.add_child(UIK.button("Ayrıl", func():
		Net.leave()
		_show_coop(), 0, 50))

func _refresh_lobby() -> void:
	if _lobby_list == null or not is_instance_valid(_lobby_list):
		return
	for c in _lobby_list.get_children():
		c.queue_free()
	for id in Net.players:
		var info: Dictionary = Net.players[id]
		var tag := " (ev sahibi)" if id == 1 else ""
		_lobby_list.add_child(UIK.label("• %s — Sv.%d %s%s" % [info.get("name", "?"), int(info.get("level", 1)), DB.ORIGINS.get(info.get("origin", "trak"), {}).get("tr", ""), tag], 20))
