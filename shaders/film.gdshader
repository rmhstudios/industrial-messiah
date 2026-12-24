shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;
// The dark see-through skin of an ornithopter blade: smoked amber, stretched between ribs, finely veined, glossy at a flat angle.
uniform vec3 tint : source_color = vec3(0.05, 0.045, 0.04);
uniform float rough = 0.22;
uniform float metallic = 0.0;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec2 q = vec2(abs(op.x) * 5.2 + op.z * 1.6, op.z * 9.0); float row = floor(q.y); q.x += mod(row, 2.0) * 0.5; vec2 f = abs(fract(q) - 0.5); vec2 aa = fwidth(q) + 0.02;
	float vein = max(smoothstep(0.5 - aa.x * 1.2, 0.5, f.x), smoothstep(0.5 - aa.y * 1.2, 0.5, f.y)) * clamp(1.0 - max(aa.x, aa.y) * 2.5, 0.0, 1.0);
	float flat_ = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	ALBEDO = mix(tint, vec3(0.012), vein); ROUGHNESS = rough; METALLIC = metallic; SPECULAR = 0.6; BACKLIGHT = vec3(0.20, 0.115, 0.05) * (1.0 - vein);
	ALPHA = clamp(0.70 + vein * 0.25 + flat_ * 0.25, 0.0, 0.97);
}
