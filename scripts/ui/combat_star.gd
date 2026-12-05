class_name CombatStar
extends Control
## Nişangâhın etrafındaki dövüş yıldızı: dört yön (üst, sol, sağ, alt = saplama).
## - Altın ok: oyuncunun seçtiği saldırı yönü (bakışı/kaydırmayı o yöne oynat).
## - Mavi yay: rakibin gardı, o yön kapalı; açık yöne vur.
## - Kırmızı yay ve daralan halka: rakibin hazırladığı darbenin geldiği yön ve vuruş anı;
##   halka yeşile dönünce kalkanı kaldır: mükemmel savunma (ve ustaca vuruş).

const R := 56.0
const SLOTS := {"top": -PI * 0.5, "left": PI, "right": 0.0, "thrust": PI * 0.5}
const C_IDLE := Color(1, 1, 1, 0.32)
const C_AIM := Color(1, 0.84, 0.4, 0.95)
const C_GUARD := Color(0.55, 0.72, 1.0, 0.9)
const C_ATK := Color(1, 0.22, 0.12, 0.95)
const C_PERFECT := Color(0.4, 1, 0.45, 0.95)

var aim := "thrust"
var guard := ""
var incoming := ""
var tts := -1.0
var windup := 0.5
var perfect_win := 0.25
var _alpha := 0.0
var _on := false
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0

## hud her kare çağırır: enemy null ise yıldız söner.
func update_from(player: Node, enemy: Node, delta: float) -> void:
	_t += delta
	_on = enemy != null
	if _on:
		aim = str(player.get("aim_dir")) if player.get("aim_dir") != null else "thrust"
		guard = str(enemy.get("guard_dir")) if enemy.get("guard_dir") != null else ""
		incoming = str(enemy.get("atk_dir")) if enemy.get("atk_dir") != null else ""
		tts = enemy.time_to_strike() if enemy.has_method("time_to_strike") else -1.0
		windup = maxf(0.05, float(enemy.get("windup_total")) if enemy.get("windup_total") != null else 0.5)
		var pw = player.get("PERFECT_WIN")
		perfect_win = float(pw) * (1.5 if Game.has_perk("genis") else 1.0) if pw != null else 0.25
	_alpha = move_toward(_alpha, 1.0 if _on else 0.0, delta * (5.0 if _on else 2.5))
	modulate.a = _alpha
	visible = _alpha > 0.01
	if visible:
		queue_redraw()

func _draw() -> void:
	for k in SLOTS:
		var a: float = SLOTS[k]
		var col := C_IDLE
		var w := 3.0
		if k == guard:
			col = C_GUARD
			w = 7.0
		draw_arc(Vector2.ZERO, R, a - 0.42, a + 0.42, 14, col, w, true)
		if k == guard:
			# gardı küçük bir kalkan çizgisiyle de belli et
			var d := Vector2.from_angle(a)
			draw_line(d * (R - 9.0), d * (R + 9.0), col, 3.0, true)
	# kalkan darbesi geliyor: bloklanamaz, tüm halka turuncu yanıp söner (kaçın!)
	if incoming == "bash" and tts >= 0.0:
		var pulse2 := 0.55 + 0.45 * sin(_t * 26.0)
		draw_arc(Vector2.ZERO, R + 10.0, 0.0, TAU, 48, Color(1.0, 0.5, 0.08, 0.9 * pulse2), 7.0, true)
	# gelen darbe
	if incoming != "" and SLOTS.has(incoming) and tts >= 0.0:
		var a: float = SLOTS[incoming]
		var perfect := tts <= perfect_win
		var pulse := 0.65 + 0.35 * sin(_t * 22.0)
		var c := C_PERFECT if perfect else Color(C_ATK.r, C_ATK.g, C_ATK.b, C_ATK.a * pulse)
		draw_arc(Vector2.ZERO, R + 6.0, a - 0.5, a + 0.5, 16, c, 8.0, true)
		# daralan halka: vuruş anında nişangâha iner
		var f := clampf(tts / windup, 0.0, 1.0)
		var rr := lerpf(14.0, R + 22.0, f)
		draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, c, 2.5 if not perfect else 4.0, true)
	# oyuncunun saldırı yönü: dışarıdan içe bakan altın ok
	if SLOTS.has(aim):
		var a: float = SLOTS[aim]
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x)
		var tip := d * (R + 8.0)
		var base := d * (R + 24.0)
		var c := C_AIM if aim != guard else Color(0.75, 0.75, 0.8, 0.8)
		draw_colored_polygon(PackedVector2Array([tip, base + n * 9.0, base - n * 9.0]), c)
		draw_polyline(PackedVector2Array([tip, base + n * 9.0, base - n * 9.0, tip]), Color(0.15, 0.08, 0.02, 0.8), 1.5, true)
