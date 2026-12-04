shader_type spatial;
// 3B ağaç yaprakları: her kart tacın içindeki bir noktaya bağlı, kameraya dönük yaprak öbeği
// (köşe ofseti UV2'de). Işık normali taç merkezinden dışa doğru (hacimli gölgeleme), renk
// tonu ve iç kısım karartması köşe renginde. Uzakta (lod_far) titreşimli kaybolur; sınırın
// ötesinde köşeler tek noktaya çökertilir (çizim maliyeti yok).
render_mode cull_disabled, depth_draw_opaque, shadows_disabled, diffuse_lambert_wrap;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float height = 5.0;
uniform float sway = 0.02;
uniform float lod_far = 100000.0;
uniform float lod_band = 10.0;
uniform vec3 view_pos; // bakış noktası (B.update_lod_view her kare yazar)
varying float v_fade;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	v_fade = clamp((distance(wp, view_pos) - (lod_far - lod_band)) / lod_band, 0.0, 1.0);
	mat3 im = inverse(mat3(MODEL_MATRIX));
	vec3 off = (INV_VIEW_MATRIX[0].xyz * UV2.x + INV_VIEW_MATRIX[1].xyz * UV2.y) * sc;
	vec3 v = VERTEX + im * off;
	float hf = clamp(VERTEX.y / height, 0.0, 1.0);
	float ph = wp.x * 0.37 + wp.z * 0.21;
	float s = sin(TIME * 1.1 + ph) * 0.65 + sin(TIME * 2.7 + ph * 1.7) * 0.35;
	float fl = sin(TIME * 4.3 + VERTEX.x * 3.1 + VERTEX.z * 2.3 + VERTEX.y * 1.7 + ph) * 0.035;
	v.xz += vec2(s, s * 0.5) * sway * height * hf * hf + vec2(fl, fl * 0.7) * hf;
	if (v_fade >= 1.0) {
		v = vec3(0.0);
	}
	VERTEX = v;
}

void fragment() {
	if (v_fade > 0.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < v_fade) {
		discard;
	}
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
