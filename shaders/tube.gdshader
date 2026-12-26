shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
// A glass tube: nothing to see but its edge and the light that runs down it.
void fragment() { float f = pow(max(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0), 2.2); ALBEDO = vec3(0.70, 0.90, 0.94); METALLIC = 0.0; SPECULAR = 0.8; ROUGHNESS = 0.08; ALPHA = 0.07 + f * 0.55; }
