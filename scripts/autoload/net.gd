extends Node
## Co-op ağ katmanı (ENet). En fazla 4 oyuncu. Yerel ağda (Wi-Fi) oda yayını + IP ile katılma.

signal players_changed
signal joined_ok
signal join_failed(reason: String)
signal server_lost
signal lan_list_changed
signal chat(from: String, text: String)

const PORT := 24760
const DISCOVERY_PORT := 24761
const MAX_PLAYERS := 4
const GAME_TAG := "ludus_ephesius_v1"

var players := {} # peer_id -> bilgi sözlüğü
var online := false
var lan_hosts := {} # ip -> {name, count, t}

var _peer: ENetMultiplayerPeer
var _bcast: PacketPeerUDP
var _listen: PacketPeerUDP
var _bcast_t := 0.0
var _time_sync_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)

func is_host() -> bool:
	return not online or multiplayer.is_server()

func my_id() -> int:
	return multiplayer.get_unique_id() if online else 1

func my_info() -> Dictionary:
	var p: Dictionary = Game.p
	return {"name": p.get("name", "Gladyatör"), "level": p.get("level", 1), "armor": p.get("armor", "rags"),
		"weapon": p.get("weapon", "rudis"), "shield": p.get("shield", "wicker"), "origin": p.get("origin", "trak")}

func player_count() -> int:
	return players.size() if online else 1

# ------------------------------------------------------------ kur / katıl
func host_game() -> String:
	leave()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		return "Sunucu açılamadı (port %d meşgul olabilir)" % PORT
	multiplayer.multiplayer_peer = _peer
	online = true
	players = {1: my_info()}
	_bcast = PacketPeerUDP.new()
	_bcast.set_broadcast_enabled(true)
	_bcast.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	players_changed.emit()
	return "OK"

func join_game(ip: String) -> String:
	leave()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip.strip_edges(), PORT)
	if err != OK:
		return "Bağlanılamadı"
	multiplayer.multiplayer_peer = _peer
	online = true
	return "OK"

func leave() -> void:
	if _peer:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	players.clear()
	if _bcast:
		_bcast.close()
		_bcast = null

func start_lan_scan() -> void:
	stop_lan_scan()
	_listen = PacketPeerUDP.new()
	if _listen.bind(DISCOVERY_PORT) != OK:
		_listen = null
	lan_hosts.clear()

func stop_lan_scan() -> void:
	if _listen:
		_listen.close()
		_listen = null

func local_ips() -> Array:
	var res: Array = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and not a.begins_with("172.17.")):
			res.append(a)
	return res

func _process(delta: float) -> void:
	if _bcast and online and multiplayer.is_server():
		_bcast_t -= delta
		if _bcast_t <= 0.0:
			_bcast_t = 1.0
			var msg := JSON.stringify({"g": GAME_TAG, "n": Game.p.get("name", "?"), "c": players.size()})
			_bcast.put_packet(msg.to_utf8_buffer())
	if _listen:
		var changed := false
		while _listen.get_available_packet_count() > 0:
			var pkt := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var d = JSON.parse_string(pkt.get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and d.get("g", "") == GAME_TAG:
				lan_hosts[ip] = {"name": d.get("n", "?"), "count": int(d.get("c", 1)), "t": Time.get_ticks_msec()}
				changed = true
		for ip in lan_hosts.keys():
			if Time.get_ticks_msec() - int(lan_hosts[ip]["t"]) > 4000:
				lan_hosts.erase(ip)
				changed = true
		if changed:
			lan_list_changed.emit()
	# zaman eşitleme (host -> herkes)
	if online and multiplayer.is_server() and players.size() > 1:
		_time_sync_t -= delta
		if _time_sync_t <= 0.0:
			_time_sync_t = 5.0
			_sync_time.rpc(Game.time_min, int(Game.p.get("day", 1)))

# ------------------------------------------------------------ olaylar
func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server() and players.size() >= MAX_PLAYERS:
		_peer.disconnect_peer(id)

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		var n: String = players[id].get("name", "?")
		players.erase(id)
		Game.toast("%s oyundan ayrıldı" % n, Color(1, 0.6, 0.4))
		if multiplayer.is_server():
			_sync_players.rpc(players)
		players_changed.emit()

func _on_connected() -> void:
	_register.rpc_id(1, my_info())
	joined_ok.emit()

func _on_conn_failed() -> void:
	leave()
	join_failed.emit("Bağlantı başarısız. IP adresini ve aynı Wi-Fi ağında olduğunuzu kontrol edin.")

func _on_server_lost() -> void:
	leave()
	server_lost.emit()
	Game.toast("Ev sahibiyle bağlantı koptu", Color(1, 0.4, 0.4))
	Game.goto_scene("res://scenes/main_menu.tscn")

# ------------------------------------------------------------ RPC
@rpc("any_peer", "reliable")
func _register(info: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = info
	Game.toast("%s okula katıldı!" % info.get("name", "?"), Color(0.5, 1, 0.6))
	_sync_players.rpc(players)
	players_changed.emit()
	# yeni gelene mevcut sahneyi bildir
	var sc := get_tree().current_scene
	if sc and sc.scene_file_path != "res://scenes/main_menu.tscn":
		_goto.rpc_id(id, sc.scene_file_path, "")

@rpc("authority", "reliable")
func _sync_players(p: Dictionary) -> void:
	players = p
	players_changed.emit()

func update_my_info() -> void:
	if not online:
		return
	if multiplayer.is_server():
		players[1] = my_info()
		_sync_players.rpc(players)
		players_changed.emit()
	else:
		_register.rpc_id(1, my_info())

## Sahne değişimi: herkes birlikte gider (sadece host yürütür).
func travel(path: String, tag: String = "") -> void:
	if not online:
		Game.goto_scene(path, tag)
		return
	if multiplayer.is_server():
		_goto.rpc(path, tag)
		Game.goto_scene(path, tag)
	else:
		_request_travel.rpc_id(1, path, tag)

@rpc("any_peer", "reliable")
func _request_travel(path: String, tag: String) -> void:
	if multiplayer.is_server():
		var who: String = players.get(multiplayer.get_remote_sender_id(), {}).get("name", "?")
		Game.toast("%s yolculuk başlattı" % who)
		travel(path, tag)

@rpc("authority", "reliable")
func _goto(path: String, tag: String) -> void:
	Game.goto_scene(path, tag)

@rpc("authority", "unreliable")
func _sync_time(t: float, day: int) -> void:
	Game.time_min = t
	if int(Game.p.get("day", 1)) < day:
		Game.p["day"] = day

func send_chat(text: String) -> void:
	if online:
		_chat.rpc(Game.p.get("name", "?"), text)
	chat.emit(Game.p.get("name", "?"), text)

@rpc("any_peer", "reliable")
func _chat(from: String, text: String) -> void:
	chat.emit(from, text)
