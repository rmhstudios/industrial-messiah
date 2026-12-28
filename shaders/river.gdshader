shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Water that runs between its banks and carries the sky: strokes of light drift along with it, foam gathers where it is shallow. Where the land is used up it runs red.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform sampler2D life_t : filter_linear, repeat_disable, hint_default_white; uniform sampler2D flow_t : filter_linear, repeat_disable; global uniform vec4 haze : source_color; global uniform float storm;
uniform float blood = 0.0; uniform vec4 healed[3];   // a plague: all of it runs red but for some rounds of clear water (x, z, metres)
#include "res://shaders/pool.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// long along the stream, narrow across it. The pattern lies in one of sixteen fixed directions and the nearest two blend: turned by the stream itself it would shear, more so the further from the middle of the map
vec4 lay(vec2 p, float dir, float slide, float seed, float fine) { float a = dir * 0.3926991; vec2 d = vec2(cos(a), sin(a)); return texture(noise_t, vec2((dot(p, d) - slide) * 0.058, dot(p, vec2(-d.y, d.x)) * 0.33) * fine + seed + mod(dir, 16.0) * 0.137); }
vec4 strokes(vec2 p, vec2 dir, float turn, float slide, float seed, float fine) { return mix(lay(p, dir.x, slide, seed, fine), lay(p, dir.y, slide, seed, fine), turn); }
void fragment() {
	vec2 p = wp.xz, hill = vec2(0.0); float dist = length(CAMERA_POSITION_WORLD - wp); vec4 w_ = vec4(0.0); if (dist < 40.0) { w_ = pool(p); hill = pool_slope(p); p -= w_.zw; } float n = texture(noise_t, p * 0.006).r, l = textureLod(life_t, p / 2048.0 + 0.5, 0.0).r, all = 0.0, red = smoothstep(0.62, 0.15, l + (n - 0.5) * 1.2 * l * (1.0 - l));
	if (blood > 0.0) { all = smoothstep(0.0, 0.35, blood * 1.35 - n); for (int i = 0; i < 3; i++) all *= smoothstep(-1.2, 1.2, length(p - healed[i].xy) - healed[i].z + (n - 0.5) * 5.0 + 1.3 * step(healed[i].z, 0.0)); red = max(red, all); }   // it spreads in clouds
	vec3 f = textureLod(flow_t, p / 2048.0 + 0.5, 0.0).rgb; vec2 v = f.rg * 2.0 - 1.0; float run = length(v), deep = f.b * 4.0; vec2 d = run > 0.02 ? v / run : vec2(0.83, 0.56); float speed = 0.5 + 1.6 * run, w16 = atan(d.y, d.x) / 0.3926991, w0 = floor(w16), turn = smoothstep(0.25, 0.75, w16 - w0); vec2 dir = vec2(w0, w0 + 1.0);
	// two layers that take turns, so that nothing ever stretches: each slides along for a while and starts over while the other covers it
	float t = TIME * 0.22 + n * 0.7, a = fract(t), b = fract(t + 0.5), k = abs(a * 2.0 - 1.0); vec4 s = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.37, 1.0), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.37 + 0.21, 1.0), k);
	// close by the broad strokes break up into finer ones, or one of them would fill the whole view
	float close = smoothstep(26.0, 5.0, dist); if (close > 0.0) { vec4 q = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.53, 3.1), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.53 + 0.4, 3.1), k); s = mix(s, s * 0.42 + q * 0.58, close); }
	// and at arm's length finer still
	float arm = smoothstep(4.5, 1.2, dist); if (arm > 0.0) { vec4 q = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.61, 9.5), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.61 + 0.3, 9.5), k); s = mix(s, s * 0.30 + q * 0.70, arm); }
	float far = 1.0 / (1.0 + dist * 0.010), rim = smoothstep(0.34, 0.02, deep + (s.g - 0.5) * 0.5), light = smoothstep(0.56, 0.61, s.r) * (0.30 + 0.70 * far), dark = smoothstep(0.50, 0.42, s.b);
	vec3 c = mix(vec3(0.15, 0.55, 0.60), vec3(0.030, 0.25, 0.46), smoothstep(0.1, 2.0, deep + (n - 0.5))); c = mix(c, c * vec3(0.50, 0.66, 0.86), dark * 0.7); c = mix(c, vec3(0.95, 1.0, 0.98), clamp(light * mix(0.62, 0.48 - 0.14 * arm, close) + rim * 0.70 + stir(w_.g, s.g, hill), 0.0, 1.0)) * (1.0 - 0.42 * smoothstep(0.022, 0.13, dot(hill, vec2(0.6, 0.8))));
	vec2 w = (s.rg - 0.5) * 0.24 * (1.0 + storm * 3.0) * far - hill * 3.0;
	ALBEDO = mix(c, mix(mix(vec3(0.86, 0.22, 0.30), vec3(0.36, 0.012, 0.035), all), mix(vec3(1.0, 0.62, 0.60), vec3(0.86, 0.20, 0.22), all), clamp(light * 0.5 + rim * (0.5 - 0.3 * all), 0.0, 1.0)), red); ROUGHNESS = 0.12; SPECULAR = 0.6; METALLIC = 0.0; EMISSION = haze.rgb * (1.0 - exp(-max(dist - 60.0, 0.0) * 0.0012)) * 0.45 + vec3(0.05, 0.0, 0.0) * red; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x, 1.0, w.y)), 0.0)).xyz);
}
