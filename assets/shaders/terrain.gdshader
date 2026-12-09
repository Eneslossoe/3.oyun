shader_type spatial;
// Arazi + düz zemin için ortak malzeme (aynı dünya UV'si: zemin ile tepeler arasında renk sınırı olmaz).
// Kuru çayır iki ölçekte örneklenir (tekrar görünmesin), geniş toprak lekeleri, isteğe bağlı kent
// merkezi (sıkışmış toprak), yükseldikçe koyulaşan maki yeşili ve dik yamaçlarda kireçtaşı kaya.
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// fotoğraf taramalı dokuların normal ve ARM (R: oyuk gölgesi, G: pürüzlülük) haritaları
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_pbr = false;
uniform vec2 center = vec2(0.0);
uniform float r0 = -1.0; // < 0: kent merkezi yok
uniform float r1 = 0.0;
uniform float uv_scale = 0.19;
uniform bool hq = true;
// çam ormanı tabanı: bu x'in doğusu kuru iğne yaprak ve kozalak örtüsü (1e6: kapalı)
uniform float forest_x = 1000000.0;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	vec3 g = texture(grass, uv).rgb;
	float m1 = texture(dirt, wpos.xz * 0.0042 + vec2(0.31, 0.17)).r;
	float m2 = texture(grass, wpos.xz * 0.0067 + vec2(0.53, 0.29)).g;
	if (hq) {
		// ikinci, döndürülmüş ölçek: döşeme deseni kırılır
		vec2 uv2 = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * uv * 0.29 + vec2(0.41, 0.77);
		g = mix(g, texture(grass, uv2).rgb, 0.4);
	}
	// yakında saman telleri fazla sert görünmesin: ortalama renge doğru yumuşat
	g = mix(g, textureLod(grass, uv, 8.0).rgb, 0.3);
	g *= mix(0.84, 1.1, m2);
	vec3 d = texture(dirt, uv * 1.3).rgb;
	float patch = smoothstep(0.58, 0.78, m1 + (m2 - 0.5) * 0.5);
	vec3 col = mix(g, d, patch * 0.55);
	if (r0 >= 0.0) {
		float n = texture(grass, wpos.xz * 0.011).g + texture(dirt, wpos.xz * 0.027).r - 1.0;
		float k = 1.0 - smoothstep(r0, r1, length(wpos.xz - center) + n * 40.0);
		col = mix(col, d, k);
	}
	// orman tabanı: kahverengi iğne yaprak halısı, yer yer çimen adacıkları
	if (wpos.x > forest_x - 14.0) {
		float fk = smoothstep(forest_x - 6.0, forest_x + 10.0, wpos.x + (m1 - 0.5) * 18.0 + (m2 - 0.5) * 10.0);
		vec3 needle = texture(dirt, uv * 0.9 + vec2(0.37, 0.11)).rgb * vec3(0.66, 0.5, 0.36);
		needle *= mix(0.8, 1.1, texture(grass, uv * 0.5).r);
		col = mix(col, needle, fk * mix(0.55, 0.85, m2));
	}
	// yükseldikçe maki: koyu zeytin yeşili ve gölgeli
	float hk = smoothstep(4.0, 55.0, wpos.y);
	col = mix(col, col * vec3(0.52, 0.62, 0.42), hk * 0.8);
	// dik yamaç: kaya (üç düzlemli izdüşüm)
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float rk = smoothstep(0.30, 0.55, slope + (m1 - 0.5) * 0.2) * smoothstep(1.5, 8.0, wpos.y);
	if (rk > 0.01) {
		vec3 bw = pow(abs(wnrm), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		vec3 r = texture(rock, wpos.zy * 0.07).rgb * bw.x + texture(rock, wpos.xz * 0.07).rgb * bw.y + texture(rock, wpos.xy * 0.07).rgb * bw.z;
		// sıcak, gölgeli kireçtaşı; yükseklerde makiyle karışık
		r *= vec3(0.74, 0.69, 0.6) * mix(1.0, 0.8, hk);
		col = mix(col, r, rk * 0.85);
	}
	float rough = 0.96;
	if (has_pbr && hq) {
		// kabartma: dünya-hizalı izdüşümde teğet uzayı = (x, z) düzlemi; yüzey normaline eklenir
		float dk = patch * 0.55;
		vec3 tn = mix(texture(grass_n, uv).xyz, texture(dirt_n, uv * 1.3).xyz, dk) * 2.0 - 1.0;
		vec3 nw = normalize(wnrm + vec3(tn.x, 0.0, -tn.y) * 0.9 * (1.0 - rk));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
		vec2 arm = mix(texture(grass_arm, uv).rg, texture(dirt_arm, uv * 1.3).rg, dk);
		col *= mix(1.0, arm.r, 0.6);
		rough = mix(0.8, 1.0, arm.g);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
}
