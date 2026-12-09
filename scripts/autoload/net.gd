extends Node
## Co-op ağ katmanı (ENet). En fazla 4 oyuncu. Yerel ağda (Wi-Fi) oda yayını + ODA KODU ile katılma.
## Oda kodu, ev sahibinin yerel ağ adresini kısa ve okunaklı bir koda çevirir (ör. KHT-4QM);
## katılan önce yayında aynı kodu arar, bulamazsa kodu çözüp doğrudan bağlanır. Sunucu gerekmez.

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
var lan_hosts := {} # ip -> {name, count, t, code}
var room_code := "" # ev sahibiyken: bu odanın kodu (ayraçsız)

## Karışan harfler (0/O, 1/I) yok.
const CODE_ABC := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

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
		"weapon": Game.eq_weapon(), "shield": Game.eq_shield(), "origin": p.get("origin", "trak"),
		"class": p.get("class", "tiro"), "finish": Game.look("weapon_finish"), "paint": Game.look("shield_paint"),
		"costume": Game.look("costume")}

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
	room_code = ip_to_code(preferred_ip())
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
	room_code = ""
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

## Oda kodundan katıl: önce yerel yayında aynı kodlu odayı arar, yoksa kodu çözer.
func join_code(code: String) -> String:
	var c := normalize_code(code)
	if c == "":
		return "Bir oda kodu gir."
	for ip in lan_hosts:
		if String(lan_hosts[ip].get("code", "")) == c:
			return join_game(String(ip))
	var ip2 := code_to_ip(c)
	if ip2 == "":
		return "Geçersiz oda kodu. Harfleri kontrol et."
	return join_game(ip2)

## Kodlar için yerel adres: önce 192.168.x.x, sonra 10.x, sonra 172.16-31.x
func preferred_ip() -> String:
	var ips := local_ips()
	for pre in ["192.168.", "10.", "172."]:
		for a in ips:
			if String(a).begins_with(pre):
				return a
	return ""

static func normalize_code(code: String) -> String:
	var out := ""
	for ch in code.to_upper():
		if CODE_ABC.contains(ch):
			out += ch
	return out

## Görüntüleme: KHT-4QM / ABCD-EFGH
static func format_code(c: String) -> String:
	if c.length() == 6:
		return c.substr(0, 3) + "-" + c.substr(3)
	if c.length() == 8:
		return c.substr(0, 4) + "-" + c.substr(4)
	return c

static func _check(v: int, bits: int) -> int:
	return ((v * 2654435761) >> 11) & ((1 << bits) - 1)

const _MIX_M1 := 0x2C9277B5
const _MIX_M2 := 0x1B873593
const _MIX_K := 0x165667B1

static func _inv(m: int, mask: int) -> int:
	var x := m
	for i in 6:
		x = (x * (2 - m * x)) & mask
	return x

## Kodu rastgele görünür kılan, tersine çevrilebilir karıştırma (n bit içinde).
static func _mix(v: int, bits: int) -> int:
	var mask := (1 << bits) - 1
	var h := bits / 2
	v = (v * (_MIX_M1 & mask) + (_MIX_K & mask)) & mask
	v ^= v >> h
	v = (v * (_MIX_M2 & mask)) & mask
	v ^= v >> h
	return v

static func _unmix(v: int, bits: int) -> int:
	var mask := (1 << bits) - 1
	var h := bits / 2
	v ^= v >> h
	v = (v * _inv(_MIX_M2 & mask, mask)) & mask
	v ^= v >> h
	v = ((v - (_MIX_K & mask)) * _inv(_MIX_M1 & mask, mask)) & mask
	return v

static func _enc(v: int, n: int) -> String:
	v = _mix(v, n * 5)
	var s := ""
	for i in n:
		s += CODE_ABC[(v >> (5 * (n - 1 - i))) & 31]
	return s

static func _dec(c: String) -> int:
	var v := 0
	for ch in c:
		var k := CODE_ABC.find(ch)
		if k < 0:
			return -1
		v = (v << 5) | k
	return _unmix(v, c.length() * 5)

## Özel ağ adresleri 6 karaktere (2 bit tür + 24 bit adres + 4 bit sağlama), diğerleri 8 karaktere sığar.
static func ip_to_code(ip: String) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return ""
	var b: Array[int] = []
	for x in p:
		if not x.is_valid_int() or int(x) < 0 or int(x) > 255:
			return ""
		b.append(int(x))
	var kind := -1
	var payload := 0
	if b[0] == 192 and b[1] == 168:
		kind = 0
		payload = (b[2] << 8) | b[3]
	elif b[0] == 10:
		kind = 1
		payload = (b[1] << 16) | (b[2] << 8) | b[3]
	elif b[0] == 172 and b[1] >= 16 and b[1] <= 31:
		kind = 2
		payload = ((b[1] - 16) << 16) | (b[2] << 8) | b[3]
	if kind >= 0:
		var head := (kind << 24) | payload
		return _enc((head << 4) | _check(head, 4), 6)
	var raw := (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]
	return _enc((raw << 8) | _check(raw, 8), 8)

static func code_to_ip(code: String) -> String:
	var c := normalize_code(code)
	if c.length() == 6:
		var v := _dec(c)
		var head := v >> 4
		if v < 0 or _check(head, 4) != (v & 15):
			return ""
		var kind := head >> 24
		var pl := head & 0xFFFFFF
		match kind:
			0:
				if pl > 0xFFFF:
					return ""
				return "192.168.%d.%d" % [(pl >> 8) & 255, pl & 255]
			1:
				return "10.%d.%d.%d" % [(pl >> 16) & 255, (pl >> 8) & 255, pl & 255]
			2:
				if (pl >> 16) > 15:
					return ""
				return "172.%d.%d.%d" % [16 + (pl >> 16), (pl >> 8) & 255, pl & 255]
		return ""
	if c.length() == 8:
		var v2 := _dec(c)
		var raw := v2 >> 8
		if v2 < 0 or _check(raw, 8) != (v2 & 255):
			return ""
		return "%d.%d.%d.%d" % [(raw >> 24) & 255, (raw >> 16) & 255, (raw >> 8) & 255, raw & 255]
	return ""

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
			var msg := JSON.stringify({"g": GAME_TAG, "n": Game.p.get("name", "?"), "c": players.size(), "k": room_code})
			_bcast.put_packet(msg.to_utf8_buffer())
	if _listen:
		var changed := false
		while _listen.get_available_packet_count() > 0:
			var pkt := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var d = JSON.parse_string(pkt.get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and d.get("g", "") == GAME_TAG:
				var k := normalize_code(String(d.get("k", "")))
				if k == "":
					k = ip_to_code(ip)
				lan_hosts[ip] = {"name": d.get("n", "?"), "count": int(d.get("c", 1)), "t": Time.get_ticks_msec(), "code": k}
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
	join_failed.emit("Bağlantı başarısız. Oda kodunu ve aynı Wi-Fi ağında olduğunuzu kontrol edin.")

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
