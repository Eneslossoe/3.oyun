extends SceneTree
## Geliştirme: sohbetlerin gerçekten başladığını denetler. İdmanda Doktore'nin adıyla düzeltmeleri
## ve öğrencinin cevabı, iş/yemek saatinde okul arkadaşlarının karşılıklı sohbetleri, kasabada satıcı
## nidaları. Her konuşma balonunu yazdırır, sesi (klip) eksik cümleleri sayar.
## godot --headless --path . --script res://tests/convo_test.gd

var t := 0.0
var stage := -1
var stage_t := 0.0
var placed := 0.0
var game: Node
var voice: Node
var seen := {}
var said := 0
var missing := 0
var counts := {}
const STAGES := [
	# sahne, saat, süre, oyuncuyu kimin yanına koy
	["res://scenes/ludus.tscn", 9.3, 60.0, "doctore"],
	["res://scenes/ludus.tscn", 14.0, 100.0, "chat"],
	["res://scenes/ludus.tscn", 12.1, 70.0, "eat"],
	["res://scenes/town.tscn", 10.0, 60.0, "merchants"],
]

func _initialize() -> void:
	game = root.get_node("Game")
	voice = root.get_node("Voice")
	game.p["intro_seen"] = true

func _process(delta: float) -> bool:
	t += delta
	if stage < 0 or stage_t <= 0.0:
		if stage >= 0:
			print("[sohbet] aşama %d bitti: %s" % [stage, str(counts)])
		stage += 1
		counts = {}
		if stage >= STAGES.size():
			print("[sohbet] toplam %d cümle, sesi eksik %d" % [said, missing])
			quit()
			return true
		var s: Array = STAGES[stage]
		game.time_min = float(s[1]) * 60.0
		change_scene_to_file(s[0])
		stage_t = float(s[2])
		placed = 0.0
		seen.clear()
		return false
	stage_t -= delta
	var sc = current_scene
	if sc == null or sc.get("player") == null:
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	var s: Array = STAGES[stage]
	# saati sabit tut (aşama boyunca aynı faz), oyuncuyu gruba yakın tut
	game.time_min = float(s[1]) * 60.0
	placed -= delta
	if placed <= 0.0 and float(s[2]) - stage_t > 6.0:
		placed = 8.0
		var at := _target(sc, String(s[3]))
		if at != Vector3.INF and sc.player.global_position.distance_to(at) > 7.0:
			sc.player.global_position = at + Vector3(3.0, 0.2, 3.0)
			print("[sohbet] aşama %d (%s, saat %.1f): oyuncu %s" % [stage, s[3], game.hour(), str(sc.player.global_position)])
	if sc.get("_convo") != null and not sc._convo.is_empty() and int(sc._convo["i"]) == 0 and not sc._convo.has("_seen"):
		sc._convo["_seen"] = true
		print("  [diyalog başladı] %s" % ", ".join(sc._convo["who"].map(func(c): return c.display_name)))
	for a in sc.find_children("*", "Actor", true, false):
		var b: Label3D = a.get("_bubble")
		if b == null or not b.visible:
			continue
		var key := str(a.get_instance_id())
		if seen.get(key, "") == b.text:
			continue
		seen[key] = b.text
		said += 1
		var miss := 0
		for part in voice.split(b.text):
			if voice._clip(a.voice, part) == null:
				miss += 1
		missing += mini(miss, 1)
		var kind: String = a.get_script().get_global_name()
		counts[kind] = int(counts.get(kind, 0)) + 1
		print("  %5.1f  %-10s %-12s %s%s" % [game.hour(), kind, a.display_name, b.text, "  [SES YOK]" if miss > 0 else ""])
	return false

func _target(sc: Node, what: String) -> Vector3:
	match what:
		"doctore":
			for a in sc.find_children("*", "Doctore", true, false):
				return a.global_position
		"merchants":
			if sc.get("merchants") and not sc.merchants.is_empty():
				return sc.merchants[0][0].global_position
		_:
			var sum := Vector3.ZERO
			var n := 0
			for c in sc.comrades:
				if c.routine == what:
					sum += c.global_position
					n += 1
			if n > 0:
				return sum / n
	return Vector3.INF
