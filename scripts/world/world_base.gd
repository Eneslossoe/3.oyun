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
var nav_region: NavigationRegion3D
var nav_ready := false
## Ortam bölgeleri: ağaçların arasında orman sesi (kuş + yaprak), çarşı merkezinde kalabalık.
var forest_pts := PackedVector2Array()
var market_center := Vector2.INF
var market_r := Vector2(24.0, 80.0) # tam ses / sessizlik yarıçapı
var _zone_t := 0.0
## Dinleyicinin çevresindeki ağaç yoğunluğu (0..1): orman sesi ve ağustos böcekleri için.
var forest_f := 0.0
var soundscape: Soundscape
## Çatılı yerler (oda, revak): içeride yankı artar, dışarının sesi boğuklaşır. Çatılar çarpışmasız
## olduğundan ışınla değil bu kutularla anlaşılır.
var rooms: Array[AABB] = []
## Çatılı ama bir yanı açık yerler (revak, ahır sundurması): biraz yankı, dışarısı boğuklaşmaz.
var porches: Array[AABB] = []

## Vitrin kipi (ana menü arka planı): yalnızca sahne inşa edilir; oyuncu, HUD, ağ eşitlemesi,
## ortam sesi ve günün saati yoktur. Menü bu düğümü set_meta("showcase", saat) ile ekler.
var showcase := false

func _ready() -> void:
	if has_meta("showcase"):
		showcase = true
		rng.seed = 7151
		env = B.environment(self)
		Flora.clear()
		Fauna.clear()
		build()
		for l in get_tree().get_nodes_in_group("flicker"):
			_flicker.append(l)
		var day := B.apply_time(env, float(get_meta("showcase")), 1)
		Flora.set_daylight(day)
		Fauna.set_daylight(day)
		for l in _flicker:
			if is_instance_valid(l):
				(l as OmniLight3D).set_meta("base_e", lerpf(2.6, 1.2, day))
		showcase_ready()
		return
	set_meta("gameplay", true)
	# önceki sahnenin ortam sesleri söner; bu sahne after_spawn'da kendi seslerini açar
	Sfx.stop_amb("", 1.2)
	rng.seed = 7151 # tüm eşlerde aynı yerleşim için sabit tohum
	Game.crumb("%s: kuruluyor" % name)
	env = B.environment(self)
	# doğa kayıtları (gölet, su, canlılar) önceki sahneden kalmasın
	Flora.clear()
	Fauna.clear()
	build()
	soundscape = Soundscape.new()
	soundscape.name = "Soundscape"
	soundscape.world = self
	add_child(soundscape)
	Game.crumb("%s: kuruldu, oyuncu doğuyor" % name)
	_spawn_player()
	Game.crumb("%s: oyuncu doğdu" % name)
	_sync_remotes()
	Net.players_changed.connect(_sync_remotes)
	for l in get_tree().get_nodes_in_group("flicker"):
		_flicker.append(l)
	_update_lighting(true)
	after_spawn()
	Game.crumb("%s: hazır" % name)

## Alt sınıf: vitrin kipinde inşadan sonra (menü arka planı canlandırması).
func showcase_ready() -> void:
	pass

## Alt sınıf: sahneyi inşa et (spawns doldur).
func build() -> void:
	pass

## Alt sınıf: oyuncu doğduktan sonra (müzik, ortam sesi, giriş konuşmaları).
func after_spawn() -> void:
	pass

## Alt sınıf: doğa sesleri için yerler ve ayarlar (Soundscape okur). Anahtarlar: insects (0..1),
## ponds, crows, gulls, pigeons, woodpecker, goats, rooster, dogs, owls (konum dizileri), hawk,
## outdoor_wet / outdoor_room (açık havada yankı: arena gibi taş çanaklarda yüksek).
func soundscape_config() -> Dictionary:
	return {}

## Alt sınıf: ayak altındaki yüzey: "dirt", "grass", "stone", "sand", "leaves".
func surface_at(_p: Vector3) -> String:
	return "dirt"

## 0: açık hava, 1: sundurma/revak altı, 2: kapalı oda.
func covered_at(p: Vector3) -> int:
	for r in rooms:
		if r.has_point(p):
			return 2
	for r in porches:
		if r.has_point(p):
			return 1
	return 0

## Bu noktada atılan adımın sesi (su içindeyse şapırtı).
func step_sound(p: Vector3) -> String:
	if Flora.in_water(p):
		return "step_water"
	return "step_" + surface_at(p)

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
	if showcase:
		for l in _flicker:
			if is_instance_valid(l):
				(l as OmniLight3D).light_energy = (l as OmniLight3D).get_meta("base_e", 1.6) * (0.85 + 0.3 * randf())
		return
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
	_zone_t -= delta
	if _zone_t <= 0.0:
		_zone_t = 0.4
		_update_zones()

func _update_zones() -> void:
	if player == null or not is_instance_valid(player):
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	var night := Game.phase() == "night"
	if not forest_pts.is_empty():
		# 20 m içindeki ağaçlar (yakındakiler daha ağır basar)
		var cnt := 0.0
		for q in forest_pts:
			var d2 := p.distance_squared_to(q)
			if d2 < 400.0:
				cnt += 1.0 - d2 / 400.0
		var f := clampf(cnt / 3.0, 0.0, 1.0)
		forest_f = f
		if night:
			Sfx.amb_volume("forest", -60.0, 1.0)
			Sfx.amb("wind", lerpf(-22.0, -11.0, f), 0.8)
		else:
			Sfx.amb("forest", lerpf(-40.0, -5.0, f), 0.8)
			Sfx.amb("wind", lerpf(-22.0, -15.0, f), 0.8)
	if market_center != Vector2.INF:
		var k := smoothstep(market_r.x, market_r.y, p.distance_to(market_center))
		var h := Game.hour()
		var open := h >= 6.5 and h < 20.5
		Sfx.amb("market", lerpf(-2.0, -26.0, k) - (0.0 if open else 16.0), 0.8)

# ------------------------------------------------------------------ gün / gece
func _update_lighting(first: bool) -> void:
	if not day_night or env.is_empty():
		return
	var day := B.apply_time(env, Game.hour(), int(Game.p.get("day", 1)))
	Flora.set_daylight(day)
	Fauna.set_daylight(day)
	for l in _flicker:
		if is_instance_valid(l):
			(l as OmniLight3D).set_meta("base_e", lerpf(2.6, 1.2, day))

# ------------------------------------------------------------------ yol bulma
## NPC'ler için gezinme ağı: sahnenin statik çarpışmalarından arka planda pişirilir.
## Hazır olana dek NPC'ler düz yürür (Actor bunu kendisi denetler).
func setup_navigation(bounds: AABB) -> void:
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.2)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	# WorldBoundary zemini ayrıştırılmaz: gezinme için ince bir zemin kutusu
	var floor_sb := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(bounds.size.x, 0.2, bounds.size.z)
	fcs.shape = fbs
	floor_sb.add_child(fcs)
	floor_sb.position = Vector3(bounds.get_center().x, -0.1, bounds.get_center().z)
	add_child(floor_sb)
	var nm := NavigationMesh.new()
	nm.cell_size = 0.2
	nm.cell_height = 0.1
	nm.agent_radius = 0.4
	nm.agent_height = 1.7
	nm.agent_max_climb = 0.1
	nm.agent_max_slope = 38.0
	nm.region_min_size = 4.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = bounds
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Nav"
	add_child(nav_region)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func():
		_nav_baked.call_deferred(nm))

func _nav_baked(nm: NavigationMesh) -> void:
	if not is_instance_valid(nav_region):
		return
	nav_region.navigation_mesh = nm
	nav_ready = true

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
	Game.crumb("kişi: %s (%s)" % [dname, model])
	var a: Actor = script_res.new()
	parent.add_child(a)
	a.setup_actor(model, dname, tint)
	a.global_position = pos
	a.rotation.y = yaw
	register_npc(a, key)
	return a

func spawn_fighter(parent: Node, model: String, dname: String, lv: int, pos: Vector3, mult: Dictionary = {}, weapon := "rudis", shield := "wicker", key: String = "", script_res = null, tint: Color = Color.WHITE) -> Fighter:
	Game.crumb("dövüşçü: %s (%s)" % [dname, model])
	var f: Fighter = (script_res.new() if script_res else Fighter.new())
	parent.add_child(f)
	f.setup_fighter(model, dname, lv, mult, tint)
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
		var rng := 40.0 if a.get("arena") == true else 9.0 # arena rakibi bütün kuma bağırır
		if player and player.global_position.distance_to(a.global_position) < rng:
			Game.say(a.display_name, text, t, false)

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
	if not is_inside_tree():
		return # sahne değişirken gelen son paket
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
		# okul arkadaşları yalnızca onlarla idman dövüşündeyken vurulabilir
		if a.has_method("hittable_by") and not (Net.online and not Net.is_host()) and not a.hittable_by(attacker):
			a.friendly_bump(attacker)
			return ""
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
	if a.has_method("hittable_by") and not a.hittable_by(remotes.get(sender)):
		a.friendly_bump(remotes.get(sender))
		return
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
