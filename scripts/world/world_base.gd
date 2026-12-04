class_name WorldBase
extends Node3D
## Oynanabilir sahnelerin ortak temeli: oyuncu/HUD kurulumu, co-op eşitleme (oyuncular, NPC'ler,
## isabetler), gün-gece ışığı. Ludus, Agora ve Arena bundan türer.

var player: Player
var hud: Hud
var env := {}
var npcs := {} # net_name -> Actor
var remotes := {} # peer_id -> RemotePlayer
var spawns := {} # etiket -> Transform3D
var allow_pvp := false
var lethal_world := false
var day_night := true
var rng := RandomNumberGenerator.new()
var _npc_sync_t := 0.0
var _npc_counter := 0
var _flicker: Array = []
var _light_t := 0.0

func _ready() -> void:
	set_meta("gameplay", true)
	rng.seed = 7151 # tüm eşlerde aynı yerleşim için sabit tohum
	env = B.environment(self)
	build()
	_spawn_player()
	_sync_remotes()
	Net.players_changed.connect(_sync_remotes)
	for l in get_tree().get_nodes_in_group("flicker"):
		_flicker.append(l)
	_update_lighting(true)
	after_spawn()

## Alt sınıf: sahneyi inşa et (spawns doldur).
func build() -> void:
	pass

## Alt sınıf: oyuncu doğduktan sonra (müzik, ortam sesi, giriş konuşmaları).
func after_spawn() -> void:
	pass

func spawn_point() -> Vector3:
	var t: Transform3D = spawns.get(Game.spawn_tag, spawns.get("default", Transform3D(Basis(), Vector3(0, 1, 0))))
	return t.origin

func _spawn_player() -> void:
	var t: Transform3D = spawns.get(Game.spawn_tag, spawns.get("default", Transform3D(Basis(), Vector3(0, 1, 0))))
	player = Player.new()
	player.name = "LocalPlayer"
	player.world = self
	player.nonlethal = not lethal_world
	# co-op: aynı noktada üst üste doğmasınlar
	var off := Vector3.ZERO
	if Net.online:
		var idx := Net.players.keys().find(Net.my_id())
		off = Vector3((idx % 2) * 1.4 - 0.7, 0, int(idx / 2.0) * 1.4)
	add_child(player)
	player.global_position = t.origin + t.basis * off
	player.rotation.y = t.basis.get_euler().y
	player.yaw = player.rotation.y
	player.rotation.y = 0
	hud = Hud.new()
	add_child(hud)
	hud.player = player
	player.hud = hud

func _process(delta: float) -> void:
	# NPC durum yayını (ev sahibi)
	if Net.online and Net.is_host() and Net.players.size() > 1 and not npcs.is_empty():
		_npc_sync_t -= delta
		if _npc_sync_t <= 0.0:
			_npc_sync_t = 0.1
			var data := []
			for k in npcs:
				var a: Actor = npcs[k]
				if is_instance_valid(a):
					data.append([k, a.net_state()])
			_npc_states.rpc(data)
	# ateş titremesi
	for l in _flicker:
		if is_instance_valid(l):
			(l as OmniLight3D).light_energy = (l as OmniLight3D).get_meta("base_e", 1.6) * (0.85 + 0.3 * randf())
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 0.5
		_update_lighting(false)

# ------------------------------------------------------------------ gün / gece
func _update_lighting(first: bool) -> void:
	if not day_night or env.is_empty():
		return
	var h := Game.hour()
	var sun: DirectionalLight3D = env["sun"]
	var e: Environment = env["env"]
	var sky: ProceduralSkyMaterial = env["sky"]
	# güneş açısı: 6'da doğar, 19'da batar
	var t := clampf((h - 5.5) / 14.0, 0.0, 1.0)
	var elev := sin(t * PI) # 0..1
	var day := clampf((elev - 0.02) * 4.0, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev - 0.15) * 6.0, 0.0, 1.0) * day
	sun.rotation = Vector3(-deg_to_rad(8.0 + elev * 62.0), deg_to_rad(-60.0 + t * 120.0), 0)
	sun.light_energy = lerpf(0.05, 0.9, day)
	sun.light_color = Color(1.0, 0.94, 0.82).lerp(Color(1.0, 0.55, 0.3), dusk).lerp(Color(0.5, 0.6, 1.0), 1.0 - day)
	var night_top := Color(0.02, 0.03, 0.08)
	var night_hor := Color(0.06, 0.07, 0.14)
	sky.sky_top_color = night_top.lerp(Color(0.22, 0.45, 0.78), day)
	sky.sky_horizon_color = night_hor.lerp(Color(0.8, 0.78, 0.7), day).lerp(Color(0.95, 0.55, 0.35), dusk * 0.7)
	sky.ground_horizon_color = sky.sky_horizon_color.darkened(0.2)
	e.ambient_light_energy = lerpf(0.22, 0.55, day)
	e.ambient_light_color = Color(0.35, 0.4, 0.6).lerp(Color(0.72, 0.68, 0.62), day)
	e.fog_light_color = Color(0.08, 0.09, 0.15).lerp(Color(0.82, 0.76, 0.66), day).lerp(Color(0.9, 0.6, 0.45), dusk * 0.5)
	for l in _flicker:
		if is_instance_valid(l):
			(l as OmniLight3D).set_meta("base_e", lerpf(2.6, 1.2, day))

# ------------------------------------------------------------------ NPC kaydı
func register_npc(a: Actor, key: String = "") -> Actor:
	if key == "":
		key = "npc%d" % _npc_counter
	_npc_counter += 1
	a.net_name = key
	a.name = key
	npcs[key] = a
	if Net.online and not Net.is_host():
		a.puppet = true
	return a

func spawn_actor(parent: Node, script_res, model: String, dname: String, pos: Vector3, yaw: float = 0.0, tint: Color = Color.WHITE, key: String = "") -> Actor:
	var a: Actor = script_res.new()
	parent.add_child(a)
	a.setup_actor(model, dname, tint)
	a.global_position = pos
	a.rotation.y = yaw
	register_npc(a, key)
	return a

func spawn_fighter(parent: Node, model: String, dname: String, lv: int, pos: Vector3, mult: Dictionary = {}, weapon := "rudis", shield := "wicker", key: String = "", script_res = null) -> Fighter:
	var f: Fighter = (script_res.new() if script_res else Fighter.new())
	parent.add_child(f)
	f.setup_fighter(model, dname, lv, mult)
	f.global_position = pos
	f.arm(weapon, shield)
	register_npc(f, key)
	return f

@rpc("authority", "unreliable_ordered")
func _npc_states(data: Array) -> void:
	for d in data:
		var a: Actor = npcs.get(d[0])
		if a and is_instance_valid(a):
			a.apply_net_state(d[1])

func npc_said(a: Actor, text: String, t: float) -> void:
	_npc_say.rpc(a.net_name, text, t)

@rpc("authority", "reliable")
func _npc_say(key: String, text: String, t: float) -> void:
	var a: Actor = npcs.get(key)
	if a:
		a.show_bubble(text, t)
		if player and player.global_position.distance_to(a.global_position) < 9.0:
			Game.say(a.display_name, text, t)

# ------------------------------------------------------------------ uzak oyuncular
func _sync_remotes() -> void:
	if not Net.online:
		for k in remotes.keys():
			remotes[k].queue_free()
		remotes.clear()
		return
	for id in Net.players:
		if id == Net.my_id():
			continue
		if not remotes.has(id):
			var r := RemotePlayer.new()
			r.peer_id = id
			r.name = "Remote_%d" % id
			add_child(r)
			r.global_position = spawn_point() + Vector3(0, -50, 0)
			remotes[id] = r
		else:
			remotes[id].refresh_info()
	for k in remotes.keys():
		if not Net.players.has(k):
			remotes[k].queue_free()
			remotes.erase(k)

func send_player_state(pos: Vector3, yaw: float, pitch: float, anim: String, blocking: bool, hpf: float) -> void:
	_pstate.rpc(pos, yaw, pitch, anim, blocking, hpf)

@rpc("any_peer", "unreliable_ordered")
func _pstate(pos: Vector3, yaw: float, pitch: float, anim: String, blocking: bool, hpf: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	var r: RemotePlayer = remotes.get(id)
	if r:
		r.apply_state(pos, yaw, pitch, anim, blocking, hpf)

func all_players() -> Array:
	var arr: Array = []
	if player:
		arr.append(player)
	for k in remotes:
		arr.append(remotes[k])
	return arr

# ------------------------------------------------------------------ isabet yönlendirme
## Yerel oyuncunun saldırısı bir hedefe isabet etti.
func apply_hit(target: Node, dmg: float, heavy: bool, attacker: Node3D) -> String:
	if target is RemotePlayer:
		if not allow_pvp:
			return ""
		_hit_player.rpc_id((target as RemotePlayer).peer_id, dmg * 0.6, attacker.global_position, heavy, player.display_name, false, "")
		return "hit"
	if target is Actor:
		var a: Actor = target
		_show_target(a, dmg)
		if Net.online and not Net.is_host():
			_req_hit.rpc_id(1, a.net_name, dmg, heavy, attacker.global_position, player.display_name)
			return "hit"
		var res: String = a.take_hit(dmg, attacker.global_position, heavy, player.display_name, lethal_world, attacker) if a.has_method("take_hit") else ""
		on_npc_hit_by_player(a, res, player.peer_id)
		return res
	if target.has_method("take_hit"):
		return target.take_hit(dmg, attacker.global_position, heavy, player.display_name, false)
	return ""

func _show_target(a: Actor, dmg: float) -> void:
	if hud:
		var frac := maxf(0.0, a.hp - dmg) / maxf(1.0, a.max_hp)
		hud.set_target(a.display_name, frac)

## Alt sınıf kancası: bir oyuncu NPC'ye vurdu (ev sahibinde).
func on_npc_hit_by_player(_a: Actor, _res: String, _peer: int) -> void:
	pass

@rpc("any_peer", "reliable")
func _req_hit(key: String, dmg: float, heavy: bool, from_pos: Vector3, attacker_name: String) -> void:
	if not Net.is_host():
		return
	var a: Actor = npcs.get(key)
	if a == null or not a.has_method("take_hit"):
		return
	var sender := multiplayer.get_remote_sender_id()
	var res: String = a.take_hit(dmg, from_pos, heavy, attacker_name, lethal_world, remotes.get(sender))
	on_npc_hit_by_player(a, res, sender)
	if res == "parried":
		_hit_feedback.rpc_id(sender, res)

@rpc("authority", "reliable")
func _hit_feedback(res: String) -> void:
	if res == "parried" and player:
		player.shake(0.5)

## NPC bir dövüşçüye vurdu (ev sahibinde çalışır).
func npc_hit_combatant(npc: Actor, target: Node, amount: float, heavy: bool, lethal: bool) -> String:
	if target is Player:
		return (target as Player).take_hit(amount, npc.global_position, heavy, npc.display_name, lethal and lethal_world)
	if target is RemotePlayer:
		_hit_player.rpc_id((target as RemotePlayer).peer_id, amount, npc.global_position, heavy, npc.display_name, lethal and lethal_world, npc.net_name)
		return "hit"
	if target.has_method("take_hit"):
		return target.take_hit(amount, npc.global_position, heavy, npc.display_name, lethal, npc)
	return ""

@rpc("any_peer", "reliable")
func _hit_player(dmg: float, from_pos: Vector3, heavy: bool, attacker_name: String, lethal: bool, npc_key: String) -> void:
	if player == null:
		return
	var res := player.take_hit(dmg, from_pos, heavy, attacker_name, lethal)
	if res == "parried" and npc_key != "":
		_npc_parried.rpc_id(1, npc_key)

@rpc("any_peer", "reliable")
func _npc_parried(key: String) -> void:
	var f = npcs.get(key)
	if f is Fighter:
		(f as Fighter).on_strike_result("parried")

# ------------------------------------------------------------------ olaylar
## Ev sahibinden belirli bir oyuncuya ya da herkese olay gönder (kind + argüman).
func send_event(peer: int, kind: String, args: Array = []) -> void:
	if peer == Net.my_id() or not Net.online:
		on_event(kind, args)
	else:
		_event.rpc_id(peer, kind, args)

func broadcast_event(kind: String, args: Array = []) -> void:
	if Net.online:
		_event.rpc(kind, args)
	on_event(kind, args)

@rpc("any_peer", "reliable")
func _event(kind: String, args: Array) -> void:
	on_event(kind, args)

## İstemciden ev sahibine istek.
func request(kind: String, args: Array = []) -> void:
	if not Net.online or Net.is_host():
		on_request(Net.my_id(), kind, args)
	else:
		_request.rpc_id(1, kind, args)

@rpc("any_peer", "reliable")
func _request(kind: String, args: Array) -> void:
	if Net.is_host():
		on_request(multiplayer.get_remote_sender_id(), kind, args)

func on_event(_kind: String, _args: Array) -> void:
	pass

func on_request(_peer: int, _kind: String, _args: Array) -> void:
	pass

## Ev sahibinde: peer kimliğinden dövüşçü düğümü (yerel oyuncu ya da kukla).
func combatant_for(peer: int) -> Node3D:
	if peer == Net.my_id() or not Net.online:
		return player
	return remotes.get(peer)

func on_player_yield(_p: Player, _by: String) -> void:
	pass

func on_player_down(_p: Player) -> void:
	pass
