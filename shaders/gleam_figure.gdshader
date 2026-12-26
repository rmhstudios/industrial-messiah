shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The light that goes out from the open eyes of whoever is holy, on a figure: a shell around the eye that only adds light.
#define FIGURE
#define GLEAM
#include "res://shaders/surf.gdshaderinc"
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0); f *= f;   // brightest in the middle, nothing at the edge, from wherever you look
	ALBEDO = vec3(1.0, 0.985, 0.95) * (0.15 * f + 0.45 * f * f * f) * (1.0 - 0.78 * dark) * (0.94 + 0.06 * sin(TIME * 1.3 + who.x));
}
