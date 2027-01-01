shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
// A fish that swims. Seen from above the water it is a dark shape right under the surface, for the river is drawn as if nothing could be seen through it; whoever dives sees the fish itself.
uniform float above = 1.0; uniform float sea = 0.0;
varying float seen; varying vec3 at;
void vertex() {
	float own = INSTANCE_CUSTOM.r, fast = INSTANCE_CUSTOM.g, down = INSTANCE_CUSTOM.a; seen = INSTANCE_CUSTOM.b; at = VERTEX;
	float tail = smoothstep(0.18, -0.35, VERTEX.x); VERTEX.z += sin(TIME * (5.0 + fast * 6.0) + own * 40.0 + VERTEX.x * 7.0) * (0.02 + 0.10 * tail) * min(1.0, 0.45 + fast);
	if (above > 0.5) { vec4 p = MODEL_MATRIX * vec4(VERTEX.xy, VERTEX.z * 2.1, 1.0); p.y = sea + 0.035 + VERTEX.y * 0.02; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * p; seen *= exp(-down * 0.35); }
	else { POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); }   // once a shader names it, it is all there is
}
void fragment() {
	if (above > 0.5) { ALBEDO = vec3(0.012, 0.075, 0.16); ROUGHNESS = 1.0; SPECULAR = 0.0; ALPHA = seen * 0.85 * smoothstep(1.0, 0.75, abs(at.x) / 0.42 * 0.8); }
	else { ALBEDO = mix(vec3(0.80, 0.88, 0.92), vec3(0.10, 0.27, 0.42), smoothstep(-0.05, 0.09, at.y)); ROUGHNESS = 0.35; ALPHA = seen; }
}
