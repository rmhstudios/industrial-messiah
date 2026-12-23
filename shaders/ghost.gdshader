shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_back;
uniform vec4 col : source_color = vec4(0.3, 0.7, 1.0, 1.0);
void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0); ALBEDO = col.rgb * (0.16 + f * 0.9 + 0.08 * step(0.5, fract(FRAGCOORD.y * 0.12 + TIME))); ALPHA = 0.85; }
