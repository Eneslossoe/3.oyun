class_name SettingsPanel
## Ayarlar penceresi (ana menü ve duraklatma menüsünde ortak).

static func open(parent: Node, on_close: Callable = Callable()) -> Control:
	var m := UIK.modal(parent, "AYARLAR", 700, 0)
	var root: Control = m["root"]
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var box: VBoxContainer = m["box"]
	var s: Dictionary = Game.settings
	# içerik kaydırılabilir; alttaki düğmeler hep görünür
	var sc := UIK.scroll(430)
	sc.custom_minimum_size.x = 640
	box.add_child(sc)
	var inner := UIK.vbox(10)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)

	# dil: Türkçe / English (seslendirme Türkçe kalır, yazılar çevrilir)
	var lr := UIK.hbox(10)
	lr.add_child(UIK.label("Dil", 22, UIK.C_TEXT))
	var lsp := Control.new()
	lsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(lsp)
	var lbtns: Array[Button] = []
	for code in ["tr", "en"]:
		var lb := Button.new()
		lb.text = "Türkçe" if code == "tr" else "English"
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		lb.toggle_mode = true
		lb.button_pressed = I18n.lang() == code
		lb.custom_minimum_size = Vector2(150, 44)
		lb.add_theme_font_size_override("font_size", 20)
		lbtns.append(lb)
		lr.add_child(lb)
	for i in lbtns.size():
		var code: String = ["tr", "en"][i]
		lbtns[i].pressed.connect(func():
			I18n.set_lang(code)
			for j in lbtns.size():
				lbtns[j].button_pressed = j == i)
	inner.add_child(lr)

	inner.add_child(_slider_row("Bakış hassasiyeti", 0.3, 2.5, float(s["sens"]), func(v): s["sens"] = v))
	inner.add_child(_slider_row("Müzik", 0.0, 1.0, float(s["music"]), func(v):
		s["music"] = v
		Game.apply_settings()))
	inner.add_child(_slider_row("Efektler", 0.0, 1.0, float(s["sfx"]), func(v):
		s["sfx"] = v
		Game.apply_settings()))
	inner.add_child(_slider_row("Konuşmalar", 0.0, 1.0, float(s.get("voice", 1.0)), func(v):
		s["voice"] = v
		Game.apply_settings()))
	if not Voice.tts_voices.is_empty():
		# isteğe bağlı: telefonun Türkçe konuşma sentezi (varsayılan kapalı, karakterlere özgü kayıtlı sesler)
		var tts := CheckBox.new()
		tts.text = "Telefonun Türkçe konuşma sesini kullan"
		tts.button_pressed = bool(s.get("phone_tts", false))
		tts.add_theme_font_size_override("font_size", 22)
		tts.toggled.connect(func(v): s["phone_tts"] = v)
		inner.add_child(tts)
		for pair in [["Erkek sesi", "tts_male", "Doktore", "Kılıcını kaldır, tiro! Gardını unutma."],
				["Kadın sesi", "tts_female", "Fırıncı Myrtale", "Taze ekmek, sıcak puls! Buyur, gladyatör."]]:
			var row := UIK.hbox(10)
			row.add_child(UIK.label(pair[0], 22, UIK.C_TEXT))
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(sp)
			var ob := OptionButton.new()
			ob.add_theme_font_size_override("font_size", 18)
			ob.custom_minimum_size = Vector2(260, 44)
			for i in Voice.tts_voices.size():
				var nm := String(Voice.tts_voices[i]["name"])
				ob.add_item("Ses %d  (%s)" % [i + 1, nm.substr(0, 22)])
			var female: bool = pair[1] == "tts_female"
			ob.selected = clampi(int(s.get(pair[1], 1 if female and Voice.tts_voices.size() > 1 else 0)), 0, Voice.tts_voices.size() - 1)
			var key: String = pair[1]
			var who: String = pair[2]
			var line: String = pair[3]
			ob.item_selected.connect(func(i):
				s[key] = i
				Voice.speak(Voice.voice_for_name(who), line))
			row.add_child(ob)
			inner.add_child(row)

	var q := UIK.hbox(10)
	q.add_child(UIK.label("Grafik", 22, UIK.C_TEXT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.add_child(spacer)
	var names := ["Düşük (eski telefon)", "Orta", "Yüksek"]
	var btns: Array[Button] = []
	for i in 3:
		var b := UIK.button(names[i], Callable(), 0, 46, 16)
		b.toggle_mode = true
		b.button_pressed = int(s["quality"]) == i
		btns.append(b)
		q.add_child(b)
	for i in 3:
		var idx := i
		btns[i].pressed.connect(func():
			s["quality"] = idx
			for j in 3:
				btns[j].button_pressed = j == idx)
	inner.add_child(q)

	var inv := CheckBox.new()
	inv.text = "Dikey bakışı ters çevir"
	inv.button_pressed = bool(s["invert_y"])
	inv.add_theme_font_size_override("font_size", 22)
	inv.toggled.connect(func(v): s["invert_y"] = v)
	inner.add_child(inv)

	var tc := CheckBox.new()
	tc.text = "Dokunmatik kontrolleri göster"
	tc.button_pressed = bool(s.get("touch", Game.is_mobile()))
	tc.add_theme_font_size_override("font_size", 22)
	tc.toggled.connect(func(v): s["touch"] = v)
	inner.add_child(tc)

	var wc := CheckBox.new()
	wc.text = "Görev yerlerini işaretle (hedef simgeleri)"
	wc.button_pressed = bool(s.get("waypoints", true))
	wc.add_theme_font_size_override("font_size", 22)
	wc.toggled.connect(func(v): s["waypoints"] = v)
	inner.add_child(wc)

	var vb := CheckBox.new()
	vb.text = "Titreşim (darbe hissi)"
	vb.button_pressed = bool(s.get("vibrate", true))
	vb.add_theme_font_size_override("font_size", 22)
	vb.toggled.connect(func(v): s["vibrate"] = v)
	inner.add_child(vb)

	var bl := CheckBox.new()
	bl.text = "Kan efektleri"
	bl.button_pressed = bool(s.get("gore", true))
	bl.add_theme_font_size_override("font_size", 22)
	bl.toggled.connect(func(v): s["gore"] = v)
	inner.add_child(bl)

	# kamera: birinci şahıs / omuz üstü üçüncü şahıs
	var cr := UIK.hbox(10)
	cr.add_child(UIK.label("Kamera", 22, UIK.C_TEXT))
	var csp := Control.new()
	csp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.add_child(csp)
	var cbtns: Array[Button] = []
	var cmodes := ["fp", "tp"]
	var cnames := ["Birinci Şahıs", "Üçüncü Şahıs"]
	for i in 2:
		var cb := UIK.button(cnames[i], Callable(), 0, 46, 16)
		cb.toggle_mode = true
		cb.button_pressed = String(s.get("camera", "fp")) == cmodes[i]
		cbtns.append(cb)
		cr.add_child(cb)
	for i in 2:
		var ci := i
		cbtns[i].pressed.connect(func():
			s["camera"] = cmodes[ci]
			for j in 2:
				cbtns[j].button_pressed = j == ci
			root.get_tree().call_group("local_player", "_apply_view_mode"))
	inner.add_child(cr)

	# gizlilik: politika bağlantısı ve reklam izni (UMP) seçenekleri
	var url := Services.privacy_url()
	if url != "" or Services.privacy_options_required():
		inner.add_child(UIK.label("Gizlilik", 22, UIK.C_GOLD))
		var pr := UIK.hbox(10)
		if url != "":
			var pb := UIK.button("Gizlilik Politikası", func(): OS.shell_open(url), 0, 48, 18)
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pr.add_child(pb)
		if Services.privacy_options_required():
			var ob := UIK.button("Reklam Gizlilik Seçenekleri", func(): Services.show_privacy_options(), 0, 48, 18)
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pr.add_child(ob)
		inner.add_child(pr)

	var note := UIK.label("Grafik ayarı bir sonraki sahnede uygulanır.", 16, UIK.C_DIM)
	inner.add_child(note)

	var row := UIK.hbox(10)
	var edit := UIK.button("Düğmeleri düzenle", func(): TouchLayoutEditor.open(root.get_tree()), 0, 56, 20)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var save := UIK.button("Kaydet ve Kapat", func():
		Game.save_settings()
		# dokunmatik göster/gizle hemen uygulansın
		root.get_tree().call_group("touch_controls", "set_editing", false)
		root.queue_free()
		if on_close.is_valid():
			on_close.call(), 0, 56, 20)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(save)
	box.add_child(row)
	return root

static func _slider_row(title: String, mn: float, mx: float, val: float, cb: Callable) -> Control:
	var h := UIK.hbox(10)
	var l := UIK.label(title, 22)
	l.custom_minimum_size.x = 230
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = 0.05
	sl.value = val
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size.y = 40
	h.add_child(sl)
	var vl := UIK.label("%.2f" % val, 20, UIK.C_DIM)
	vl.custom_minimum_size.x = 60
	h.add_child(vl)
	sl.value_changed.connect(func(v):
		vl.text = "%.2f" % v
		cb.call(v))
	return h
