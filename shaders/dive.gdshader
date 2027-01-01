shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, depth_test_disabled, unshaded, cull_back, shadows_disabled, fog_disabled;
// The way a drawn stream takes below what stands there: golden arrows that are seen through it, blue would be lost on water, and a glow that runs along them.
uniform vec4 col : source_color = vec4(1.0, 0.7, 0.12, 1.0);
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; vec2 way = normalize(MODEL_MATRIX[2].xz); at.x = dot(at, way); }
void fragment() { float run = 0.5 + 0.5 * sin(at.x * 1.57 + TIME * 5.0), a = 0.75 + 0.2 * run; ALBEDO = col.rgb * (0.95 + 0.6 * run) * a; ALPHA = a; }
