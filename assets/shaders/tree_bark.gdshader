shader_type spatial;
// 3B ağaç gövdesi/dalları: kabuk dokusu x köşe rengi, yaprakla aynı rüzgâr salınımı ve uzak
// mesafe geçişi (tree_leaves.gdshader ile eş).
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float height = 5.0;
uniform float sway = 0.02;
uniform float lod_far = 100000.0;
uniform float lod_band = 10.0;
uniform vec3 view_pos; // bakış noktası (B.update_lod_view her kare yazar)
varying float v_fade;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	v_fade = clamp((distance(wp, view_pos) - (lod_far - lod_band)) / lod_band, 0.0, 1.0);
	float hf = clamp(VERTEX.y / height, 0.0, 1.0);
	float ph = wp.x * 0.37 + wp.z * 0.21;
	float s = sin(TIME * 1.1 + ph) * 0.65 + sin(TIME * 2.7 + ph * 1.7) * 0.35;
	VERTEX.xz += vec2(s, s * 0.5) * sway * height * hf * hf;
	if (v_fade >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_fade > 0.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < v_fade) {
		discard;
	}
	ALBEDO = texture(tex, UV).rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
