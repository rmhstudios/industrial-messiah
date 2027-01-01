shader_type spatial;
render_mode cull_back;
// The desert. The mesh gives the big dunes; ripples, prints, bare ground, spice, glitter and rock are all per pixel.
// What the light does with it is at the end: beyond the reach of the shadow map every spot knows when the sun leaves it.
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/strokes.gdshaderinc"
#include "res://shaders/season.gdshaderinc"
uniform float snow_level = -999.0;   // of the water: no snow below it
uniform sampler2D sand_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple_t : filter_linear_mipmap_anisotropic, repeat_enable;   // slope along and across the wind, height
uniform sampler2D pan_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_t : filter_linear_mipmap_anisotropic, repeat_disable;  // normal x z, hollow, rock above the sand at its foot or bare ground below zero. NativeTerrain.ground
uniform sampler2D sunlit_t : filter_linear, repeat_disable;       // first and last sun
uniform sampler2D spice_t : filter_linear, repeat_disable;
uniform sampler2DArray deform_t : filter_linear, repeat_disable;   // tiles of 192 texels, each with a border of its neighbours
uniform sampler2DArray track_t : filter_linear, repeat_disable;   // long lived coarse disturbance (whole world)
uniform sampler2D grass_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D grass_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D moss_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D life_t : filter_linear, repeat_disable, hint_default_white;   // what is left of the garden, one texel for 8 m. See native/src/garden.rs
uniform vec4 deform_win;          // origin xz, size, texel
uniform float deform_side = 8.0;  // tiles per side
uniform float deform_range = 0.6;
uniform float ripple_k = 1.0;
uniform bool detail_on = true;
uniform float shadow_far = 90.0;  // reach of the shadow map
uniform float day = 0.5;          // 0 sunrise, 1 sunset, below 0 night
global uniform vec4 sand_color;
global uniform vec4 haze;
global uniform float storm;
global uniform vec4 sunk;         // the eye is under water: how far, how high that stands, how much light comes down
global uniform vec4 rumble;       // world xyz + strength: machinery shaking loose sand near it
varying vec3 wp; varying float lit; varying vec4 glint;

uniform int wave_n = 0;
uniform vec4 wave[4];             // worms under the sand: xz, yaw, strength. The ground itself swells over them
const vec2 WD = vec2(0.86, 0.51), CW = vec2(-0.51, 0.86);   // downwind and across, as the dunes were made

// A steep bow in front, a long sinking ridge behind.
float swell(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < wave_n; i++) {
		vec2 d = p - wave[i].xy, f = vec2(-sin(wave[i].z), -cos(wave[i].z)); float s = -dot(d, f), u = dot(d, vec2(f.y, -f.x)) + sin(s * 0.11) * smoothstep(8.0, 50.0, s) * 2.5;
		float a = s < 0.0 ? exp(-s * s / 60.0) : exp(-s / 38.0) * (0.86 + 0.14 * cos(s * 0.42)); float w = 7.5 + clamp(s, 0.0, 60.0) * 0.07; h = max(h, wave[i].w * a * exp(-u * u / (w * w)));
	}
	return h * 6.5;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wave_n > 0) { float h = swell(wp.xz) * (1.0 - COLOR.r); VERTEX.y += h; wp.y += h; }
}

vec4 tap(sampler2D a, sampler2D b, vec2 u) { vec2 q = texture(a, u).rg; return vec4(q.x, texture(b, u).rg, q.y); }   // brightness, slope, roughness
vec3 hash3(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
float tiled(sampler2DArray t, vec2 uv, float side, float n) { vec2 g = uv * side, c = min(floor(g), side - 1.0); return textureLod(t, vec3(((g - c) * n + 1.0) / (n + 2.0), c.y * side + c.x), 0.0).r; }
float deform(vec2 p) { return (tiled(deform_t, fract(p / deform_win.z), deform_side, 192.0) * 255.0 - 128.0) / 127.0 * deform_range; }


// ---- the ground at your feet, up to about 9 m: ripples, single grains, lumps, and grit on flat rock
// The same grown pattern once more, small: it forks and ends like the big one, which rows of sines never do.
vec2 near_ripples(vec2 q, float ra, inout float grain) {
	vec3 r = texture(ripple_t, vec2(q.x + q.y * 0.21, q.y - q.x * 0.21) / 1.45 + 0.6).rgb; grain *= 1.0 + (r.z - 0.5) * 0.12 * ra; vec2 s = (r.xy - 0.5) * 0.34 * ra; return WD * s.x + CW * s.y;
}
void near_grains(vec2 p, float dist, inout vec3 g, inout vec3 c) {
	if (dist < 60.0) { vec4 s = tap(sand_t, sand_n, p * 0.55); float k = 1.0 - smoothstep(20.0, 60.0, dist); g.x += (s.g - 0.5) * 0.35 * k; g.z += (s.b - 0.5) * 0.35 * k; c *= mix(1.0, 0.72 + s.r * 0.56, k * 0.8); }
	if (dist < 16.0) {   // single grains and small lumps, only right in front of you
		vec2 q = vec2(p.x * 0.80 - p.y * 0.60, p.x * 0.60 + p.y * 0.80); vec4 s = tap(sand_t, sand_n, q * 2.7), l = tap(rock_t, rock_n, q * 0.83 + 0.4); float k = 1.0 - smoothstep(3.0, 16.0, dist);
		g += vec3(s.g - 0.5, 0.0, s.b - 0.5) * 0.55 * k + vec3(l.g - 0.5, 0.0, l.b - 0.5) * 0.30 * k; c *= mix(1.0, (0.70 + s.r * 0.60) * (0.86 + l.r * 0.28), k * 0.75);
	}
}
void near_grit(vec2 p, float dist, float up, inout vec3 rg, inout float rl) {
	if (dist < 34.0 && up > 0.3) {   // grit and chips on flat rock
		vec2 q = vec2(p.x * 0.60 + p.y * 0.80, p.y * 0.60 - p.x * 0.80); float k = (1.0 - smoothstep(9.0, 34.0, dist)) * up; vec4 f = tap(rock_t, rock_n, q * 0.47 + 0.17), s = tap(sand_t, sand_n, q * 1.9);
		rg += vec3(f.g - 0.5, 0.0, f.b - 0.5) * 1.5 * k + vec3(s.g - 0.5, 0.0, s.b - 0.5) * 0.6 * k; rl = mix(rl, rl * 0.55 + max(f.r, 0.2) * 0.34 + s.r * 0.16, k * 0.85);
	}
}
// ---- the dunes from there to the horizon
// The wind keeps crests sharper than two metres can tell. Near the top the two sides meet at an angle.
void crest(inout vec3 n, float cav, float rk) {
	float st = length(n.xz); n.xz *= mix(1.0, clamp(0.30 / max(st, 0.001), 1.0, 2.1), smoothstep(0.12, 0.55, -cav) * (1.0 - rk)); n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.004));
}
// Bleached bone, ochre, and fields with iron in them. Paler on crests, darker in the hollows and on slip faces.
vec3 sand_tint(vec3 base, vec4 m1, vec4 m2, float cav, float lee) {
	vec3 c = mix(base * vec3(1.02, 0.93, 0.82), base * vec3(1.13, 1.13, 1.12), smoothstep(0.34, 0.66, m1.r)); c = mix(c, base * vec3(1.04, 0.83, 0.65), smoothstep(0.50, 0.76, m1.g) * 0.65);
	return c * mix(0.95, 1.05, m2.g) * mix(1.07, 0.85, smoothstep(-0.6, 1.1, cav)) * mix(vec3(1.0), vec3(0.97, 0.92, 0.86), lee);
}
// The wind never blows quite straight. Sines, because a texture has too few steps to move the ground by many metres.
vec2 wander(vec2 p) { return vec2(9.0 * sin(dot(p, vec2(0.013, 0.021)) + 1.0) + 4.0 * sin(dot(p, vec2(-0.037, 0.022)) + 2.0) + 1.1 * sin(dot(p, vec2(0.071, 0.113))) + 0.45 * sin(dot(p, vec2(-0.26, 0.21))), 7.0 * sin(dot(p, vec2(0.017, -0.011))) + 1.5 * sin(dot(p, vec2(0.083, 0.049)))); }
// One grown pattern in three sizes, bent by the ground. Returns the slope, h: height of the middle size.
vec2 ripples(vec2 q, float dist, float ra, float calm, inout float grain, out float h) {
	vec3 r1 = texture(ripple_t, q / 19.0).rgb; vec2 far = texture(ripple_t, vec2(q.x + q.y * 0.12, q.y - q.x * 0.12) / 170.0 + 0.3).rg; h = r1.z;
	float off = mix(0.55, 1.0, smoothstep(4.0, 12.0, dist)); vec2 s = ((r1.xy - 0.5) * 0.44 * (0.3 + 0.7 * ra) * off + (far - 0.5) * 0.34) * calm; grain *= 1.0 + (r1.z - 0.5) * 0.10 * ra * off;
	if (dist < 90.0) { float k = ra * (1.0 - smoothstep(50.0, 90.0, dist)); vec3 r0 = texture(ripple_t, vec2(q.x - q.y * 0.07, q.y + q.x * 0.07) / 3.4).rgb; s += (r0.xy - 0.5) * 0.85 * k; grain *= 1.0 + (r0.z - 0.5) * 0.24 * k; }
	return WD * s.x + CW * s.y;
}
// Tongues where the slip face last gave way.
void slides(vec2 p, float dist, float lee, float at, inout vec3 g, inout float grain) {
	if (lee < 0.02 || dist > 320.0) { return; }
	vec2 u = vec2(dot(p, CW) * 0.085, dot(p, WD) * 0.010 + at); float a = texture(noise_t, u).g, b = texture(noise_t, u + vec2(0.012, 0.0)).g; float k = lee * (1.0 - smoothstep(120.0, 320.0, dist)); g.xz += CW * (a - b) * 2.2 * k; grain *= 1.0 + (a - 0.5) * 0.28 * k;
}
// Dried mud and gravel where the wind has cleared the floor between dunes. Sand still lies in its cracks.
float bare_ground(vec2 p, vec3 base, float want, inout vec3 g, inout vec3 c, inout float ro) {
	if (want <= 0.01) { return 0.0; }
	vec4 t = tap(pan_t, pan_n, p / 5.6); float k = smoothstep(0.0, 0.35, want * 1.45 - (1.0 - t.a) * 0.9); c = mix(c, base * vec3(0.98, 0.91, 0.82) * (0.34 + t.r * 1.28), k * 0.9); g = g * (1.0 - k) + vec3(t.g - 0.5, 0.0, t.b - 0.5) * 1.4 * k; ro = mix(ro, 0.80, k); return k;
}
// Grains stream downwind in snakes a hand above the ground, thickest over the crests.
void drifting(vec2 p, vec3 base, float dist, float cav, float wob, inout vec3 g, inout vec3 c) {
	if (dist > 260.0) { return; }
	float al = dot(p, WD), ac = dot(p, CW) + (wob - 0.5) * 5.0; float gust = smoothstep(0.35, 0.75, texture(noise_t, vec2(al * 0.004 - TIME * 0.020, ac * 0.006)).r + storm * 0.5); if (gust <= 0.0) { return; }
	float a = texture(noise_t, vec2(al * 0.035 - TIME * 0.21, ac * 0.42)).g, b = texture(noise_t, vec2(al * 0.09 - TIME * 0.47, ac * 1.10 + 0.4)).r; float run = smoothstep(0.52, 0.80, a * 0.62 + b * 0.38) * gust * (0.45 + 0.9 * smoothstep(0.1, -0.5, cav)) * (1.0 - smoothstep(120.0, 260.0, dist)); c = mix(c, base * 1.22, run * (0.42 + storm * 0.4)); g *= 1.0 - run * 0.55;
}
// Drawn out by the wind, lying in the troughs first. The more there is the darker and the closer the streaks. Follows the map smoothly, up and down.
float spice(float rich, vec2 q, vec4 m3, float trough, float grain, inout vec3 c, inout float ro) {
	if (rich < 0.002) { return 0.0; }
	float streak = texture(noise_t, vec2(q.x * 0.009, q.y * 0.085)).r, fine = texture(noise_t, vec2(q.x * 0.045, q.y * 0.36) + 0.5).g; float pat = streak * 0.46 + fine * 0.24 + trough * 0.22 + m3.g * 0.08;
	float k = smoothstep(-0.03, 0.09, pow(max(rich, 0.0), 0.75) * 0.68 - pat), deep = smoothstep(0.00, 0.30, rich * 0.72 - pat); vec3 s = mix(vec3(0.86, 0.56, 0.16), vec3(0.95, 0.70, 0.24), deep);
	c = mix(c, c * vec3(1.15, 1.05, 0.80), smoothstep(0.0, 0.5, rich) * 0.6); c = mix(c, s * (0.82 + 0.36 * m3.r) * grain, k * 0.92); ro = mix(ro, 0.60, k * 0.7); return k;
}
// Single flat grains of manna that catch the sun, see light(). Not on bare ground and grass, where they would flash all over the picture at every step. Larger cells further off, so that they never fall between pixels.
vec4 glitter(vec2 p, float dist, float sp) {
	if (dist > 70.0 || storm > 0.6) { return vec4(0.0); }
	vec2 u = p * (380.0 / exp2(floor(log2(max(dist, 1.0))))); vec3 h = hash3(floor(u)); return vec4(h.xy * 2.0 - 1.0, h.x * h.y * 4.0 - 1.0, step(0.95 - sp * 0.10, h.z) * smoothstep(0.42, 0.15, length(fract(u) - 0.5)) * (1.0 + sp * 3.0) * (1.0 - smoothstep(35.0, 70.0, dist)));
}
// Beds of sandstone. Returns how much of it shows: sand never clings to a wall, it lies on ledges and against the foot as high as the wind has piled it.
float stone(vec2 p, float dist, float rk, float above, vec4 m1, vec4 m2, vec4 m3, vec3 sand, inout vec3 n, inout vec3 g, inout vec3 c, inout float ro) {
	vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z; vec4 top = vec4(0.5); vec2 top2 = vec2(0.5); if (w.y > 0.03) { top = tap(rock_t, rock_n, p * 0.11); top2 = texture(rock_t, p * 0.021 + 0.3).rg; } vec3 rg = vec3(top.g - 0.5, 0.0, top.b - 0.5) * 1.9 * w.y; float rl = mix(max(top.r, 0.24), top2.r, 0.5) * w.y; float rr = top.a * w.y;
	near_grit(p, dist, w.y, rg, rl); rg.xz *= min(1.0, mix(4.0, 0.42, smoothstep(0.80, 0.97, n.y)) / max(length(rg.xz), 0.001));   // no pits in level ground: at a low sun they turn into ink
	if (w.x > 0.03) { vec4 q = tap(cliff_t, cliff_n, wp.zy * vec2(0.055, 0.075)); rl += q.r * w.x; rg += vec3(0.0, q.b - 0.5, q.g - 0.5) * 2.2 * w.x; rr += q.a * w.x; }
	if (w.z > 0.03) { vec4 q = tap(cliff_t, cliff_n, wp.xy * vec2(0.055, 0.075)); rl += q.r * w.z; rg += vec3(q.g - 0.5, q.b - 0.5, 0.0) * 2.2 * w.z; rr += q.a * w.z; }
	if (dist < 160.0 && w.y < 0.5) {   // closer: the same wall again, five times finer
		float k = 1.0 - smoothstep(60.0, 160.0, dist); bool ax = w.x > w.z; vec4 q = tap(cliff_t, cliff_n, (ax ? wp.zy : wp.xy) * vec2(0.29, 0.37)); vec2 s = (q.gb - 0.5) * k * smoothstep(0.0, 0.25, 0.5 - w.y) * 1.5; rl += (q.r - 0.5) * k * 0.8; rg += ax ? vec3(0.0, s.y, s.x) : vec3(s.x, s.y, 0.0);
	}
	float ly = wp.y + (m1.g - 0.5) * 9.0 + (m2.r - 0.5) * 2.2; float band = texture(noise_t, vec2(ly * 0.021, 0.37)).r * 0.6 + texture(noise_t, vec2(ly * 0.11, 0.71)).g * 0.4;
	float seam = smoothstep(0.42, 0.5, abs(fract(ly / 5.5) - 0.5)) * (1.0 - w.y); rg.y -= (smoothstep(0.30, 0.44, fract(ly / 5.5)) - smoothstep(0.88, 0.99, fract(ly / 5.5))) * 0.35 * (1.0 - w.y);   // undercut beds
	if (dist < 700.0) { vec4 bx = vec4(0.5), bz = bx; if (w.x > 0.03) { bx = tap(cliff_t, cliff_n, wp.zy * 0.017 + 0.2); } if (w.z > 0.03) { bz = tap(cliff_t, cliff_n, wp.xy * 0.017 + 0.2); } rg += (vec3(0.0, bx.b - 0.5, bx.g - 0.5) * w.x + vec3(bz.g - 0.5, bz.b - 0.5, 0.0) * w.z) * 2.0; rl = mix(rl, bx.r * w.x + bz.r * w.z + rl * w.y, 0.35); }
	vec3 rc = mix(vec3(0.46, 0.21, 0.27), vec3(0.74, 0.46, 0.33), smoothstep(0.32, 0.66, band)); rc = mix(rc, vec3(0.70, 0.52, 0.44), w.y * 0.75); rc *= 0.72 + rl * 0.45; rg *= 0.5; rc *= 1.0 - seam * 0.30; rc = mix(rc, c * (0.52 + rl * 0.55), smoothstep(0.80, 0.97, n.y) * 0.62);   // dust lies on every flat stone
	float steep = smoothstep(0.80, 0.66, n.y) * smoothstep(0.02, 0.14, rk), k = max(smoothstep(0.30, 0.62, rk + (rl - 0.5) * 0.7), steep); float drift = smoothstep(0.42, 0.72, m2.r * 0.6 + m3.g * 0.4 - (rl - 0.5) * 0.9 + (n.y - 0.95) * 3.0); k *= 1.0 - drift * 0.80 * smoothstep(0.86, 0.96, n.y) * (1.0 - smoothstep(26.0, 60.0, wp.y) * 0.75);
	float over = above - (0.15 + 0.5 * smoothstep(0.40, 0.75, m1.b)) + (rl - 0.5) * 0.9; k *= mix(1.0, smoothstep(-0.5, 0.5, over), steep); float hug = mix(1.0, smoothstep(-0.6, 2.4, over) * 0.40 + 0.60, k * steep);   // shade where wall meets sand
	n = normalize(mix(vec3(n.x * 0.55, max(n.y, 0.62), n.z * 0.55), n, max(k, 1.0 - steep))); c = mix(mix(c, sand, steep), rc, k) * hug; g = mix(g * (1.0 - steep), rg, k); ro = mix(ro, clamp(rr * 1.2, 0.55, 1.0), k); return k;
}
// First and last sun of every spot, for all that lies beyond the shadow map. y: how much sky it sees.
vec2 sun_on(vec2 p, float dist) {
	vec2 su = texture(sunlit_t, p / 2048.0 + 0.5).rg; float l = day < 0.0 ? 1.0 : smoothstep(su.x - 0.010, su.x + 0.012, day) * (1.0 - smoothstep(su.y - 0.012, su.y + 0.010, day)); return vec2(mix(1.0, l, smoothstep(0.55, 0.92, dist / max(shadow_far, 0.01))), smoothstep(0.25, 0.85, su.y - su.x));
}
// Dust that hangs low: it fills the hollows between far dunes and drowns the feet of the mountains, their tops stand clear.
float low_dust(float eye_y, float dist) {
	float a = exp(-max(wp.y - 2.0, 0.0) / 16.0), b = exp(-max(eye_y - 2.0, 0.0) / 16.0), dy = (max(eye_y, 2.0) - max(wp.y, 2.0)) / 16.0; float low = abs(dy) < 0.02 ? a : (a - b) / dy; return (1.0 - exp(-max(dist - 60.0, 0.0) * 0.00045 * max(low, 0.0))) * (1.0 - storm);
}

// How much of the garden is left here. 1 is Eden, 0 is ash.
float garden(vec2 p, float n) { float l = textureLod(life_t, p / 2048.0 + 0.5, 0.0).r; return smoothstep(0.16, 0.60, l + (n - 0.5) * 2.4 * l * (1.0 - l)); }
// Grass, moss and fallen petals. Far away only its tones are left.
void meadow(float gd, vec2 p, float dist, float cav, vec4 m1, vec4 m2, vec4 m3, float walked, inout vec3 g, inout vec3 c, inout float ro) {
	if (gd <= 0.0) { return; }
	vec3 a = texture(grass_c, p / 2.6).rgb, b = texture(moss_c, p / 7.3 + 0.2).rgb, far_c = texture(grass_c, p / 23.0).rgb; float l = dot(mix(mix(a, b, smoothstep(0.45, 0.6, m2.b)), far_c, 0.35), vec3(0.3, 0.6, 0.1)); float up = smoothstep(0.35, -0.25, cav);
	vec3 dark = vec3(0.034, 0.140, 0.074), mid = vec3(0.058, 0.205, 0.082), lit_c = vec3(0.165, 0.285, 0.092); float t = clamp(l * 2.6 * (0.6 + m2.r * 0.8) + (m1.g - 0.5) * 0.7 + up * 0.15, 0.0, 1.0); vec3 k = mix(mix(dark, mid, smoothstep(0.0, 0.5, t)), lit_c, smoothstep(0.5, 1.0, t));
	vec4 year = year_at(p.x); if (seasonal(year)) { k = green_year(k / 0.55, year, t * 0.55, m2.r * 0.6 + m3.g * 0.4) * 0.55; }
	k *= 0.78 - walked * 0.20;
	float edge = smoothstep(0.02, 0.22, gd - (m3.g - 0.3) * 0.5), burnt = smoothstep(0.75, 0.30, gd); k = mix(k, vec3(0.78, 0.66, 0.34), burnt * 0.85); c = mix(c, k, edge); vec2 gn = (texture(grass_n, p / 2.6).rg - 0.5) * 2.0 * smoothstep(60.0, 10.0, dist); g = mix(g, vec3(gn.x, 0.0, gn.y) * 0.22, edge); ro = mix(ro, 0.88, edge);
	
}
// The net of light on the bed of a lake, only for who is down there. The deeper the fainter.
float net(vec2 p, float dist) {
	float a = texture(noise_t, p * 0.085 + TIME * vec2(0.013, 0.009)).r - texture(noise_t, p * 0.097 - TIME * vec2(0.010, 0.014) + 0.37).r, b = texture(noise_t, p * 0.21 + TIME * vec2(-0.021, 0.016)).g - texture(noise_t, p * 0.19 + TIME * vec2(0.018, 0.011) + 0.71).g;
	return (smoothstep(0.055, 0.010, abs(a)) * 0.8 + smoothstep(0.050, 0.008, abs(b)) * 0.45) * exp(-max(sunk.y - wp.y, 0.0) * 0.16) * smoothstep(0.0, 0.5, sunk.y - wp.y) * smoothstep(22.0, 8.0, dist);
}
void fragment() {
	vec2 p = wp.xz; float dist = length(CAMERA_POSITION_WORLD - wp), rk = COLOR.r; vec4 gr = texture(ground_t, (p + 1.0) / 2048.0 + 0.5); vec3 n = vec3(gr.x, 0.0, gr.y); float cav = gr.z; crest(n, cav, rk); vec3 side = n;
	vec4 m1 = texture(noise_t, p * 0.0017), m2 = texture(noise_t, p * 0.013), m3 = texture(noise_t, p * 0.11); float lee = smoothstep(0.26, 0.46, dot(n.xz, WD));   // slip face
	vec3 base = sand_color.rgb, c = sand_tint(base, m1, m2, cav, lee), g = vec3(0.0); float ro = 0.94, grain = 1.0;
	// ---- who walked here
	float disturbed = tiled(track_t, clamp(p / 2048.0 + 0.5, 0.0, 1.0), 8.0, 128.0); float def = 0.0; vec2 dg = vec2(0.0);
	if (detail_on) {
		vec2 q = (p - deform_win.xy) / deform_win.z; float e = min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y)); float winf = smoothstep(0.0, 0.06, e);
		if (winf > 0.0) { float t = deform_win.w; def = deform(p); float hx = deform(p + vec2(t, 0.0)), hz = deform(p + vec2(0.0, t)), lx = deform(p - vec2(t, 0.0)), lz = deform(p - vec2(0.0, t)); dg = vec2(hx - lx, hz - lz) / (2.0 * t) * winf; def *= winf; }
	}
	if (wave_n > 0) { disturbed += smoothstep(0.05, 0.8, swell(p)); }
	disturbed = clamp(disturbed + smoothstep(0.012, 0.07, abs(def)), 0.0, 1.0);
	// ---- ripples, slides, bare ground
	float ra = ripple_k * (1.0 - disturbed * 0.95) * (1.0 - lee) * mix(0.35, 1.0, smoothstep(0.32, 0.62, m2.b)), trough = 0.5; vec2 q = vec2(dot(p, WD), dot(p, CW)) + wander(p);
	g.xz += ripples(q, dist, ra, 1.0 - lee, grain, trough); if (dist < 9.0) { g.xz += near_ripples(q, ra * (1.0 - smoothstep(3.0, 9.0, dist)), grain); }
	slides(p, dist, lee, m1.b, g, grain);
	// machinery rumble: fine standing waves around whatever is shaking
	float rd = distance(wp, rumble.xyz); if (rumble.w > 0.0 && rd < 26.0) { float a = rumble.w * (1.0 - rd / 26.0) * 0.55; vec2 dir = normalize(p - rumble.xz + 0.001); float wv = sin(rd * 16.0 - TIME * 34.0) * sin(rd * 9.0 + TIME * 21.0); g.xz += dir * wv * a; }
	float rich = texture(spice_t, (p + (m2.rg - 0.5) * 18.0) / 2048.0 + 0.5).r;
	float bare = smoothstep(0.10, 0.55, -gr.w + (m2.r - 0.5) * 0.35) * (1.0 - rk) * (1.0 - disturbed * 0.6) * (1.0 - smoothstep(0.0, 0.15, rich)), pan = bare_ground(p, base, bare, g, c, ro); c *= mix(grain, 1.0, pan); near_grains(p, dist, g, c);
	if (wave_n > 0) {   // churned, sliding sand on the swell
		float h = swell(p); if (h > 0.02) { g.xz -= vec2(swell(p + vec2(0.7, 0.0)) - h, swell(p + vec2(0.0, 0.7)) - h) / 0.7; float k = smoothstep(0.1, 1.6, h); g.xz += (m3.rg - 0.5) * 1.3 * k + (texture(noise_t, p * 0.35 + vec2(0.0, TIME * 0.05)).rg - 0.5) * 0.8 * k; c *= 1.0 - k * 0.10 * m3.b; }
	}
	float gd = garden(p, m1.r * 0.45 + m2.g * 0.55); if (gd < 0.9) { drifting(p, base, dist, cav, m2.r, g, c); } meadow(gd, p, dist, cav, m1, m2, m3, disturbed, g, c, ro);
	c *= mix(vec3(1.0), mix(vec3(0.66, 0.47, 0.25), vec3(0.80, 0.62, 0.34), m2.g), smoothstep(0.55, 0.10, gd));   // what is left when all is taken: dry clay
	// ---- footprints and tracks
	g.xz -= dg * 1.5; c *= 1.0 - clamp(-def * 3.6, 0.0, 0.48); c *= 1.0 + clamp(def * 1.6, 0.0, 0.16);
	vec3 turf = c; float tr = ro; float sp = spice(rich * smoothstep(0.15, 0.85, gd), q, m3, trough, grain, c, ro); glint = glitter(p, dist, sp); glint.w *= sp * 0.4 * (1.0 - pan);
	if (gd > 0.0) { float dew = smoothstep(0.57, 0.62, texture(noise_t, p * 0.055).r * 0.62 + texture(noise_t, p * 0.42).g * 0.42); c = mix(c, turf, gd * (1.0 - dew)); ro = mix(ro, tr, gd * (1.0 - dew)); }   // manna lies in the grass like dew
	if (rk > 0.01) { glint.w *= 1.0 - stone(p, dist, rk, max(gr.w, 0.0) * 16.0, m1, m2, m3, base, n, g, c, ro); }
	if (rk > 0.01 && gd > 0.0) { float ivy = smoothstep(0.55, 0.85, n.y + (m2.g - 0.5) * 0.7) * 0.75 + smoothstep(0.60, 0.72, m2.r * 0.6 + m3.b * 0.4) * 0.5; vec3 mo = texture(moss_c, p / 5.0).rgb; vec3 leaf_ = mix(vec3(0.10, 0.34, 0.20), vec3(0.34, 0.56, 0.24), dot(mo, vec3(1.6))); vec4 now = year_at(p.x); if (seasonal(now)) { leaf_ = green_year(leaf_, now, 0.35, m3.g); }
		c = mix(c, leaf_, clamp(ivy, 0.0, 0.9) * gd * smoothstep(0.1, 0.5, rk));
		c = mix(c, turf, smoothstep(0.86, 0.96, n.y) * gd * 0.94); }   // on top of a flat stone it is the same meadow
	// ---- snow: on all that is flat enough to hold it, torn into patches, thin where people walk and where manna lies
	float winter = year_at(p.x).w;
	if (winter > 0.0) {
		float lie = m2.r * 0.45 + m3.g * 0.30 + texture(noise_t, p * 0.47).r * 0.25, flat_ = rk > 0.01 ? normalize(n + g).y : n.y;
		float cover = smoothstep(0.36, 0.43, lie + (winter - 1.0) * 0.8 + 0.02 - (1.0 - gd) * 0.035 - disturbed * 0.12) * smoothstep(rk > 0.01 ? 0.66 : 0.45, rk > 0.01 ? 0.86 : 0.75, flat_ + (m3.g - 0.5) * 0.25) * smoothstep(snow_level, snow_level + 0.35, wp.y + (m3.g - 0.5) * 0.3);
		cover *= (1.0 - 0.92 * sp) * (1.0 - 0.45 * disturbed) * mix(0.88, 1.0, gd) * winter;
		vec3 snow = mix(SNOW, SNOW_SHADE, clamp(smoothstep(-0.1, 0.9, cav) * 0.45 + smoothstep(0.55, 0.30, m2.g) * 0.35 + smoothstep(0.50, 0.38, lie) * 0.4, 0.0, 1.0)); snow = mix(snow, vec3(0.86, 0.72, 0.80), smoothstep(0.55, 0.75, m1.g) * 0.35);
		snow *= mix(vec3(1.0), vec3(0.40, 0.52, 0.80), clamp(-def * 3.6, 0.0, 0.8)) * (1.0 + clamp(def * 1.6, 0.0, 0.1));   // a print in it is blue
		c = mix(c, snow, cover); g = mix(g, g * 0.30 - vec3(dg.x, 0.0, dg.y) * 1.1, cover); ro = mix(ro, 0.93, cover); glint.w *= 1.0 - cover * (1.0 - sp);
	}
	// ---- light and air
	vec2 su = sun_on(p, dist); lit = su.x; c = mix(c, sand_color.rgb, storm * 0.25); float dust = low_dust(CAMERA_POSITION_WORLD.y, dist); glint.w *= 1.0 - dust;
	if (strokes > 0.0) { vec3 rise; c = painted(c, wp, dFdx(wp), dFdy(wp), side, dist / abs(PROJECTION_MATRIX[1][1]), 0.7, rise); g += rise * (1.0 - smoothstep(60.0, 260.0, dist)); }
	if (sunk.x > 0.0) { c *= 1.0 + net(p, dist) * sunk.x * sunk.z; }
	vec3 wn = normalize(n + g); ALBEDO = c * (1.0 - dust); EMISSION = haze.rgb * vec3(1.0, 0.94, 0.86) * dust; ROUGHNESS = gd > 0.5 && rk < 0.35 ? 1.0 : min(ro, 0.93); SPECULAR = 0.25 * (1.0 - dust); NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz); AO = (1.0 - smoothstep(-0.2, 1.6, cav) * 0.35) * mix(0.55, 1.0, su.y);
}
void light() {
	float sh = LIGHT_IS_DIRECTIONAL ? lit : 1.0; vec3 l = LIGHT_COLOR * ATTENUATION * sh; float nl = dot(NORMAL, LIGHT), f = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	DIFFUSE_LIGHT += l * (max(nl, 0.0) / PI);
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW); SPECULAR_LIGHT += l * SPECULAR_AMOUNT * nl * f * f * f * pow(max(dot(NORMAL, h), 0.0), 9.0) * (1.0 - ROUGHNESS * 0.7) * 0.35;   // grains shine against the light
		if (glint.w > 0.0) { SPECULAR_LIGHT += l * glint.w * pow(max(dot(h, normalize(NORMAL + glint.xyz * 0.55)), 0.0), 90.0) * 2.2; }
	}
}
