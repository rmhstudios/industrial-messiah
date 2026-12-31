shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// The light of somebody who says: look. A small star that stands over the spot, the thread of light it hangs on, and a ring on the ground.
// One mesh, three flat pieces of it told apart by UV2.x: 0 the star, 1 the thread, 2 the ring. It keeps its size in the picture as it gets far.
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float stand = 2.0;   // metres from the spot to the star
uniform float shown = 1.0;
varying float kind;
void vertex() {
	kind = UV2.x; vec3 at = MODEL_MATRIX[3].xyz; float s = clamp(distance(CAMERA_POSITION_WORLD, at) / 30.0, 1.0, 7.0);
	float up = stand + 0.08 * sin(TIME * 2.4); vec2 q = UV * 2.0 - 1.0;
	if (kind < 0.5) VERTEX = at + vec3(0.0, up, 0.0) + (INV_VIEW_MATRIX[0].xyz * q.x - INV_VIEW_MATRIX[1].xyz * q.y) * 1.1 * s;
	else if (kind < 1.5) { vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - at)); VERTEX = at + side * q.x * 0.2 * s + vec3(0.0, (1.0 - UV.y) * up, 0.0); }
	else VERTEX = at + vec3(q.x, 0.0, q.y) * 0.9 * min(s, 2.5) + vec3(0.0, 0.09, 0.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float d = length(q); vec3 c = vec3(0.0); float a = 0.0;
	if (kind < 0.5) {
		float core = 1.0 - smoothstep(0.17, 0.22, d), rim = (1.0 - smoothstep(0.27, 0.32, d)) * (1.0 - core), halo = exp(-d * d * 4.5) * max(0.0, 1.0 - d);
		float rays = (exp(-abs(q.x) * 16.0) * max(0.0, 1.0 - abs(q.y)) + exp(-abs(q.y) * 16.0) * max(0.0, 1.0 - abs(q.x))) * (0.75 + 0.25 * sin(TIME * 5.0));
		a = max(max(core, rim), max(halo * 0.75, rays * 0.95)); c = mix(col.rgb, vec3(1.0, 0.97, 0.9), core * 0.7 + rays * 0.3) * a;
	} else if (kind < 1.5) {
		a = exp(-q.x * q.x * 6.0) * (1.0 - abs(q.x)) * mix(0.25, 0.8, 1.0 - UV.y); c = mix(col.rgb, vec3(1.0, 0.95, 0.85), exp(-q.x * q.x * 30.0) * 0.5) * a;
	} else {
		float p = fract(TIME * 0.8), ring = exp(-pow((d - 0.42) * 11.0, 2.0)), wave = exp(-pow((d - mix(0.42, 0.95, p)) * 13.0, 2.0)) * (1.0 - p);
		a = (ring * 0.85 + wave * 0.7) * step(d, 1.0); c = col.rgb * a;
	}
	ALBEDO = c * shown * 1.1; ALPHA = a * shown * 0.85;
}
