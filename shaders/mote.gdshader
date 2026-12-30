shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Points of light that hang in the air: pollen in the sun, fireflies at night. Small, soft and few. Under water they are what drifts in it, and give no light.
global uniform float dark; global uniform vec4 sunk;
varying float seed; varying float age;
void vertex() {
	seed = INSTANCE_CUSTOM.w; age = INSTANCE_CUSTOM.y; float s = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); s = max(s, -c.z * 0.014); c.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * c;   // never thinner than a brush can dot
}
void fragment() {
	float d = length(UV * 2.0 - 1.0); if (d > 1.0) { discard; }
	float pulse = mix(0.75 + 0.25 * sin(TIME * 1.7 + seed * 40.0), smoothstep(0.2, 0.9, sin(TIME * (0.9 + seed) + seed * 60.0)), dark), k = smoothstep(1.0, 0.0, d);
	vec3 c = mix(vec3(1.0, 0.86, 0.52), seed < 0.6 ? vec3(0.95, 1.0, 0.45) : vec3(0.62, 0.80, 1.0), dark);
	ALBEDO = c * (k * k * mix(0.55, 1.5, dark) + smoothstep(0.42, 0.30, d) * mix(0.35, 1.4, dark)) * pulse * smoothstep(0.0, 0.15, age) * smoothstep(1.0, 0.8, age);
	if (sunk.x > 0.0) { ALBEDO = mix(ALBEDO, vec3(0.42, 0.66, 0.60) * k * k * sunk.z * 0.5, sunk.x); }
}
