shader_type spatial;
render_mode cull_back, specular_disabled;
// The pillar of cloud: many round puffs that roll in themselves. By night a fire burns in it, and from close by a puff draws back so that it never fills the eye.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; global uniform float dark; uniform float grown = 1.0;
varying float fire; varying vec3 o;
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz; float big = length(MODEL_MATRIX[0].xyz), seed = INSTANCE_CUSTOM.r * 17.0; o = VERTEX;
	vec3 q = VERTEX * 1.5 + seed; float roll = TIME * 0.16; float lump = textureLod(noise_t, q.xy * 0.13 + roll * 0.06, 0.0).r + textureLod(noise_t, q.yz * 0.13 - roll * 0.05, 0.0).r + textureLod(noise_t, q.zx * 0.13 + 0.4, 0.0).r;
	float near = IN_SHADOW_PASS ? 1.0 : smoothstep(0.7, 2.2, distance(mid, CAMERA_POSITION_WORLD) / max(big, 0.01));
	float size = clamp(grown * 1.7 - INSTANCE_CUSTOM.g * 0.7, 0.0, 1.0) * near; VERTEX *= size * (0.62 + 0.27 * lump); VERTEX.y += sin(TIME * 0.7 + seed) * 0.05; fire = INSTANCE_CUSTOM.b;
}
void fragment() {
	float n = texture(noise_t, o.xy * 0.30 + o.z * 0.2).r, lit = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.56, 0.60, 0.82), vec3(0.97, 0.95, 0.91), smoothstep(0.30, 0.95, lit + (n - 0.5) * 0.5)); ROUGHNESS = 1.0;
	float flick = 0.75 + 0.25 * sin(TIME * 5.0 + o.y * 3.0 + n * 9.0);
	EMISSION = ALBEDO * 0.12 * (1.0 - dark) + mix(vec3(0.95, 0.30, 0.06), vec3(1.0, 0.72, 0.30), smoothstep(0.45, 0.62, n + 0.1)) * dark * fire * flick * smoothstep(1.0, 0.25, lit * 0.8) * 1.6;
}
