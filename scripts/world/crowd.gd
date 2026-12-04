class_name Crowd
extends Node3D
## Amfitiyatro seyircileri: Meshy insan modellerinden çizilmiş atlas görüntüleri (binlerce kişi,
## tek MultiMesh). Gölgelendirici heyecana göre seyircileri ayağa kaldırıp tezahürat ettirir.

const ATLAS := "res://assets/textures/crowd/crowd_atlas.png"
const VARIANTS := 8 # tools/bake_crowd.gd: 8 varyant x 4 kare, 8x4 hücre
const QUAD := Vector2(1.1, 2.2)

## Seyirci: Meshy kasabalılarından çizilmiş görüntü (atlas) dörtgenleri. Heyecan arttıkça
## seyircilerin bir kısmı ayağa kalkıp kollarını kaldırır (atlasın tezahürat kareleri).
const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_prepass_alpha;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float excite = 0.25;
uniform float wave = 0.0;
varying vec2 cell_uv;
varying vec3 v_col;
void vertex() {
	// INSTANCE_CUSTOM: x faz, y eşik (kim ne zaman kalkar), z varyant/8, w çevredeki açı (0..1)
	float variant = floor(INSTANCE_CUSTOM.z * 8.0 + 0.5);
	float ph = INSTANCE_CUSTOM.x * 6.2832;
	float local_ex = clamp(excite + wave * sin(INSTANCE_CUSTOM.w * 6.2832 * 3.0 - TIME * 2.5), 0.0, 1.0);
	float stand = step(INSTANCE_CUSTOM.y, local_ex * 1.15 - 0.2);
	float frame;
	if (stand > 0.5) {
		frame = 2.0 + step(0.0, sin(TIME * (3.5 + INSTANCE_CUSTOM.y * 3.0) + ph));
	} else {
		frame = step(0.85, sin(TIME * 0.35 + ph * 3.0));
	}
	float idx = variant * 4.0 + frame;
	vec2 cell = vec2(mod(idx, 8.0), floor(idx / 8.0));
	cell_uv = (cell + clamp(UV, vec2(0.004), vec2(0.996))) / vec2(8.0, 4.0);
	v_col = COLOR.rgb;
}
void fragment() {
	vec4 t = texture(atlas, cell_uv);
	ALBEDO = t.rgb * v_col;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// gövdeyi gökten aydınlat (dörtgenin yönü ışığı bozmasın)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.35, 0.0)).xyz);
	ROUGHNESS = 0.95;
}
"""

var material: ShaderMaterial
var excite := 0.25
var _target_excite := 0.25
var _wave := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 99
	var sh := Shader.new()
	sh.code = SHADER
	material = ShaderMaterial.new()
	material.shader = sh
	if ResourceLoader.exists(ATLAS):
		material.set_shader_parameter("atlas", load(ATLAS))

## seats: [[konum (basamak üstü), yaw (-Z merkeze bakar)], ...]. `front` ikinci liste de aynı biçim.
## `step_h`/`step_d`: oturulan basamağın yüksekliği/derinliği (ayaklar bir alt basamakta).
func populate(seats: Array, front: Array = [], step_h: float = 0.5, step_d: float = 0.85) -> void:
	var all: Array = seats + front
	if all.is_empty():
		return
	var qm := QuadMesh.new()
	qm.size = QUAD
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = qm
	mm.instance_count = all.size()
	for i in all.size():
		var s: Array = all[i]
		var p: Vector3 = s[0]
		var yaw: float = s[1]
		var inward := -Vector3(sin(yaw), 0, cos(yaw)) # -Z: merkeze
		var sc := _rng.randf_range(0.92, 1.06)
		var feet := p - Vector3(0, step_h * 0.95, 0) + inward * step_d * 0.5
		var t := Transform3D(Basis(Vector3.UP, yaw + PI).scaled(Vector3.ONE * sc), feet + Vector3(0, QUAD.y * 0.5 * sc, 0))
		mm.set_instance_transform(i, t)
		var b := _rng.randf_range(0.8, 1.05)
		mm.set_instance_color(i, Color(b, b * _rng.randf_range(0.95, 1.02), b * _rng.randf_range(0.9, 1.02)))
		var ang := fposmod(atan2(p.z, p.x) / TAU, 1.0)
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), float(_rng.randi() % VARIANTS) / 8.0, ang))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func cheer(amount: float) -> void:
	_target_excite = clampf(maxf(_target_excite, amount), 0.0, 1.0)

func do_wave(t: float = 6.0) -> void:
	_wave = t

func _process(delta: float) -> void:
	_target_excite = move_toward(_target_excite, 0.25, delta * 0.12)
	excite = lerpf(excite, _target_excite, minf(1.0, delta * 3.0))
	_wave = maxf(0.0, _wave - delta)
	var w := clampf(_wave / 2.0, 0.0, 1.0) * 0.7
	material.set_shader_parameter("excite", excite)
	material.set_shader_parameter("wave", w)
