shader_type spatial;
render_mode blend_premul_alpha, depth_draw_opaque, unshaded, cull_back, shadows_disabled, fog_disabled;
// The sword of light: painted flat in three tones, gold where a face turns away and at its edges, nearly white down its middle. It goes as it came, from the hilt to the point.
uniform float gone = 0.0;    // 0 whole, 1 nothing left
uniform float heat = 0.0;    // 1 at the blow
varying vec3 at;
void vertex() { at = VERTEX; }
float speck(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW))), h = at.y / 9.0;
	float top = 1.15 - gone * 1.35, edge = h + 0.10 * speck(vec2(at.x * 9.0 + at.z * 7.0, at.y * 5.0)) - top;
	if (edge > 0.0) discard;
	vec3 rim = vec3(0.86, 0.42, 0.08), gold = vec3(1.0, 0.70, 0.22), warm = vec3(1.0, 0.86, 0.50), pale = vec3(1.0, 0.97, 0.86);
	vec3 a = mix(gold, warm, COLOR.r), b = mix(warm, pale, COLOR.r), c = mix(a, b, step(0.5, COLOR.b));   // one half of a face in light, the other in shade
	c = mix(c, pale, smoothstep(0.82, 0.88, COLOR.g) * (0.35 + 0.65 * COLOR.r)); c = mix(rim, c, smoothstep(0.10, 0.16, COLOR.g)); c = mix(c, gold, smoothstep(0.35, 0.05, face) * 0.5);
	float run = fract(h * 1.6 + TIME * 1.7); c = mix(c, vec3(1.0), smoothstep(0.86, 0.98, run) * 0.7 * COLOR.r);
	c = mix(c, vec3(1.0, 0.99, 0.94), max(heat * 0.55, smoothstep(-0.12, 0.0, edge) * step(0.01, gone)));
	ALBEDO = c * (1.0 + heat * 0.25); ALPHA = 1.0;
}
