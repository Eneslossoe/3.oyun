shader_type spatial;
// Birinci şahıs ten: köşe rengi (tırnak, eklem, avuç içi, damar) × ten rengi; gözenek/benek gürültüsü,
// ince yüzey pürüzü, yumuşak kenar ışığı. Yerel koordinatlar metre (el uzayı).
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 tone : source_color = vec3(0.62, 0.43, 0.31);
uniform float pore_scale = 900.0;
// parlaklık: plastik görünmesin diye düşük yansıma, yumuşak kenar ışığı
uniform float spec = 0.18;
uniform float rim = 0.16;
varying vec3 lpos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float mottle = vnoise(lpos * 140.0);
	float pores = vnoise(lpos * pore_scale);
	vec3 tint = COLOR.rgb * 1.25;
	vec3 c = tone * tint;
	// hafif kızarıklık/benek ve gözenek
	c *= 0.93 + 0.1 * mottle;
	c = mix(c, c * vec3(1.06, 0.92, 0.9), smoothstep(0.55, 0.9, mottle) * 0.35);
	c *= 0.97 + 0.05 * pores;
	// güneşte turuncuya kaçmasın: hafif doygunluk azaltma
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.82);
	ALBEDO = c;
	// tırnaklar (açık renkli köşeler) daha parlak
	float nail = smoothstep(0.86, 0.95, tint.g * 0.8 + tint.b * 0.2);
	ROUGHNESS = mix(0.72 + 0.12 * pores, 0.35, nail);
	SPECULAR = mix(spec, 0.42, nail);
	// ince pürüz (görünüm uzayı normaline küçük sapma)
	vec3 b = vec3(vnoise(lpos * 1500.0), vnoise(lpos * 1500.0 + 7.1), vnoise(lpos * 1500.0 + 3.7)) - 0.5;
	NORMAL = normalize(NORMAL + b * 0.06);
	RIM = rim;
	RIM_TINT = 0.7;
}
