shader_type spatial;
// Çapraz düzlemli ağaç: fotoğraf kesiti, alfa kesiği, taç merkezinden hacimli normal (düzlemler
// karanlık/aydınlık yan yana durmasın) ve yüksekliğe göre artan hafif rüzgâr salınımı.
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float height = 5.0;
uniform float crown = 0.6; // taç merkezinin yükseklik oranı
uniform float sway = 0.02;
uniform vec3 tint = vec3(1.0);
// yakında 3B ağaç çizilir: bu mesafenin içinde titreşimli kaybol, iyice yakında köşeleri çökert
uniform float lod_near = 0.0;
uniform float lod_band = 10.0;
uniform vec3 view_pos; // bakış noktası (B.update_lod_view her kare yazar)
varying float v_fade;

void vertex() {
	float hf = clamp(VERTEX.y / height, 0.0, 1.0);
	vec3 wp = MODEL_MATRIX[3].xyz;
	float ph = wp.x * 0.37 + wp.z * 0.21;
	float s = sin(TIME * 1.1 + ph) * 0.65 + sin(TIME * 2.7 + ph * 1.7) * 0.35;
	VERTEX.xz += vec2(s, s * 0.5) * sway * height * hf * hf;
	vec3 c = vec3(0.0, height * crown, 0.0);
	NORMAL = normalize(mix(normalize(VERTEX - c + vec3(0.0, 0.001, 0.0)), vec3(0.0, 1.0, 0.0), 0.45));
	v_fade = 1.0 - clamp((distance(wp, view_pos) - (lod_near - lod_band)) / lod_band, 0.0, 1.0);
	if (v_fade >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_fade > 0.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) >= 1.0 - v_fade) {
		discard;
	}
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * tint;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
