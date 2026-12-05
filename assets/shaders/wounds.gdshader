shader_type spatial;
// Yara / kan izi: karakter ağının üstüne çizilir (material_overlay). Her yara iskelet uzayında bir
// merkez ve bir darbe yönüdür; darbe yönüne bakan yüzeylere yansıtılır (yüzeyin tam yerini bilmek
// gerekmez). Kan aşağı doğru akar, kenarları gürültüyle bozulur.
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 wounds[8]; // xyz: iskelet uzayında merkez, w: yarıçap (0 = yok)
uniform vec4 wound_dirs[8]; // xyz: iskelet uzayında darbe yönü (bedenin içine doğru)
uniform float unit_scale = 1.0; // iskelet biriminin metre karşılığı
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

void fragment() {
	vec3 wp = lpos * unit_scale;
	float n = texture(noise_tex, wp.xy * 4.0 + wp.zx * 2.5).r;
	vec3 nn = normalize(lnrm);
	float a = 0.0;
	float core = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 w = wounds[i];
		if (w.w <= 0.0) {
			continue;
		}
		vec3 dir = wound_dirs[i].xyz;
		vec3 dv = (lpos - w.xyz) * unit_scale;
		float depth = dot(dv, dir);
		// yalnız darbeye bakan yüzeyler ve merkeze yakın derinlik (arka yüze geçmesin)
		if (abs(depth) > 0.26 || dot(nn, dir) > -0.08) {
			continue;
		}
		vec3 lat = dv - dir * depth;
		// akıntı: merkezin altında uzar, üstünde kısalır
		lat.y = lat.y > 0.0 ? lat.y * 1.35 : lat.y * 0.42;
		float dist = length(lat) / (w.w * unit_scale) + (n - 0.5) * 0.85;
		a = max(a, 1.0 - smoothstep(0.72, 1.0, dist));
		core = max(core, 1.0 - smoothstep(0.15, 0.6, dist));
	}
	if (a < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.33, 0.014, 0.012), vec3(0.15, 0.0, 0.004), core);
	ROUGHNESS = mix(0.38, 0.16, core);
	SPECULAR = 0.65;
	ALPHA = a * 0.93;
}
