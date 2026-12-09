shader_type spatial;
// Kostüm boyası: karakter dokusundaki doygun kırmızı bölgeleri (sorguç, pelerin, kuşak) seçilen
// renge boyar; parlaklık dokudan alınır, böylece kumaş kıvrımları ve gölgeler korunur.
// Temel malzemenin ikinci geçişi olarak çizilir (aynı derinlikte, maske kadar karışır).
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 dye : source_color = vec4(1.0);

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float d = mx - mn;
	float sat = d / max(mx, 1e-4);
	// ton (derece): kırmızı ~0/360
	float h = 0.0;
	if (d > 1e-4) {
		if (mx == c.r) {
			h = mod((c.g - c.b) / d, 6.0);
		} else if (mx == c.g) {
			h = (c.b - c.r) / d + 2.0;
		} else {
			h = (c.r - c.g) / d + 4.0;
		}
		h *= 60.0;
	}
	float hd = min(h, 360.0 - h); // kırmızıya açısal uzaklık
	float mask = (1.0 - smoothstep(12.0, 22.0, hd)) * smoothstep(0.55, 0.7, sat) * smoothstep(0.06, 0.14, mx);
	vec3 dyed = dye.rgb * clamp(mx / 0.55, 0.12, 1.5);
	ALBEDO = dyed;
	ALPHA = mask;
	ROUGHNESS = 0.85;
}
