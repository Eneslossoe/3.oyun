shader_type spatial;
// Ateşböcekleri: geceleri gölet ve orman kıyısında yavaşça gezinen, ara ara yanıp sönen ışık
// noktaları. Her örnek kameraya dönük küçük bir kare; yol ve yanıp sönme ekran kartında.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform vec3 glow : source_color = vec3(0.78, 1.0, 0.32);
uniform float roam = 2.2;
varying float v_a;
varying vec2 v_uv;

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float ph = cu.x * 6.2831853;
	float t = TIME;
	vec3 p = vec3(
		sin(t * 0.21 + ph) * roam + sin(t * 0.73 + ph * 2.0) * 0.45,
		0.55 + 0.45 * sin(t * 0.29 + ph * 1.3) + 0.18 * sin(t * 1.13 + ph),
		cos(t * 0.17 + ph * 1.7) * roam + cos(t * 0.81 + ph * 2.3) * 0.45);
	// kısa parıltılar: her birinin kendi ritmi
	float b = pow(max(0.0, sin(t * (0.7 + cu.y * 0.9) + ph * 3.0)), 5.0);
	v_a = b * night;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 upv = INV_VIEW_MATRIX[1].xyz;
	float s = (0.065 + 0.065 * b) * step(0.003, v_a);
	VERTEX = p + (right * VERTEX.x + upv * VERTEX.y) * s * 2.0;
	v_uv = UV;
}

void fragment() {
	float d = length(v_uv - 0.5) * 2.0;
	float a = clamp(1.0 - d, 0.0, 1.0);
	a = a * a * (0.6 + 0.4 * a);
	ALBEDO = glow * 1.6;
	ALPHA = a * v_a;
}
