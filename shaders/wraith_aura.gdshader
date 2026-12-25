shader_type spatial;
render_mode blend_mix, cull_front, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
// What burns around a knight: the same body once more, swollen and drawn upwards. Only its far side is painted, so the knight itself
// stays black, and where the shell turns away from the eye it is thin. Red at the root, soot at the tips.
#define FIGURE
#define WRAITH
#define SHELL
#include "res://shaders/surf.gdshaderinc"
void fragment() {
	float t = run.z, n = texture(noise_t, vec2(op.x - op.z, op.y * 0.6) * 1.4 + vec2(run.y, -t * 0.8)).r * 0.6 + texture(noise_t, vec2(op.x + op.z, op.y) * 3.4 + vec2(t * 0.2, -t * 1.3)).b * 0.4;
	float f = abs(dot(normalize(NORMAL), VIEW)), body = smoothstep(0.08, 0.62, f + (n - 0.5) * 0.7), gone = smoothstep(0.0, 0.8, run.x);
	vec3 soot = vec3(0.022, 0.003, 0.014), fire = vec3(1.55, 0.030, 0.050); float lick = smoothstep(0.38, 0.62, n), low = smoothstep(0.05, 0.55, op.y);
	ALBEDO = mix(soot, fire, smoothstep(0.30, 0.80, f) * mix(0.25, 1.0, lick)) + vec3(1.0, 0.25, 0.1) * who.z * 0.6; ALPHA = clamp(body * smoothstep(0.28, 0.50, n + f * 0.22) * mix(0.05, 0.90, low) * (1.0 - gone), 0.0, 1.0) * smoothstep(0.5, 2.2, -VERTEX.z);   // close by it would only be in the way
}
