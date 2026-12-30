shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light around a pilgrim, one picture that always faces you. INSTANCE_CUSTOM.x 0: glow and shaft, behind the body. 1: motes, before it.
uniform float strength = 1.0; global uniform vec4 sunk;
varying float front; varying float seed;
float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void vertex() {
	front = INSTANCE_CUSTOM.x; seed = INSTANCE_CUSTOM.y; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); vec3 up = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0); vec3 to = normalize(-c.xyz);
	float there = step(0.01, dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz));   // made too small to be seen: nobody is there any more, see PlagueView.Places
	vec3 side = normalize(cross(up, to)); c.xyz += to * (front > 0.5 ? 0.45 : -0.40) + (side * VERTEX.x + up * VERTEX.y) * there; POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(4.0, 4.4); p.y = -p.y; vec3 gold = vec3(1.0, 0.80, 0.46), k = vec3(0.0); float edge = smoothstep(2.0, 1.1, abs(p.x)) * smoothstep(2.2, 1.3, abs(p.y));
	if (front < 0.5) {
		vec2 q = p - vec2(0.0, 0.80); float r = length(q), a = atan(q.x, q.y);   // the head is here
		float rays = 0.55 + 0.45 * pow(abs(sin(a * 11.0 + sin(TIME * 0.15 + seed) * 0.6)) * abs(cos(a * 5.0 - TIME * 0.05)), 1.4);
		k = gold * (exp(-pow((r - 0.205) * 16.0, 2.0)) * 0.42 + exp(-r * r * 5.5) * 0.42 + exp(-r * 1.9) * 0.27 * rays + exp(-(p.x * p.x * 3.2 + p.y * p.y * 0.55)) * 0.09 + exp(-p.x * p.x * 5.0) * smoothstep(-1.6, 2.0, p.y) * 0.09) * smoothstep(-1.0, -0.1, p.y);
	} else {
		for (int i = 0; i < 22; i++) {
			float f = float(i) + seed * 7.0, t = fract(h1(f) + TIME * (0.035 + 0.03 * h1(f + 3.0))); vec2 o = vec2((h1(f + 1.0) - 0.5) * 2.3 + 0.12 * sin(TIME * 0.7 + f), mix(-0.95, 1.75, t)); float d = length(p - o), s = 0.008 + 0.012 * h1(f + 5.0);
			k += gold * (smoothstep(s, s * 0.4, d) * 1.6 + exp(-d * d * 700.0) * 0.22) * sin(t * 3.14159) * (0.6 + 0.4 * sin(TIME * 2.0 + f * 5.0));
		}
	}
	if (sunk.x > 0.0) { k *= mix(1.0, exp(-length(VERTEX) * 0.13) * smoothstep(0.0, 0.7, sunk.y - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y), sunk.x); }   // the water swallows it, and the surface does not cut it off
	ALBEDO = k * edge * strength;
}
