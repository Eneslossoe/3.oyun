shader_type spatial;
// Kuşlar, yarasalar ve kelebekler: MultiMesh örnekleri; uçuş yolunun tamamı ekran kartında
// hesaplanır (işlemciye yük yok). Örnek dönüşümü yalnız sürünün/öbeğin merkezidir.
// INSTANCE_CUSTOM: kuşta (faz, yarıçap, açısal hız, yükseklik); kelebekte (faz, r, g, b).
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform int mode = 0; // 0: kuş/yarasa (daire üzerinde süzülen sürü), 1: kelebek
uniform vec3 body_color : source_color = vec3(0.07, 0.07, 0.08);
uniform float size = 1.0;
uniform float flap_hz = 3.0;
uniform float wobble = 1.5; // kuşta irtifa dalgası (m), kelebekte gezinme yarıçapı (m)
uniform float erratic = 0.0; // yarasa: zikzak
uniform float glide = 1.0; // 0: hiç süzülmez (kırlangıç), 1: uzun süzülüşler (martı)
uniform float shown = 1.0; // gece/gündüz (0 iken çizilmez)
varying vec3 v_col;
varying float v_wing;

vec3 bpath(float t, float ph, float r) {
	// kelebek: iç içe geçmiş yavaş ve hızlı salınımlar = kararsız, sekerek uçuş
	return vec3(
		sin(t * 0.43 + ph) * r + sin(t * 1.7 + ph * 3.1) * 0.35,
		1.0 + 0.45 * sin(t * 0.9 + ph * 2.0) + 0.15 * sin(t * 3.7 + ph),
		cos(t * 0.37 + ph * 1.3) * r + cos(t * 2.1 + ph * 1.9) * 0.35);
}

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float ph = cu.x * 6.2831853;
	vec3 v = VERTEX * size;
	float ax = abs(VERTEX.x);
	vec3 pos;
	vec3 fwd;
	float bank = 0.0;
	v_col = body_color;
	v_wing = UV.x;
	if (mode == 0) {
		float spd = cu.z;
		float a = TIME * spd + ph + erratic * 0.35 * sin(TIME * 2.3 + ph * 4.0);
		float rr = cu.y * (1.0 + 0.2 * sin(TIME * 0.19 + ph * 1.7) + erratic * 0.15 * sin(TIME * 3.1 + ph));
		pos = vec3(cos(a) * rr, cu.w + sin(TIME * 0.33 + ph * 2.0) * wobble + erratic * 0.6 * sin(TIME * 4.3 + ph * 2.0), sin(a) * rr);
		fwd = normalize(vec3(-sin(a), 0.0, cos(a)) * sign(spd));
		bank = 0.45 * sign(spd);
		// kanat çırpışı: dönem dönem süzülme (kanatlar açık, hafif yukarı)
		float g = smoothstep(-0.1, 0.5, sin(TIME * 0.41 + ph * 3.0)) * glide;
		float f = sin(TIME * flap_hz * 6.2831853 + ph * 5.0);
		float amp = mix(0.85, 0.06, g);
		v.y += (f * amp + 0.12) * (ax * size) * (1.0 + ax * 1.4);
		v.x *= 1.0 - abs(f) * amp * 0.18; // aşağı/yukarıdayken kanat kısalır
	} else {
		float t = TIME + cu.x * 40.0;
		pos = bpath(t, ph, wobble);
		vec3 p2 = bpath(t + 0.08, ph, wobble);
		vec3 d = p2 - pos;
		d.y *= 0.3;
		fwd = normalize(d + vec3(0.0001, 0.0, 0.0));
		v_col = cu.yzw;
		// kanatlar gövde ekseni etrafında kapanıp açılır
		float th = (0.5 + 0.5 * sin(TIME * flap_hz * 6.2831853 + ph * 7.0)) * 1.25;
		v = vec3(sign(VERTEX.x) * ax * cos(th), ax * sin(th), VERTEX.z) * size;
	}
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, fwd));
	vec3 upv = cross(fwd, right);
	vec3 rb = right * cos(bank) + upv * sin(bank);
	vec3 ub = -right * sin(bank) + upv * cos(bank);
	VERTEX = pos + rb * v.x + ub * v.y + fwd * v.z;
	NORMAL = ub;
	VERTEX *= shown > 0.01 ? 1.0 : 0.0;
}

void fragment() {
	vec3 c = v_col;
	if (mode == 1) {
		// kanat ucunda koyu kenar ve benek; gövde koyu
		float w = clamp(v_wing, 0.0, 1.0);
		c = mix(c, vec3(0.05, 0.04, 0.03), smoothstep(0.78, 0.95, w) * 0.85);
		c = mix(vec3(0.06, 0.05, 0.04), c, smoothstep(0.02, 0.12, w));
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
}
