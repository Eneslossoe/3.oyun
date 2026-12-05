shader_type spatial;
// Zemin örtüsü (çimen öbekleri, kır çiçekleri, saz): MultiMesh örnekleri. Rüzgâr: geniş ölçekli
// esinti dalgaları + uçlarda titreşim; uzaklaştıkça öbekler toprağa doğru küçülür (ani belirme
// olmaz). Renk: köşe rengi (dipten uca geçiş) x örnek özel verisi (INSTANCE_CUSTOM: çimende ton
// çeşitlemesi, çiçekte taç yaprak rengi; hangi köşelerin boyanacağı köşe alfasında).
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
uniform float fade_far = 34.0;
uniform float sway = 0.08;
uniform bool petals = false;
varying vec3 v_tint;
varying vec3 v_o;
varying float v_h;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	float k = 1.0 - smoothstep(fade_far * 0.62, fade_far, d);
	vec3 rel = (VERTEX - o) * k;
	float h = clamp(UV.y, 0.0, 1.0);
	float g = vnoise(o.xz * 0.045 + vec2(TIME * 0.32, TIME * 0.11));
	float w = sin(TIME * 1.9 + o.x * 0.31 + o.z * 0.23) * 0.5 + 0.5;
	vec2 dir = normalize(vec2(1.0, 0.35));
	float amt = (0.2 + g * 1.15) * (0.55 + 0.45 * w) * sway;
	vec2 jit = vec2(sin(TIME * 5.3 + o.z * 3.1 + UV.x * 6.0), cos(TIME * 4.7 + o.x * 2.9 + UV.x * 5.0)) * 0.012;
	rel.xz += (dir * amt + jit) * h * h * k;
	rel.y -= amt * 0.35 * h * h * k;
	VERTEX = o + rel;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_o = o;
	v_h = h;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (petals) {
		c *= mix(vec3(1.0), v_tint, COLOR.a);
	} else {
		c *= v_tint;
	}
	// geniş lekeler: aynı türün içinde bile renk bir örnek olmasın
	c *= 0.9 + 0.2 * vnoise(v_o.xz * 0.11);
	ALBEDO = c;
	// iki yüzlü şerit: arka yüzün ters dönen normali karanlık göstermesin, ışık hep yukarıdan
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.16;
}
