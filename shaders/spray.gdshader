shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Sand blowing off the crest of a dune. It comes and goes with the gusts that also drive the snakes on the ground, see drifting() in sand.gdshader.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
global uniform vec4 sand_color;
global uniform float storm;
const vec2 WD = vec2(0.86, 0.51), CW = vec2(-0.51, 0.86);
varying float power; varying vec2 w;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float gust = textureLod(noise_t, vec2(dot(o.xz, WD) * 0.004 - TIME * 0.020, dot(o.xz, CW) * 0.006), 2.0).r; float d = distance(CAMERA_POSITION_WORLD, p);
	power = smoothstep(0.36, 0.60, gust + storm * 0.5) * smoothstep(5.0, 16.0, d) * (1.0 - smoothstep(260.0, 400.0, d)); w = vec2(dot(p.xz, WD), dot(p.xz, CW) + p.y * 1.7);
	if (power <= 0.0) { VERTEX = vec3(0.0); }
}
void fragment() {
	float a = texture(noise_t, vec2(w.x * 0.030 - TIME * 0.24, w.y * 0.10)).r, b = texture(noise_t, vec2(w.x * 0.08 - TIME * 0.52, w.y * 0.34 + 0.4)).g;
	float edge = smoothstep(0.0, 0.05, UV.x) * pow(max(1.0 - UV.x, 0.0), 1.4) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.55, UV.y); ALPHA = clamp(smoothstep(0.34, 0.68, a * 0.55 + b * 0.45) * edge * power * (0.75 + storm * 0.6), 0.0, 1.0); ALBEDO = sand_color.rgb * 1.30;
}
