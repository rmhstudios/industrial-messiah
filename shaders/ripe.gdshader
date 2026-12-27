shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The light of the forbidden fruit: one square that always faces you. Close by a soft gold rim behind the fruit, from afar a red star with
// a golden heart. It covers what is behind it as well as adding light, or it would be nothing before a bright sky.
global uniform float dark;
uniform float far : hint_range(0.0, 1.0) = 0.0;   // 0 at the tree, 1 where the fruit itself is too small to see
uniform float heart = 0.2;   // how wide the gold is, of 1. Wide while the fruit hangs before it
varying vec2 at;
void vertex() {
	at = UV * 2.0 - 1.0; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); c.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz); POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	float r = length(at), a = atan(at.y, at.x), breath = 0.93 + 0.07 * sin(TIME * 1.7), rim = smoothstep(1.0, 0.0, r); rim *= rim;
	float ray = pow(abs(cos(a * 2.0 + 0.12 * sin(TIME * 0.6))), 26.0) * smoothstep(1.0, 0.15, r), between = pow(abs(sin(a * 2.0 + 0.12 * sin(TIME * 0.6))), 20.0) * smoothstep(0.62, 0.1, r) * 0.7;
	float red = clamp(smoothstep(heart + 0.34, heart + mix(0.02, 0.20, dark), r) + rim * 0.45 + (ray + between) * 1.1, 0.0, 1.0) * breath * smoothstep(1.0, 0.8, r), gold = clamp(smoothstep(heart + 0.09, heart - 0.13, r) + (ray + between) * smoothstep(0.55, 0.1, r) * 0.6, 0.0, 1.0);
	// by night the red stays dark where it lies before a lit wall, and the gold is all the hotter
	vec3 star = mix(vec3(1.0, 0.01, 0.07), vec3(1.5, 1.05, 0.42), gold) * mix(1.0, mix(mix(0.8, 1.8, gold), 2.0, smoothstep(0.34, 0.22, heart)), dark), near = vec3(1.0, 0.62, 0.20) * rim * breath * mix(0.55, 0.45, dark);
	ALBEDO = mix(near, star * red, far); ALPHA = mix(rim * 0.35, red * 0.96, far);
}
