shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Netting: cords in lozenges with a knot at each crossing. UV is in metres.
uniform vec4 col : source_color = vec4(0.93, 0.86, 0.70, 1.0); uniform float mesh = 0.16; uniform float thick = 0.10;
void vertex() { if (INSTANCE_CUSTOM.a > 0.5) UV *= INSTANCE_CUSTOM.xy; }
void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / mesh, f = abs(fract(q) - 0.5), w = fwidth(q); float d = min(f.x, f.y), t = thick * 0.5; vec2 e = smoothstep(vec2(t) + w, vec2(t) - w * 0.2, f);
	// from afar the cords run together into a veil
	float a = max(e.x, e.y); a = mix(a, thick * 2.6, smoothstep(0.35, 0.9, max(w.x, w.y))); a = max(a, smoothstep(t * 3.2, t * 2.2, length(f)));
	a = max(a, smoothstep(0.965, 0.975, UV2.x)); ALBEDO = col.rgb * (0.85 + 0.15 * d); ROUGHNESS = 0.95; ALPHA = a; ALPHA_SCISSOR_THRESHOLD = 0.32;
}
