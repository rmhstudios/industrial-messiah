shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, unshaded, cull_back;
uniform vec4 col : source_color = vec4(0.3, 0.7, 1.0, 1.0);
uniform float no = 0.0;   // this one says that nothing can stand here
global uniform float signs;   // patterns beside colour, see Hues
uniform float body = 0.0;   // how much it covers what is behind it: light alone is lost on the pale stones of the deck
varying vec3 at;
varying vec4 tint;   // a colour of its own for each one of a MultiMesh, see Ghosts in features/tablets.gd. Its alpha: 0 for all others, 1 adds light as they do, 2 covers what is behind it
void vertex() { tint = vec4(pow(INSTANCE_CUSTOM.rgb, vec3(2.2)), INSTANCE_CUSTOM.a); at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz; }
// Level lines half a metre apart stand still on it, a bright band climbs through it now and then, and it breathes.
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0), w = fwidth(at.y) * 1.5 + 0.004, l = abs(fract(at.y * 2.0) - 0.5) * 0.5, line = (1.0 - smoothstep(0.0, w, l)) * clamp(1.0 - w * 6.0, 0.0, 1.0);
	float up = at.y - (fract(TIME * 0.42) * 14.0 - 2.0), band = exp(-up * up * (up > 0.0 ? 60.0 : 1.6));
	vec3 c = mix(col.rgb, tint.rgb, min(tint.a, 1.0)); float cover = max(clamp(tint.a - 1.0, 0.0, 1.0), body) * 0.72;   // red light over white marble is pale pink, so what cannot stand has a body
	ALBEDO = c * (0.17 + f * 0.9 + line * 0.16 + band * 0.42 + 0.03 * sin(TIME * 2.6)); ALBEDO = ALBEDO * 0.85 + c * cover * 0.8; ALPHA = cover;
	if (signs > 0.0 && (tint.a > 0.0 ? tint.a > 1.0 : no > 0.0)) {   // broad slanting stripes on what cannot be, whatever colour it is
		float t = dot(at, vec3(0.55, 1.1, 0.55)), s = clamp(sin(t * 6.2832) / (fwidth(t) * 6.2832 + 0.001) * 0.5 + 0.5, 0.0, 1.0); ALBEDO = mix(ALBEDO, c * 0.02, s); ALPHA = mix(ALPHA, max(ALPHA, 0.62), s);
	}
}
