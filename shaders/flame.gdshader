shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
// Fire round the blade of a flaming sword, drawn anew twelve times a second: white at the steel, gold, coral at the tongues.
#define FIGURE
#define FIRE
#include "res://shaders/surf.gdshaderinc"
void fragment() {
	float l = run.x, a = run.y, side = sign(a), t = run.z, w = 0.105 * smoothstep(-0.05, 0.22, l) * (1.0 - 0.55 * l);
	// tongues lean out and upwards along the blade: the further out, the older
	float d = abs(a) / w, q = l * 5.2 - d * 1.5 - t * 3.1 + side * 1.7; float n = texture(noise_t, vec2(a * 1.6 + t * 0.09, l * 0.80 - t * 0.95)).r, saw = 1.0 - fract(q + n * 1.6), m = texture(noise_t, vec2(a * 5.0, l * 2.3 - t * 1.7)).b;
	float f = 0.30 + 0.62 * saw + (m - 0.5) * 0.7 - d - smoothstep(0.70, 1.0, l) * 0.8;
	ALBEDO = mix(mix(vec3(0.98, 0.32, 0.22), vec3(1.0, 0.68, 0.22), smoothstep(0.05, 0.28, f)), vec3(1.0, 0.96, 0.76), smoothstep(0.36, 0.62, f)) * 1.12;
	ALPHA = smoothstep(0.0, 0.10, f) * smoothstep(0.0, 0.05, l) * 0.90;
}
