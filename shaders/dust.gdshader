shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Soft billboard dust. Lit once per vertex-ish, fades where it meets the ground and near the camera.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_t : hint_depth_texture, filter_nearest;
uniform bool soft = true;
uniform float density = 0.6;
uniform float near = 0.4;   // nothing closer than this: none drifts through the cab you sit in
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;                  // how hot a puff is when it is born. It cools into plain smoke
global uniform vec4 sand_color;
varying float seed; varying float age;
void vertex() {
	seed = INSTANCE_CUSTOM.w; age = INSTANCE_CUSTOM.y; mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); float a = INSTANCE_CUSTOM.x; float s = length(MODEL_MATRIX[0].xyz);
	mat4 r = mat4(vec4(cos(a), -sin(a), 0, 0), vec4(sin(a), cos(a), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1)); MODELVIEW_MATRIX = mv * r * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1)); NORMAL = normalize((vec4(0.0, 1.0, 0.0, 0.0) * INV_VIEW_MATRIX).xyz * 0.6 + vec3(0.0, 0.0, 0.8));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; vec2 at = UV * 0.42 + seed * 7.0; vec4 big = texture(noise_t, at + vec2(0.0, TIME * 0.015)), fine = texture(noise_t, at * 2.7 - vec2(TIME * 0.02, 0.0));
	float len = length(q); float d = 1.0 - smoothstep(0.0, 1.0, length(q + (big.gb - 0.5) * 1.5 + (fine.gb - 0.5) * 0.5));   // torn by noise, so that no puff is round
	float a = d * smoothstep(0.22, 0.85, big.r * 0.55 + fine.r * 0.30 + d * 0.45) * (1.0 - smoothstep(0.55, 1.0, len)) * 1.35 * density * COLOR.a;
	if (soft) { float z = texture(depth_t, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); a *= smoothstep(0.0, 1.3, VERTEX.z - v.z / v.w); } a *= smoothstep(near, near + 1.8, -VERTEX.z);
	ALBEDO = sand_color.rgb * COLOR.rgb * tint.rgb * 1.08; ALPHA = clamp(a, 0.0, 1.0); ROUGHNESS = 1.0;
	if (glow > 0.0) { float hot = pow(max(1.0 - age * 1.25, 0.0), 2.2) * smoothstep(0.30, 0.80, fine.r * 0.55 + d * 0.60); EMISSION = glow * hot * mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.62, 0.22), hot); }
}
