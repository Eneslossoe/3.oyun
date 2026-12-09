extends Node
## Geliştirme: iki örnekle co-op duman testi (loopback).
## host:   godot --headless --path . res://tests/coop_smoke.tscn -- host
## client: godot --headless --path . res://tests/coop_smoke.tscn -- client

var role := "host"
var t := 0.0
var game: Node
var net: Node
var stage := 0
var t_stage := 0.0
var _last := 0.0
var _doc_pos := Vector3.ZERO

func _ready() -> void:
	role = OS.get_cmdline_user_args()[0]
	game = Game
	net = Net
	game.p["intro_seen"] = true
	game.p["name"] = "Ev" if role == "host" else "Misafir"
	# misafir oda koduyla katılır (loopback adresin kodu; gerçek cihazda ev sahibinin ekranındaki kod)
	var code: String = net.ip_to_code("127.0.0.1")
	var r: String = net.host_game() if role == "host" else net.join_code(net.format_code(code))
	if role != "host":
		print("[client] oda kodu: %s -> %s" % [net.format_code(code), net.code_to_ip(code)])
	print("[%s] bağlantı: %s" % [role, r])
	_to_root.call_deferred()

## Sahne değişimlerinde yaşamak için köke taşın.
func _to_root() -> void:
	var tree := get_tree()
	tree.current_scene = null
	reparent(tree.root)

func log_(s: String) -> void:
	print("[%s t=%.1f] %s" % [role, t, s])

func _remote_count() -> int:
	var n := 0
	for c in get_tree().current_scene.get_children():
		if c is RemotePlayer:
			n += 1
	return n

func _process(delta: float) -> void:
	if net == null:
		return
	var current_scene := get_tree().current_scene
	t += delta
	if t > 100.0:
		log_("SÜRE DOLDU")
		get_tree().quit(1)
		return
	var sc = current_scene
	if sc and sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if role == "host":
		match stage:
			0:
				if net.players.size() >= 2:
					log_("oyuncular: %s" % str(net.players.keys()))
					net.travel("res://scenes/ludus.tscn", "cell")
					stage = 1
					t_stage = t
			1:
				if sc and sc.name == "Ludus" and t - t_stage > 8.0:
					log_("Ludus: uzak oyuncu=%d npc=%d" % [_remote_count(), sc.npcs.size()])
					game.spawn_tag = ""
					net.travel("res://scenes/arena.tscn", "exhibition:")
					stage = 2
					t_stage = t
			2:
				if sc and sc.name == "Arena" and sc.state == "fight" and t - _last > 3.0:
					_last = t
					var es := []
					for e in sc.enemies:
						es.append("%s hp=%.0f hedef=%s" % [e.display_name, e.hp, e.opponent.name if e.opponent else "-"])
					log_("Arena: uzak oyuncu=%d düşman=%s" % [_remote_count(), ", ".join(es)])
					if t - t_stage > 25.0:
						get_tree().quit()
						return
	else:
		if sc and sc.name == "Ludus":
			var doc: Node3D = sc.npcs.get("doctore")
			if doc and t - _last > 2.0:
				_last = t
				log_("Ludus: uzak oyuncu=%d npc=%d doktore=%s kukla=%s hareket=%.2f" % [_remote_count(), sc.npcs.size(), str(doc.global_position.snapped(Vector3.ONE * 0.1)), str(doc.puppet), doc.global_position.distance_to(_doc_pos)])
				_doc_pos = doc.global_position
				for n in get_tree().get_nodes_in_group("local_player"):
					(n as Node3D).global_position += Vector3(0.5, 0, 0)
		elif sc and sc.name == "Arena" and t - _last > 3.0:
			_last = t
			log_("Arena: durum=%s uzak oyuncu=%d düşman=%d" % [sc.state, _remote_count(), sc.enemies.size()])
		if stage == 0 and sc and sc.name == "Arena":
			stage = 1
			t_stage = t
		if stage == 1 and t - t_stage > 30.0:
			get_tree().quit()
			return
