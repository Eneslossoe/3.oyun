shader_type spatial;
// Zemin: kuru çayır, kent merkezine yaklaştıkça sıkışmış toprak sokaklara döner (gürültülü geçiş).
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 center = vec2(0.0);
uniform float r0 = 70.0;
uniform float r1 = 105.0;
uniform float uv_scale = 0.08;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	vec3 g = texture(grass, uv).rgb;
	vec3 d = texture(dirt, uv * 1.7).rgb * vec3(0.95, 0.9, 0.84);
	float n = texture(grass, wpos.xz * 0.011).g + texture(dirt, wpos.xz * 0.027).r - 1.0;
	float dist = length(wpos.xz - center);
	float k = 1.0 - smoothstep(r0, r1, dist + n * 40.0);
	ALBEDO = mix(g, d, k);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
