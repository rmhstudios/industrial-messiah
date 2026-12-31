shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Light out of the sky, and light that stands round those who pray. UV2.x tells the pieces apart: 0 a shaft that turns to the eye, 1 rings on the ground, 2 a low curtain on a ring, 3 rays from a blow.
uniform vec4 col : source_color = vec4(1.0, 0.80, 0.36, 1.0);
uniform float shown = 1.0;
uniform float grown = 1.0;   // shaft: how wide. rings: how far the wave has run. curtain: how high
varying float kind;
void vertex() {
	kind = UV2.x;
	if (kind < 0.5) { vec3 o = MODEL_MATRIX[3].xyz, away = CAMERA_POSITION_WORLD - o; vec3 side = normalize(vec3(away.z, 0.0, -away.x) + vec3(1e-4, 0.0, 0.0)); vec3 p = o + side * VERTEX.x * grown + vec3(0.0, VERTEX.y, 0.0); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz; }
	else if (kind > 2.5) VERTEX = (inverse(MODEL_MATRIX) * vec4(MODEL_MATRIX[3].xyz + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * grown, 1.0)).xyz;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float a = 0.0; vec3 pale = vec3(1.0, 0.97, 0.88), c = col.rgb;
	if (kind < 0.5) {   // UV.y 0 above, 1 on the ground
		float core = 1.0 - smoothstep(0.20, 0.27, abs(q.x)), mid = 1.0 - smoothstep(0.52, 0.60, abs(q.x)), out_ = 1.0 - smoothstep(0.80, 1.0, abs(q.x));
		float line = 0.85 + 0.15 * step(0.5, fract(q.x * 7.0 + 0.3 * sin(TIME * 1.3)));
		a = (out_ * 0.16 + mid * 0.24 * line + core * 0.42) * smoothstep(0.0, 0.35, UV.y); c = mix(c, pale, core * 0.85 + mid * 0.2);
	} else if (kind < 1.5) {
		float d = length(q), t = atan(q.y, q.x), leaf = 0.5 + 0.5 * cos(t * 12.0 + TIME * 0.35);
		float line = smoothstep(0.045, 0.025, abs(d - 0.86)), thin = smoothstep(0.020, 0.008, abs(d - 0.74)), petals = smoothstep(0.02, 0.0, d - (0.60 + 0.10 * leaf)) * smoothstep(0.0, 0.02, d - (0.535 + 0.10 * leaf));
		float wave = smoothstep(0.09, 0.0, abs(d - fract(TIME * 0.35))) * (1.0 - fract(TIME * 0.35)) * 0.35;
		a = max(max(line * 0.95, thin * 0.7), max(petals * 0.8, wave)) + 0.13 * (1.0 - smoothstep(0.80, 0.9, d)); a *= smoothstep(grown + 0.02, grown - 0.02, d); c = mix(c, pale, line * 0.6);
	} else if (kind < 2.5) {   // UV.x round, UV.y 0 above
		float ray = 0.5 + 0.5 * sin(UV.x * 6.28318 * 17.0 + TIME * 0.7) * sin(UV.x * 6.28318 * 7.0 - TIME * 0.5), up = 1.0 - UV.y;
		a = (1.0 - smoothstep(0.0, 0.35 + 0.65 * ray, up / max(grown, 0.01))) * 0.55; c = mix(c, pale, (1.0 - up) * 0.5);
	} else {
		float d = length(q), t = atan(q.y, q.x), n = 0.62 + 0.38 * cos(t * 9.0) * cos(t * 5.0 + 1.0);
		a = smoothstep(0.06, 0.0, d - n * 0.95) * 0.75; c = mix(c, pale, smoothstep(0.05, 0.0, d - n * 0.6));
	}
	ALBEDO = c * a * shown * 1.12; ALPHA = a * shown * 0.8;
}
