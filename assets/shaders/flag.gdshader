shader_type spatial;
// Rüzgârda dalgalanan sancak: üst kenar (UV.y = 0) sabit, aşağı ve dışa doğru dalga büyür.
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float strength = 0.09;
uniform float speed = 1.7;
uniform float phase = 0.0;
uniform float alpha_cut = 0.5;

void vertex() {
	float k = UV.y;
	float w = sin(TIME * speed + VERTEX.x * 3.1 + UV.y * 4.0 + phase) * 0.7
			+ sin(TIME * speed * 1.9 + UV.y * 7.0 + phase * 1.7) * 0.3;
	// yalnızca öne (duvardan uzağa) savrulur; duvara gömülmez
	VERTEX.z += (w * 0.5 + 0.5) * strength * k;
	VERTEX.x += sin(TIME * speed * 0.6 + phase) * 0.03 * k;
	NORMAL = normalize(NORMAL - vec3(w * 0.25 * k, 0.0, 0.0));
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < alpha_cut) {
		discard;
	}
	// kumaş kıvrımlarında hafif gölge
	float fold = 0.88 + 0.12 * sin(UV.y * 9.0 + TIME * speed + phase);
	ALBEDO = c.rgb * fold;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.35) * c.rgb;
}
