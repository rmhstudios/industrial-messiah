shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Flecks of light that rise, or chaff that a wind carries off (`wind`, from the second `t` 0 on). INSTANCE_CUSTOM: four numbers thrown once.
uniform vec3 tone : source_color = vec3(1.0, 0.84, 0.52);
uniform float power = 1.0; uniform float dim = 1.0;
uniform vec3 box = vec3(2.0, 1.5, 2.0);   // metres from the middle
uniform float up = 0.4; uniform float size = 0.05; uniform float t = 0.0;
uniform vec3 wind = vec3(0.0);
varying float shine;
void vertex() {
	vec4 d = INSTANCE_CUSTOM; vec3 p = (d.xyz * 2.0 - 1.0) * box; float s = size * (0.4 + d.w);
	if (dot(wind, wind) > 0.0) { float a = max(0.0, t - d.w * 1.4); p += wind * a * a * (0.25 + 0.5 * d.x) + vec3(sin(a * 3.0 + d.y * 9.0), sin(a * 4.1 + d.z * 7.0) * 0.6, cos(a * 2.6 + d.x * 8.0)) * a * 0.55; shine = smoothstep(0.0, 0.25, a) * smoothstep(4.2, 2.4, a); s *= 0.35 + abs(sin(TIME * 7.0 + d.x * 30.0)); }
	else { float a = fract(d.w + TIME * up * 0.12 * (0.6 + d.x)); p.y += (a - 0.5) * box.y * 1.2; p.xz += vec2(sin(TIME * 0.7 + d.y * 20.0), cos(TIME * 0.6 + d.x * 20.0)) * 0.25; shine = sin(a * PI) * (0.6 + 0.4 * sin(TIME * 2.3 + d.z * 30.0)); }
	vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0); c.xy += VERTEX.xy * 2.0 * max(s, -c.z * 0.0011); POSITION = PROJECTION_MATRIX * c;
}
void fragment() { float r = length(UV * 2.0 - 1.0); ALBEDO = tone * power * dim; ALPHA = smoothstep(1.0, 0.45, r) * clamp(shine, 0.0, 1.0) * min(power, 1.0); }
