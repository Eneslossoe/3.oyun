shader_type spatial;
// Gölet/dere suyu: iki katmanlı kayan dalga normali, kıyıya doğru sığlaşan renk ve saydamlık,
// bakış açısına göre gökyüzü yansıması (Fresnel), güneş parıltısı.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.03, 0.07, 0.06);
uniform vec3 shallow : source_color = vec3(0.14, 0.17, 0.1);
uniform vec3 sky : source_color = vec3(0.46, 0.56, 0.66);
uniform vec3 shore_refl : source_color = vec3(0.1, 0.13, 0.07);
uniform float day = 1.0;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz * 0.16;
	vec3 n1 = texture(nmap, uv + vec2(TIME * 0.021, TIME * 0.013)).rgb;
	vec3 n2 = texture(nmap, uv * 1.9 + vec2(-TIME * 0.017, TIME * 0.024)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - vec3(1.0)) * 0.5 + vec3(0.5);
	NORMAL_MAP_DEPTH = 0.55;
	float edge = clamp(UV.x, 0.0, 1.0); // 0: orta, 1: kıyı
	vec3 col = mix(deep, shallow, smoothstep(0.35, 1.0, edge));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// kıyıya yakın yansımada sazların/ağaçların koyu yansıması: su kenarda ayna gibi parlamasın
	vec3 refl = mix(sky * mix(0.12, 1.0, day), shore_refl * mix(0.3, 1.0, day), smoothstep(0.45, 0.95, edge) * 0.75);
	col = mix(col, refl, clamp(fres * 0.7 + 0.04, 0.0, 0.75));
	ALBEDO = col;
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	ALPHA = mix(0.94, 0.0, smoothstep(0.82, 1.0, edge));
}
