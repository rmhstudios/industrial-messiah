shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// How far something reaches, see features/reach.gd: a ring of light on the ground, and light round the foot of whatever it covers.
// One shader for both, told apart by UV2.x: 0 the ring, 1 light that stands up round a building, 2 a rim on the ground before it, 3 a plate over a stream.
const int N = 192;   // Reach.N
uniform vec4 col : source_color = vec4(1.0, 0.7, 0.12, 1.0);
uniform vec3 at;             // the middle and how far the ring has opened
uniform float shown = 1.0;
uniform float high[193];     // the ground under the ring
varying float kind; varying float lit; varying float round_;
void vertex() {
	kind = UV2.x; lit = 1.0; vec3 p;
	if (kind < 0.5) {
		float a = UV.x * TAU; vec2 way = vec2(cos(a), sin(a)); int i = int(UV.x * float(N) + 0.5); p = vec3(at.x + way.x * at.z, high[i], at.y + way.y * at.z);
		float s = clamp(distance(CAMERA_POSITION_WORLD, p) / 25.0, 1.0, 5.0); round_ = UV.x * at.z * TAU;   // it stays as wide in the picture as it gets far
		p.xz += way * VERTEX.x * 0.2 * s; p.y += 0.07 * s + VERTEX.y * 1.3 * s;
	} else {
		vec3 o = MODEL_MATRIX[3].xyz; float half_ = INSTANCE_CUSTOM.x * 0.5; bool stream = INSTANCE_CUSTOM.y > 0.5; round_ = 0.0;
		lit = distance(o.xz, at.xy) <= at.z && stream == (kind > 2.5) ? 1.0 : 0.0;
		p = o + (kind > 2.5 ? vec3(VERTEX.x * 0.8, 0.52, VERTEX.z * 0.8) : vec3(VERTEX.x * half_ + NORMAL.x * UV2.y * 0.45, 0.06 + VERTEX.y * 1.1, VERTEX.z * half_ + NORMAL.z * UV2.y * 0.45)) * lit;
	}
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0);
}
// Gold with an umber edge, so that it stands out from sand as well as from grass.
void fragment() {
	float a; float edge = 0.0; float solid = 0.55;
	if (kind < 0.5) {
		float run = 0.85 + 0.15 * sin(round_ * 0.5 - TIME * 1.6);
		if (UV2.y > 0.5) a = pow(1.0 - UV.y, 1.8) * 0.9 * run; else { a = run; solid = 1.0; edge = smoothstep(0.56, 0.72, abs(UV.y * 2.0 - 1.0)); }
	} else if (kind < 1.5) { a = pow(1.0 - UV.y, 1.6) * 0.8; solid = 0.8; }
	else if (kind < 2.5) { solid = 1.0; edge = smoothstep(0.5, 0.62, UV.y); a = (1.0 - smoothstep(0.72, 1.0, UV.y)) * 0.95; }
	else { vec2 q = abs(UV * 2.0 - 1.0); a = 0.34 + 0.5 * smoothstep(0.6, 1.0, max(q.x, q.y)); }
	a *= shown * lit; ALBEDO = mix(col.rgb * 1.4, vec3(0.33, 0.12, 0.02), edge) * a; ALPHA = a * solid;
}
