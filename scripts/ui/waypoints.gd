class_name Waypoints
extends Control
## Hedef işaretleri: görev yerlerinin üstünde simge ve uzaklık. Hedef ekran dışındaysa (ya da
## arkadaysa) simge ekranın kenarına yapışır ve yönünü bir okla gösterir.
## İşaret: {"target": Vector3 | Node3D, "text": String, "icon": String, "main": bool, "h": float}

const EDGE := 46.0
const TOP_EDGE := 222.0 # üstte durum paneli, saat ve görev yazısı var
const BOTTOM_EDGE := 70.0 # ekrandaki iğne için; kenara yapışan simge ekranın üst %60'ında kalır

var hud: Node
var marks: Array = []
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_marks(arr: Array) -> void:
	# yalnızca ilki ana hedef: büyük, adı yazılı ve nabız gibi atan
	marks = arr
	for i in marks.size():
		marks[i]["main"] = i == 0
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	var on := bool(Game.settings.get("waypoints", true)) and not marks.is_empty()
	if on and hud and hud.has_method("is_ui_open") and hud.is_ui_open():
		on = false
	visible = on
	if on:
		queue_redraw()

func _world_pos(m: Dictionary) -> Vector3:
	var t = m.get("target")
	if t is Node3D:
		if not is_instance_valid(t) or not (t as Node3D).is_inside_tree():
			return Vector3.INF
		return (t as Node3D).global_position + Vector3(0, float(m.get("h", 2.35)), 0)
	if t is Vector3:
		return t + Vector3(0, float(m.get("h", 1.7)), 0)
	return Vector3.INF

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	var font := UIK.body_font()
	# uzaktakiler önce çizilsin, yakın/ana olan üstte kalsın
	var order: Array = []
	for m in marks:
		var wp := _world_pos(m)
		if wp != Vector3.INF:
			order.append([cam.global_position.distance_to(wp), m, wp])
	order.sort_custom(func(a, b): return (a[0] > b[0]) if a[1]["main"] == b[1]["main"] else b[1]["main"])
	var placed: Array[Vector2] = []
	var touch_on: bool = hud != null and hud.get("touch") != null and hud.touch.visible
	var occupied: Array = hud.touch.occupied_circles() if touch_on else []
	for e in order:
		var dist: float = e[0]
		var m: Dictionary = e[1]
		var wp: Vector3 = e[2]
		var main: bool = m["main"]
		var local := cam.global_transform.affine_inverse() * wp
		var behind := local.z > -0.05 # kamera düzlemindeki nokta izdüşürülemez
		var sp := cam.unproject_position(wp) if not behind else Vector2.ZERO
		var inside := not behind and sp.x > EDGE and sp.x < vs.x - EDGE and sp.y > TOP_EDGE and sp.y < vs.y - BOTTOM_EDGE
		var dir := Vector2.ZERO
		if not inside:
			# kenara yapıştır: dokunmatik düğmelerin olduğu alt bölgeye inme
			var sm := TouchControls.safe
			var lo := Vector2(EDGE + sm.x, TOP_EDGE + sm.y)
			var hi := Vector2(vs.x - EDGE - sm.z, vs.y * (0.46 if touch_on else 0.85))
			var cc := (lo + hi) * 0.5
			if behind:
				# arkadaki hedef: hangi yandaysa o kenar; ne kadar arkadaysa o kadar aşağıda
				var ang := absf(atan2(local.x, -local.z)) # 90°..180°
				var yy := lerpf(cc.y - (hi.y - lo.y) * 0.25, hi.y, clampf((ang - PI * 0.5) / (PI * 0.5), 0.0, 1.0))
				sp = Vector2(lo.x if local.x < 0.0 else hi.x, yy)
				dir = Vector2(-1.0 if local.x < 0.0 else 1.0, 0.0)
			else:
				dir = (sp - cc).normalized() if sp.distance_to(cc) > 0.001 else Vector2(0, 1)
				var hx := (hi.x - lo.x) * 0.5
				var hy := (hi.y - lo.y) * 0.5
				var k := minf(hx / maxf(absf(dir.x), 0.0001), hy / maxf(absf(dir.y), 0.0001))
				sp = cc + dir * k
			# üst üste binmesin: aynı yerde başka simge varsa aşağı kaydır
			for tries in 6:
				var hit := false
				for q in placed:
					if q.distance_to(sp) < 60.0:
						hit = true
						break
				if not hit:
					break
				sp.y += 62.0 if sp.y + 62.0 < hi.y + 30.0 else -62.0
			placed.append(sp)
		var r := 25.0 if main else 18.0
		# dokunmatik düğmelerin/joystick'in altında kalmasın: dışına it (yazılar dahil pay bırak)
		var pushed := false
		for it in 4:
			var moved := false
			for oc in occupied:
				var oc_c: Vector2 = oc[0]
				var need: float = float(oc[1]) + r + 30.0
				var dv := sp - oc_c
				if dv.length() < need:
					var nd := dv.normalized() if dv.length() > 1.0 else Vector2.UP
					if nd.y > 0.3:
						nd = (nd + Vector2(0, -1.2)).normalized() # aşağı değil, yukarı kaç
					sp = oc_c + nd * need
					moved = true
					pushed = true
			if not moved:
				break
		sp.x = clampf(sp.x, EDGE, vs.x - EDGE)
		sp.y = clampf(sp.y, TOP_EDGE, vs.y - 30.0)
		if main:
			r *= 1.0 + 0.07 * sin(_t * 4.5)
		var a := 1.0 if main else 0.82
		if pushed:
			a *= 0.75
		if dist < 3.0:
			a *= 0.35 # vardın
		var gold := Color(UIK.C_GOLD, a)
		var bg := Color(0.07, 0.05, 0.03, 0.72 * a)
		# iğne: daire + (ekrandaysa) aşağı bakan uç, değilse dışa bakan ok
		if inside:
			var tip := sp + Vector2(0, r + 9.0)
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-r * 0.55, r * 0.6), sp + Vector2(r * 0.55, r * 0.6), tip]), gold)
		else:
			var tip2 := sp + dir * (r + 13.0)
			var side := Vector2(-dir.y, dir.x) * (r * 0.55)
			draw_colored_polygon(PackedVector2Array([sp + dir * (r - 2.0) + side, sp + dir * (r - 2.0) - side, tip2]), gold)
		draw_circle(sp, r, bg)
		draw_arc(sp, r, 0.0, TAU, 32, gold, 3.0 if main else 2.0, true)
		var tex := UIK.icon(String(m.get("icon", "star")))
		if tex:
			var isz := Vector2.ONE * r * 1.25
			draw_texture_rect(tex, Rect2(sp - isz * 0.5, isz), false, Color(1, 0.92, 0.75, a))
		# uzaklık
		var dtxt := "%d m" % int(round(dist))
		var dy := r + (24.0 if inside else 18.0)
		_text(font, sp + Vector2(0, dy), dtxt, 17, Color(1, 1, 1, a), vs.x)
		# ad: ana hedefte hep, diğerlerinde yakınken
		if main or dist < 18.0:
			_text(font, sp + Vector2(0, -r - 8.0), String(m.get("text", "")), 20 if main else 16, Color(UIK.C_GOLD, a), vs.x)

func _text(font: Font, at: Vector2, s: String, fs: int, col: Color, vw: float) -> void:
	if s == "":
		return
	s = I18n.t(s)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5, 0)
	p.x = clampf(p.x, 8.0, vw - w - 8.0) # ekran kenarında kesilmesin
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, col.a * 0.85))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
