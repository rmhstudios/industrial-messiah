shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// Things that stand or are moved by the machine: the wheels, the statue and its pieces, letters, steps, angels.
#include "vision.gdshaderinc"
uniform bool many = false;       // of many: INSTANCE_CUSTOM.x says how much of each is there
uniform float spread = 0.0;      // above 0: .x is its place in the row instead, and `come` how far the row has come
uniform float come = 0.0;
void vertex() {
	at = VERTEX; own = 1.0; seed = 0.0;
	if (many) { seed = INSTANCE_CUSTOM.y; own = spread > 0.0 ? smoothstep(0.0, spread, come - INSTANCE_CUSTOM.x) : INSTANCE_CUSTOM.x; if (spread > 0.0) { VERTEX.y -= (1.0 - own) * 0.8; } }
	tall = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; POSITION = before(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), PROJECTION_MATRIX);
}
