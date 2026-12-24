shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_back;
uniform sampler2D noise_t : repeat_enable; uniform vec3 col : source_color = vec3(0.25, 0.55, 1.0); uniform float power = 1.0;
void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5); float n = texture(noise_t, UV * vec2(3.0, 1.0) + vec2(TIME * 0.25, 0.0)).b; ALBEDO = col * (f * 1.3 + smoothstep(0.62, 0.7, n) * 0.25) * power; ALPHA = 1.0; }
