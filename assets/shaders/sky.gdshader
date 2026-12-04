shader_type sky;
// Efes göğü: gündüz güneş + bulutlar, gece ay + yıldızlar (+ Samanyolu).
// Işık yönleri ve renkler WorldBase._update_lighting() tarafından ayarlanır.

uniform vec3 top_color : source_color = vec3(0.22, 0.45, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.8, 0.78, 0.7);
uniform vec3 ground_color : source_color = vec3(0.45, 0.4, 0.33);
uniform vec3 sun_dir = vec3(0.0, 0.7, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform float sun_vis = 1.0;
uniform vec3 moon_dir = vec3(0.0, -0.7, -0.3);
uniform float moon_vis = 0.0;
uniform float moon_phase = 0.5; // 0 yeni ay, 0.5 dolunay, 1 yeni ay
uniform float night = 0.0;
uniform float cloud_cover = 0.45;
uniform vec3 cloud_color : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.66, 0.74);
uniform float star_rot = 0.0;
uniform int octaves = 4;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		if (i >= octaves) {
			break;
		}
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v;
}

vec3 rotate_axis(vec3 v, vec3 k, float a) {
	float c = cos(a);
	float s = sin(a);
	return v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
}

float star_layer(vec3 d, float scale, float density, float rad) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 h = hash33(cell);
	float present = step(1.0 - density, h.x);
	vec3 sp = 0.25 + 0.5 * hash33(cell + 7.3);
	float dist = length(f - sp);
	float bright = 0.4 + 0.6 * h.y;
	float tw = 0.75 + 0.25 * sin(TIME * (1.5 + 3.0 * h.z) + h.x * 40.0);
	return present * bright * tw * smoothstep(rad, 0.0, dist);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	// gök gradyanı
	float up = clamp(y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.55));
	// ufuk altı (uzak yer)
	float below = smoothstep(0.0, -0.08, y);
	col = mix(col, ground_color, below);

	if (AT_CUBEMAP_PASS) {
		COLOR = col;
	} else {
		vec3 sd = normalize(sun_dir);
		vec3 md = normalize(moon_dir);
		float above = smoothstep(-0.02, 0.04, y);

		// --- yıldızlar ve Samanyolu (gece)
		if (night > 0.01) {
			vec3 pole = normalize(vec3(0.0, 0.616, -0.788)); // Efes: kutup yıldızı ~38°
			vec3 sdir = rotate_axis(d, pole, star_rot);
			float st = star_layer(sdir, 55.0, 0.3, 0.15) + 0.8 * star_layer(sdir, 120.0, 0.22, 0.13);
			// Samanyolu: eğik bir büyük çember boyunca soluk bant
			vec3 band_n = normalize(vec3(0.45, 0.35, 0.82));
			float band = exp(-pow(dot(sdir, band_n) * 4.5, 2.0));
			float mw = band * (0.35 + 0.65 * fbm(vec2(atan(sdir.x, sdir.z) * 4.0, sdir.y * 6.0)));
			float fade = night * above * smoothstep(0.0, 0.25, y + 0.05);
			col += vec3(0.85, 0.9, 1.0) * st * fade * 2.2;
			col += vec3(0.32, 0.34, 0.45) * mw * fade * 0.35;
		}

		// --- güneş diski + hale
		float sdot = dot(d, sd);
		float sun_disk = smoothstep(0.9993, 0.9997, sdot);
		float sun_glow = pow(max(sdot, 0.0), 120.0) * 0.6 + pow(max(sdot, 0.0), 8.0) * 0.12;
		col += sun_color * (sun_disk * 12.0 + sun_glow) * sun_vis * above;

		// --- ay diski (evreli) + hale
		float mdot = dot(d, md);
		if (moon_vis > 0.001 && mdot > 0.99) {
			float r = 0.042; // ay yarıçapı (radyan, oyun için büyütülmüş)
			vec3 mright = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
			vec3 mup = cross(mright, md);
			vec2 q = vec2(dot(d - md, mright), dot(d - md, mup)) / r;
			float rr = dot(q, q);
			if (rr < 1.0) {
				float z = sqrt(1.0 - rr);
				// evre: aydınlatma yönü diskin etrafında döner
				float ph = moon_phase * 6.2831853;
				vec3 nrm = vec3(q, z);
				vec3 ldir = vec3(sin(ph), 0.0, -cos(ph));
				float lit = smoothstep(-0.08, 0.12, dot(nrm, ldir));
				float maria = 0.78 + 0.22 * vnoise(q * 3.5 + 11.0);
				vec3 mcol = vec3(0.95, 0.95, 0.88) * maria;
				float edge = smoothstep(1.0, 0.92, rr);
				col = mix(col, mcol * (0.06 + 1.35 * lit), edge * moon_vis * above);
			}
		}
		col += vec3(0.6, 0.68, 0.85) * pow(max(mdot, 0.0), 60.0) * 0.35 * moon_vis * above;

		// --- bulutlar
		if (cloud_cover > 0.01 && y > 0.0) {
			vec2 uv = d.xz / (y + 0.08) * 1.6;
			vec2 wind = vec2(TIME * 0.006, TIME * 0.0025);
			float n = fbm(uv + wind);
			float n2 = fbm(uv * 2.3 - wind * 1.7 + 4.0);
			float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.32, n * 0.75 + n2 * 0.35);
			c *= smoothstep(0.0, 0.18, y);
			// güneşe bakan kenar aydınlansın
			float silver = pow(max(sdot, 0.0), 6.0) * sun_vis;
			float thick = clamp((n - 0.45) * 2.0, 0.0, 1.0);
			vec3 cc = mix(cloud_color, cloud_shade, thick * 0.8) + sun_color * silver * 0.35;
			col = mix(col, cc, c * 0.92);
		}
		COLOR = col;
	}
}
