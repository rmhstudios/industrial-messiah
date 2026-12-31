shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Water that runs between its banks and carries the sky: strokes of light drift along with it, foam gathers where it is shallow. Where the land is used up it runs red.
// In winter what is still freezes over (alpha of flow_t, see native/src/ice.rs): `ice` 0 to 1 is how far the ice has crept in from the banks.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform sampler2D life_t : filter_linear, repeat_disable, hint_default_white; uniform sampler2D flow_t : filter_linear, repeat_disable; global uniform vec4 haze : source_color; global uniform float storm;
uniform float blood = 0.0; uniform vec4 healed[3];   // a plague: all of it runs red but for some rounds of clear water (x, z, metres)
uniform highp sampler2D land_t : filter_nearest, repeat_disable; uniform float flood = -99.0; uniform float rain = 0.0;   // the flood: how high the land is, metres every 2 m, and how high the water stands
uniform float ice = 0.0; uniform float surface = 0.0; uniform float rush = 1.0;   // surface: how high it stands while it can freeze, with land_t. rush: how fast the strokes run, in spring faster
uniform vec4 diver[32]; uniform int divers = 0;   // who is below, two rows each: the hips and how thick they are, then the head and how thick that is. See Depths
#include "res://shaders/pool.gdshaderinc"
#include "res://shaders/current.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// A bank under a flood lies elsewhere at every moment, so the depth comes from the land itself.
float land(vec2 p) { vec2 f = clamp((p + 1024.0) * 0.5, vec2(0.0), vec2(1023.99)); ivec2 i = ivec2(f); f -= vec2(i); return mix(mix(texelFetch(land_t, i, 0).r, texelFetch(land_t, i + ivec2(1, 0), 0).r, f.x), mix(texelFetch(land_t, i + ivec2(0, 1), 0).r, texelFetch(land_t, i + ivec2(1, 1), 0).r, f.x), f.y); }
float below(vec2 p) { return flood - land(p); }
// Somebody under water, seen from above: their shape, bent as water bends what is in it, fainter the deeper they are.
float shade(vec3 v, vec2 lean) {
	vec3 d = refract(v, normalize(vec3(lean.x, 1.0, lean.y)), 0.75); float r = 0.0;
	for (int i = 0; i < divers; i += 2) {
		vec3 a = diver[i].xyz - wp, e = diver[i + 1].xyz - diver[i].xyz; float ae = dot(e, e), de = dot(d, e), da = dot(d, a), ea = dot(e, a), u = clamp((de * da - ea) / max(ae - de * de, 1e-4), 0.0, 1.0);
		vec3 q = a + e * u; float along = max(dot(q, d), 0.0), wide = mix(diver[i].w, diver[i + 1].w, u); r = max(r, smoothstep(wide * 1.35, wide * 0.75, length(q - d * along)) * exp(-along * 0.12));
	}
	return r;
}
vec2 roll(vec2 i) { return fract(sin(vec2(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)))) * 43758.5453); }
// How near to the edge between two plates: thin lines that run straight and meet.
float plates(vec2 p) {
	vec2 i = floor(p), f = fract(p); float a = 8.0, b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 o = vec2(float(x), float(y)); float d = length(o + roll(i + o) - f); if (d < a) { b = a; a = d; } else b = min(b, d); }
	return b - a;
}
void fragment() {
	// ice: from the shallows inwards, with a ragged front. Never in the flood
	float froze = 0.0, shoal = 0.0;
	if (ice > 0.0 && flood < -90.0) { vec4 q = textureLod(flow_t, wp.xz / 2048.0 + 0.5, 0.0); shoal = surface - land(wp.xz); froze = smoothstep(0.35, 0.65, q.a) * smoothstep(-0.04, 0.04, ice * 1.55 - clamp(shoal / 3.0, 0.0, 1.0) - (texture(noise_t, wp.xz * 0.05).r - 0.5) * 0.8 - 0.02); }
	vec2 p = wp.xz, hill = vec2(0.0); float dist = length(CAMERA_POSITION_WORLD - wp); vec4 w_ = vec4(0.0); if (dist < 40.0 && froze < 0.5) { w_ = pool(p); hill = pool_slope(p); p -= w_.zw; } float n = texture(noise_t, p * 0.006).r, l = textureLod(life_t, p / 2048.0 + 0.5, 0.0).r, all = 0.0, red = smoothstep(0.62, 0.15, l + (n - 0.5) * 1.2 * l * (1.0 - l));
	if (blood > 0.0) { all = smoothstep(0.0, 0.35, blood * 1.35 - n); for (int i = 0; i < 3; i++) all *= smoothstep(-1.2, 1.2, length(p - healed[i].xy) - healed[i].z + (n - 0.5) * 5.0 + 1.3 * step(healed[i].z, 0.0)); red = max(red, all); }   // it spreads in clouds
	vec3 f = textureLod(flow_t, p / 2048.0 + 0.5, 0.0).rgb; vec2 v = f.rg * 2.0 - 1.0; bool up = flood > -90.0; float deep = up ? below(p) : f.b * 4.0; if (up) v *= 1.0 - smoothstep(3.0, 5.0, deep); float run = length(v); vec2 d = run > 0.02 ? v / run : vec2(0.83, 0.56); float speed = (0.5 + 1.6 * run) * rush, w16 = atan(d.y, d.x) / 0.3926991, w0 = floor(w16), turn = smoothstep(0.25, 0.75, w16 - w0); float odd = mod(w0, 2.0); vec2 dir = vec2(w0 + odd, w0 + 1.0 - odd); turn = mix(turn, 1.0 - turn, odd);
	// two layers that take turns, so that nothing ever stretches: each slides along for a while and starts over while the other covers it
	float t = TIME * 0.22 + n * 0.7, a = fract(t), b = fract(t + 0.5), k = abs(a * 2.0 - 1.0); vec4 s = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.37, 1.0), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.37 + 0.21, 1.0), k);
	// close by the broad strokes break up into finer ones, or one of them would fill the whole view
	float close = smoothstep(26.0, 5.0, dist); if (close > 0.0) { vec4 q = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.53, 3.1), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.53 + 0.4, 3.1), k); s = mix(s, s * 0.42 + q * 0.58, close); }
	// and at arm's length finer still
	float arm = smoothstep(4.5, 1.2, dist); if (arm > 0.0) { vec4 q = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.61, 9.5), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.61 + 0.3, 9.5), k); s = mix(s, s * 0.30 + q * 0.70, arm); }
	float far = 1.0 / (1.0 + dist * 0.010), rim = up ? smoothstep(0.46 + 0.10 * sin(TIME * 0.8 + n * 14.0), 0.04, deep + (s.g - 0.5) * 0.75) : smoothstep(0.34, 0.02, deep + (s.g - 0.5) * 0.5), light = smoothstep(0.56, 0.61, s.r) * (0.30 + 0.70 * far) * (up ? 1.0 - 0.5 * smoothstep(1.0, 4.5, deep) : 1.0), dark = smoothstep(0.50, 0.42, s.b);
	float drops = 0.0; if (up) red = 0.0; if (rain > 0.0 && dist < 34.0) drops = (ring(p, 0.55, TIME * 1.7) + ring(p + 7.3, 0.83, TIME * 1.4 + 0.4)) * 0.7 * rain * smoothstep(34.0, 12.0, dist);
	vec3 c = mix(vec3(0.15, 0.55, 0.60), vec3(0.030, 0.25, 0.46), smoothstep(0.1, 2.0, deep + (n - 0.5))); c = mix(c, c * vec3(0.50, 0.66, 0.86), dark * 0.7); c = mix(c, vec3(0.95, 1.0, 0.98), clamp(light * mix(0.62, 0.48 - 0.14 * arm, close) + rim * 0.70 + stir(w_.g, s.g, hill) + drops, 0.0, 1.0)) * (1.0 - 0.42 * smoothstep(0.022, 0.13, dot(hill, vec2(0.6, 0.8))));
	vec2 w = (s.rg - 0.5) * 0.24 * (1.0 + storm * 3.0) * far - hill * 3.0;
	ALBEDO = mix(c, mix(mix(vec3(0.86, 0.22, 0.30), vec3(0.36, 0.012, 0.035), all), mix(vec3(1.0, 0.62, 0.60), vec3(0.86, 0.20, 0.22), all), clamp(light * 0.5 + rim * (0.5 - 0.3 * all), 0.0, 1.0)), red); if (divers > 0 && dist < 45.0 && froze < 0.5) { float body = shade((wp - CAMERA_POSITION_WORLD) / max(dist, 1e-3), w) * (1.0 - 0.45 * clamp(light + rim, 0.0, 1.0)); ALBEDO = mix(ALBEDO, ALBEDO * 0.18 + vec3(0.020, 0.030, 0.085), body); } ROUGHNESS = 0.12; SPECULAR = 0.6; METALLIC = 0.0; EMISSION = haze.rgb * (1.0 - exp(-max(dist - 60.0, 0.0) * 0.0012)) * 0.45 + vec3(0.05, 0.0, 0.0) * red; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x, 1.0, w.y)), 0.0)).xyz);
	if (froze > 0.0) {   // painted: pale blue in broad patches, deeper where the lake is, fine white cracks, snow drifted over it, and nothing that moves
		vec2 q = wp.xz; float a = texture(noise_t, q * 0.021).r, b = texture(noise_t, q * 0.13 + 0.37).r, fine = texture(noise_t, q * 0.6).r;
		vec3 c2 = mix(vec3(0.36, 0.64, 0.83), vec3(0.11, 0.34, 0.62), smoothstep(0.2, 2.6, shoal + (a - 0.5) * 2.0)); c2 = mix(c2, vec3(0.62, 0.82, 0.94), smoothstep(0.48, 0.62, b) * 0.45);
		float line = 0.0; if (dist < 140.0) { vec2 bent = q + (vec2(b, fine) - 0.5) * 0.9; float px = fwidth(q.x) + fwidth(q.y); line = (1.0 - smoothstep(0.012, 0.030 + px * 0.25, plates(bent * 0.27))) * smoothstep(0.30, 0.48, a) + (1.0 - smoothstep(0.006, 0.018 + px * 0.6, plates(bent * 0.83 + 7.3))) * smoothstep(0.55, 0.68, b) * 0.6; line *= smoothstep(140.0, 40.0, dist); }
		c2 = mix(c2, vec3(0.93, 0.97, 1.0), clamp(line, 0.0, 1.0) * 0.85);
		float drift = texture(noise_t, q * vec2(0.031, 0.047) + 0.71).r * 0.72 + b * 0.20 + fine * 0.08, snow = max(smoothstep(0.545, 0.575, drift), smoothstep(0.42, 0.04, shoal + (fine - 0.5) * 0.5));
		c2 = mix(c2, mix(vec3(0.74, 0.82, 0.95), vec3(0.93, 0.93, 0.95), smoothstep(0.56, 0.68, drift)), snow);
		c2 = mix(c2, vec3(0.93, 0.97, 1.0), 4.0 * froze * (1.0 - froze)); c2 = mix(c2, c2 * vec3(0.85, 0.30, 0.34), red * 0.8);
		ALBEDO = mix(ALBEDO, c2, froze); ROUGHNESS = mix(ROUGHNESS, mix(0.55, 0.95, snow), froze); SPECULAR = mix(SPECULAR, 0.25, froze);
		NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(normalize(vec3((0.5 - b) * snow * 0.35, 1.0, (0.5 - fine) * snow * 0.35)), 0.0)).xyz), froze));
	}
}
