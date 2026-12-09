class_name BoxGuard
extends SkeletonModifier3D
## Silahsız dövüş: elinde silah olmayan dövüşçünün kollarını kılıç animasyonlarının üstüne yumruk
## gardına ve yumruğa getirir (iki kemikli analitik IK). Bacak ve gövde animasyondan gelir.
## Etki (influence) Humanoid tarafından dövüş animasyonlarında 1'e, diğerlerinde 0'a yumuşakça çekilir.

const FIGHT := ["combat_idle", "fight_walk", "attack", "slash", "sword_attack", "heavy", "block", "hit", "hit_head"]
## Animasyon adı -> [vuran el ("R"/"L"), tür]
const PUNCH := {"attack": ["L", "jab"], "slash": ["R", "hook"], "sword_attack": ["L", "hook"], "heavy": ["R", "cross"]}

var body: Humanoid
var left_free := true # kalkan yoksa sol kol da gard alır
var _b := {}
var _t := 0.0

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Neck", "Hips"]:
		_b[n] = sk.find_bone(n)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or body == null or _b.is_empty() or int(_b["Neck"]) < 0 or influence <= 0.001:
		return
	_t += minf(delta, 0.05)
	var ib := sk.global_basis.inverse()
	# gövdenin bakışı (iskelet uzayında; dünya metresi -> iskelet birimi ib ile dönüşür)
	var fwd := -body.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var up_w := Vector3.UP
	var right_w := fwd.cross(up_w).normalized()
	var F := ib * fwd
	var U := ib * up_w
	var R := ib * right_w
	var neck := sk.get_bone_global_pose(int(_b["Neck"])).origin
	# hafif sekme: dövüşçü yerinde durmaz
	var bob := U * (sin(_t * 6.5) * 0.012) + F * (sin(_t * 3.2) * 0.01)
	var gl := neck + F * 0.31 - U * 0.05 - R * 0.10 + bob
	var gr := neck + F * 0.20 - U * 0.09 + R * 0.12 + bob * 0.7
	var cur := body.current
	var e := 0.0
	var hand := ""
	var kind := ""
	if PUNCH.has(cur) and body.anim and body.anim.current_animation_length > 0.0:
		var p := body.anim.current_animation_position / body.anim.current_animation_length
		e = _envelope(p)
		hand = String(PUNCH[cur][0])
		kind = String(PUNCH[cur][1])
	elif cur == "block":
		# iki yumruk yüzü kapatır
		gl = neck + F * 0.24 + U * 0.04 - R * 0.07
		gr = neck + F * 0.24 + U * 0.04 + R * 0.07
	# vuruş hedefi
	if hand != "":
		var g := gl if hand == "L" else gr
		var side := -R if hand == "L" else R
		var hit: Vector3
		match kind:
			"hook":
				hit = neck + F * 0.42 - U * 0.02 - side * 0.04
			"cross":
				hit = neck + F * 0.68 - U * 0.03 - side * 0.05
			_:
				hit = neck + F * 0.64 - U * 0.02 + side * 0.03
		var tgt: Vector3
		if e < 0.0:
			tgt = g - F * 0.09 * -e + side * 0.03 * -e # geri çekip yüklen
		else:
			tgt = g.lerp(hit, e)
		if hand == "L":
			gl = tgt
		else:
			gr = tgt
	var hook_l := hand == "L" and kind == "hook" and e > 0.0
	var hook_r := hand == "R" and kind == "hook" and e > 0.0
	_arm(sk, "Right", gr, R, U, F, hook_r)
	if left_free:
		_arm(sk, "Left", gl, -R, U, F, hook_l)

## Vuruş eğrisi: 0..1 animasyon ilerleyişi -> -1 (geri yüklen) .. 1 (tam uzanmış).
func _envelope(p: float) -> float:
	if p < 0.18:
		return 0.0
	if p < 0.36:
		return -smoothstep(0.18, 0.36, p) * 0.9
	if p < 0.45:
		return lerpf(-0.9, 1.0, smoothstep(0.36, 0.45, p))
	if p < 0.55:
		return 1.0
	if p < 0.85:
		return 1.0 - smoothstep(0.55, 0.85, p)
	return 0.0

func _arm(sk: Skeleton3D, side: String, target: Vector3, out: Vector3, U: Vector3, F: Vector3, hook: bool) -> void:
	var ua := int(_b[side + "UpperArm"])
	var la := int(_b[side + "LowerArm"])
	var hd := int(_b[side + "Hand"])
	if ua < 0 or la < 0 or hd < 0:
		return
	# dirsek: aşağı ve hafif dışa; kroşede dirsek omuz hizasına kalkar
	var pole := (-U * 1.0 + out * 0.55 - F * 0.25) if not hook else (out * 1.0 - U * 0.15)
	_ik(sk, ua, la, hd, target, pole)

## İki kemikli analitik IK: omuz-dirsek-bilek zinciri hedefe uzanır, dirsek kutup yönünde kırılır.
func _ik(sk: Skeleton3D, ua: int, la: int, hd: int, target: Vector3, pole: Vector3) -> void:
	var gu := sk.get_bone_global_pose(ua)
	var gl := sk.get_bone_global_pose(la)
	var gh := sk.get_bone_global_pose(hd)
	var s := gu.origin
	var e := gl.origin
	var w := gh.origin
	var a := (e - s).length()
	var b := (w - e).length()
	if a < 1e-5 or b < 1e-5:
		return
	var to := target - s
	var d := clampf(to.length(), absf(a - b) + 0.01 * (a + b), (a + b) * 0.995)
	var dir := to.normalized()
	var pd := pole - dir * pole.dot(dir)
	if pd.length() < 1e-5:
		return
	pd = pd.normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var e2 := s + dir * (a * ca) + pd * (a * sqrt(1.0 - ca * ca))
	gu.basis = Basis(_arc((e - s).normalized(), (e2 - s).normalized())) * gu.basis
	sk.set_bone_global_pose(ua, gu)
	gl = sk.get_bone_global_pose(la)
	gh = sk.get_bone_global_pose(hd)
	var w2 := s + dir * d
	gl.basis = Basis(_arc((gh.origin - gl.origin).normalized(), (w2 - gl.origin).normalized())) * gl.basis
	sk.set_bone_global_pose(la, gl)
	# bilek düz: yumruk ön kolun devamında (kılıç tutuşundaki bükük bilek kalmasın)
	gl = sk.get_bone_global_pose(la)
	gh = sk.get_bone_global_pose(hd)
	var fdir := (gh.origin - gl.origin).normalized()
	var hy := gh.basis.y.normalized()
	gh.basis = Basis(_arc(hy, fdir)) * gh.basis
	sk.set_bone_global_pose(hd, gh)

static func _arc(u: Vector3, v: Vector3) -> Quaternion:
	var c := u.dot(v)
	if c > 0.99999:
		return Quaternion.IDENTITY
	if c < -0.99999:
		var ax := u.cross(Vector3.RIGHT)
		if ax.length() < 1e-4:
			ax = u.cross(Vector3.UP)
		return Quaternion(ax.normalized(), PI)
	return Quaternion(u, v)
