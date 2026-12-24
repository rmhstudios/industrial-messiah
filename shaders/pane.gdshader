shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Window of a cab, seen from inside: a thin film of sand, streaks and scratches that show against the light.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float dirt = 1.0;
global uniform vec4 sand_color;
global uniform float storm;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec3 n = abs(normalize(cross(dFdx(op), dFdy(op)))); vec2 u = n.x > n.y && n.x > n.z ? op.zy : (n.y > n.z ? op.xz : op.xy);
	vec4 big = texture(noise_t, u * 0.31 + 0.2), fine = texture(noise_t, u * 1.9), run = texture(noise_t, vec2(u.x * 2.6, u.y * 0.12));
	float a = 0.015 + smoothstep(0.35, 0.85, big.r * 0.6 + fine.r * 0.4) * 0.09;
	a += smoothstep(0.56, 0.80, run.g * 0.7 + fine.g * 0.3) * 0.06 + smoothstep(0.66, 0.74, fine.b) * 0.04; a *= dirt * (1.0 + storm * 1.2);
	ALBEDO = sand_color.rgb * 0.95; ROUGHNESS = 0.55; SPECULAR = 0.3; ALPHA = clamp(a, 0.0, 0.7);
}
