shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Water that runs between its banks and carries the sky: strokes of light drift along with it, foam gathers where it is shallow. Where the land is used up it runs red.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform sampler2D life_t : filter_linear, repeat_disable, hint_default_white; uniform sampler2D flow_t : filter_linear, repeat_disable; global uniform vec4 haze : source_color; global uniform float storm;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// long along the stream, narrow across it
vec4 strokes(vec2 p, vec2 d, float slide, float seed) { vec2 q = vec2((dot(p, d) - slide) * 0.040, dot(p, vec2(-d.y, d.x)) * 0.21); return texture(noise_t, q + seed); }
void fragment() {
	vec2 p = wp.xz; float dist = length(CAMERA_POSITION_WORLD - wp), n = texture(noise_t, p * 0.006).r, l = textureLod(life_t, p / 2048.0 + 0.5, 0.0).r, red = smoothstep(0.62, 0.15, l + (n - 0.5) * 1.2 * l * (1.0 - l));
	vec3 f = textureLod(flow_t, p / 2048.0 + 0.5, 0.0).rgb; vec2 v = f.rg * 2.0 - 1.0; float run = length(v), deep = f.b * 4.0; vec2 d = run > 0.02 ? v / run : vec2(0.83, 0.56); float speed = 0.5 + 1.6 * run;
	// two layers that take turns, so that nothing ever stretches: each slides along for a while and starts over while the other covers it
	float t = TIME * 0.22 + n * 0.7, a = fract(t), b = fract(t + 0.5), k = abs(a * 2.0 - 1.0); vec4 s = mix(strokes(p, d, a / 0.22 * speed, floor(t) * 0.37), strokes(p, d, b / 0.22 * speed, floor(t + 0.5) * 0.37 + 0.21), k);
	float far = 1.0 / (1.0 + dist * 0.010), rim = smoothstep(0.75, 0.05, deep + (s.g - 0.5) * 0.9), light = smoothstep(0.56, 0.61, s.r) * (0.30 + 0.70 * far), dark = smoothstep(0.50, 0.42, s.b);
	vec3 c = mix(vec3(0.24, 0.66, 0.62), vec3(0.035, 0.26, 0.44), smoothstep(0.1, 2.0, deep + (n - 0.5))); c = mix(c, c * vec3(0.50, 0.66, 0.86), dark * 0.7); c = mix(c, vec3(0.95, 1.0, 0.98), clamp(light * 0.62 + rim * 0.70, 0.0, 1.0));
	vec2 w = (s.rg - 0.5) * 0.24 * (1.0 + storm * 3.0) * far;
	ALBEDO = mix(c, mix(vec3(0.86, 0.22, 0.30), vec3(1.0, 0.62, 0.60), clamp(light * 0.5 + rim * 0.5, 0.0, 1.0)), red); ROUGHNESS = 0.12; SPECULAR = 0.6; METALLIC = 0.0; EMISSION = haze.rgb * (1.0 - exp(-max(dist - 60.0, 0.0) * 0.0012)) * 0.45 + vec3(0.05, 0.0, 0.0) * red; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x, 1.0, w.y)), 0.0)).xyz);
}
