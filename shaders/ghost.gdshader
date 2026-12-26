shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_back;
uniform vec4 col : source_color = vec4(0.3, 0.7, 1.0, 1.0);
varying vec3 at;
varying vec4 tint;   // a colour of its own for each one of a MultiMesh, see Ghosts in features/tablets.gd. Nothing there for all others
void vertex() { tint = INSTANCE_CUSTOM; at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz; }
// Level lines half a metre apart stand still on it, a bright band climbs through it now and then, and it breathes.
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0), w = fwidth(at.y) * 1.5 + 0.004, l = abs(fract(at.y * 2.0) - 0.5) * 0.5, line = (1.0 - smoothstep(0.0, w, l)) * clamp(1.0 - w * 6.0, 0.0, 1.0);
	float up = at.y - (fract(TIME * 0.42) * 14.0 - 2.0), band = exp(-up * up * (up > 0.0 ? 60.0 : 1.6));
	ALBEDO = mix(col.rgb, tint.rgb, tint.a) * (0.17 + f * 0.9 + line * 0.16 + band * 0.42 + 0.03 * sin(TIME * 2.6)); ALPHA = 0.85;
}
