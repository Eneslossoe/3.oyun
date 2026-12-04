class_name Crowd
extends Node3D
## Amfitiyatro seyircileri: MultiMesh ile binlerce düşük poligonlu insan + ön sıralarda Meshy
## seyirciler. Gölgelendirici ile zıplama ve kol kaldırma (heyecana göre).

const SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float excite = 0.25;
uniform float wave = 0.0;
uniform bool use_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 skin_a : source_color = vec3(0.86, 0.66, 0.5);
uniform vec3 skin_b : source_color = vec3(0.45, 0.3, 0.2);
varying vec3 v_col;
varying float v_mask;
varying float v_skin;
void vertex() {
	float ph = float(INSTANCE_ID) * 1.618 + INSTANCE_CUSTOM.x * 6.283;
	float spd = 5.0 + INSTANCE_CUSTOM.y * 5.0;
	float local_ex = clamp(excite + wave * sin(INSTANCE_CUSTOM.x * 6.283 * 3.0 - TIME * 2.5), 0.0, 1.0);
	float b = max(0.0, sin(TIME * spd + ph));
	float inv_s = INSTANCE_CUSTOM.z;
	VERTEX.y += b * b * 0.16 * local_ex * inv_s;
	if (!use_tex) {
		// kol uçları (UV.y = 1) heyecanla yukarı kalkar
		VERTEX.y += UV.y * local_ex * (0.75 + 0.3 * sin(TIME * spd * 0.7 + ph)) * inv_s;
	}
	v_col = COLOR.rgb;
	v_mask = use_tex ? 1.0 : UV.x;
	v_skin = INSTANCE_CUSTOM.w;
}
void fragment() {
	vec3 skin = mix(skin_a, skin_b, v_skin);
	vec3 c = use_tex ? texture(albedo_tex, UV).rgb * mix(vec3(1.0), v_col, 0.45) : mix(skin, v_col, v_mask);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"""

var material_simple: ShaderMaterial
var material_meshy: Array[ShaderMaterial] = []
var excite := 0.25
var _target_excite := 0.25
var _wave := 0.0
var _rng := RandomNumberGenerator.new()

const CLOTH := [
	Color(0.92, 0.9, 0.84), Color(0.85, 0.82, 0.74), Color(0.62, 0.16, 0.12), Color(0.75, 0.55, 0.25),
	Color(0.3, 0.38, 0.6), Color(0.5, 0.55, 0.35), Color(0.55, 0.3, 0.45), Color(0.95, 0.95, 0.92),
	Color(0.7, 0.4, 0.2), Color(0.4, 0.25, 0.15),
]

func _init() -> void:
	_rng.seed = 99
	var sh := Shader.new()
	sh.code = SHADER
	material_simple = ShaderMaterial.new()
	material_simple.shader = sh

## Basit oturan insan ağı: gövde/bacak (UV.x=1 kumaş), baş (UV.x=0 ten), kollar (uçları UV.y=1).
static func person_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cube(st, Vector3(0, 0.78, 0), Vector3(0.40, 0.56, 0.26), 1.0, 0.0) # gövde
	_cube(st, Vector3(0, 0.5, -0.2), Vector3(0.36, 0.16, 0.44), 1.0, 0.0) # uyluk (öne)
	_cube(st, Vector3(0, 0.25, -0.38), Vector3(0.32, 0.5, 0.14), 1.0, 0.0) # baldır
	_cube(st, Vector3(0, 1.18, 0), Vector3(0.2, 0.24, 0.22), 0.0, 0.0) # baş
	_arm(st, -0.25)
	_arm(st, 0.25)
	st.generate_normals()
	return st.commit()

static func _arm(st: SurfaceTool, x: float) -> void:
	# kol: alt uç omuzda (UV.y=0), üst uç el (UV.y=1); dinlenirken aşağı sarkık
	var w := 0.09
	var top := Vector3(x, 0.98, 0)
	var bot := Vector3(x, 0.55, -0.08)
	var pts := [top + Vector3(-w, 0, -w), top + Vector3(w, 0, -w), top + Vector3(w, 0, w), top + Vector3(-w, 0, w)]
	var pbs := [bot + Vector3(-w, 0, -w), bot + Vector3(w, 0, -w), bot + Vector3(w, 0, w), bot + Vector3(-w, 0, w)]
	for i in 4:
		var j := (i + 1) % 4
		# omuz tarafı 0, el tarafı 1: el aşağıda başlıyor, kalkınca yukarı çıkar
		_quad(st, pts[i], pts[j], pbs[j], pbs[i], Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, 1.0))

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ud); st.add_vertex(d)

static func _cube(st: SurfaceTool, c: Vector3, s: Vector3, mask: float, arm: float) -> void:
	var h := s * 0.5
	var v := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
	]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	var uv := Vector2(mask, arm)
	for f in faces:
		_quad(st, v[f[0]], v[f[1]], v[f[2]], v[f[3]], uv, uv, uv, uv)

## seats: [[konum, yaw], ...]
func populate(seats: Array, meshy_seats: Array) -> void:
	if not seats.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = person_mesh()
		mm.instance_count = seats.size()
		for i in seats.size():
			var s: Array = seats[i]
			var sc := _rng.randf_range(0.9, 1.08)
			var t := Transform3D(Basis(Vector3.UP, s[1]).scaled(Vector3.ONE * sc), s[0])
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, CLOTH[_rng.randi() % CLOTH.size()].darkened(_rng.randf() * 0.25))
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 1.0 / sc, _rng.randf()))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material_simple
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	if meshy_seats.is_empty():
		return
	# Meshy seyirciler (iki model)
	var groups := [[], []]
	for i in meshy_seats.size():
		groups[i % 2].append(meshy_seats[i])
	for gi in 2:
		var id: String = ["crowd_male", "crowd_female"][gi]
		var info := _mesh_from_prop(id)
		if info.is_empty():
			continue
		var mesh: Mesh = info["mesh"]
		var base: Transform3D = info["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		var arr: Array = groups[gi]
		mm.instance_count = arr.size()
		for i in arr.size():
			var s: Array = arr[i]
			var t := Transform3D(Basis(Vector3.UP, s[1] + PI), s[0]) * base
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, CLOTH[_rng.randi() % CLOTH.size()])
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 1.0 / base.basis.get_scale().x, _rng.randf()))
		var mat: ShaderMaterial = material_simple.duplicate()
		mat.set_shader_parameter("use_tex", true)
		mat.set_shader_parameter("albedo_tex", info["tex"])
		material_meshy.append(mat)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

## Meshy prop'undan tek ağ + normalize dönüşüm + doku çıkar.
func _mesh_from_prop(id: String) -> Dictionary:
	var path := "res://assets/models/props/%s.glb" % id
	if not ResourceLoader.exists(path):
		return {}
	var inst: Node3D = load(path).instantiate()
	var mis := inst.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		inst.free()
		return {}
	var mi: MeshInstance3D = mis[0]
	var aabb := B._aabb_of(path, inst)
	var spec: Array = B.PROPS[id]
	var s := float(spec[1]) / maxf(aabb.size.y, 0.001)
	var c := aabb.get_center()
	var xf := Transform3D(Basis().scaled(Vector3.ONE * s), Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)) * mi.transform
	var tex: Texture2D = null
	var mat := mi.get_active_material(0)
	if mat is StandardMaterial3D:
		tex = (mat as StandardMaterial3D).albedo_texture
	var res := {"mesh": mi.mesh, "xf": xf, "tex": tex}
	inst.free()
	return res

func cheer(amount: float) -> void:
	_target_excite = clampf(maxf(_target_excite, amount), 0.0, 1.0)

func do_wave(t: float = 6.0) -> void:
	_wave = t

func _process(delta: float) -> void:
	_target_excite = move_toward(_target_excite, 0.25, delta * 0.12)
	excite = lerpf(excite, _target_excite, minf(1.0, delta * 3.0))
	_wave = maxf(0.0, _wave - delta)
	var w := clampf(_wave / 2.0, 0.0, 1.0) * 0.7
	material_simple.set_shader_parameter("excite", excite)
	material_simple.set_shader_parameter("wave", w)
	for m in material_meshy:
		m.set_shader_parameter("excite", excite * 0.6)
		m.set_shader_parameter("wave", w)
