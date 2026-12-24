shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The desert. Mesh gives the big dunes; ripples, footprints, spice, glitter and rock are all per pixel.
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spice_t : filter_linear, repeat_disable;
uniform sampler2DArray deform_t : filter_linear, repeat_disable;   // tiles of 192 texels, each with a border of its neighbours
uniform sampler2DArray track_t : filter_linear, repeat_disable;   // long lived coarse disturbance (whole world)
uniform vec4 deform_win;          // origin xz, size, texel
uniform float deform_side = 8.0;  // tiles per side
uniform float deform_range = 0.6;
uniform float ripple_k = 1.0;
uniform bool detail_on = true;
global uniform vec4 sand_color;
global uniform float storm;
global uniform vec4 rumble;       // world xyz + strength: machinery shaking loose sand near it
varying vec3 wp; varying vec3 wn0;

uniform int wave_n = 0;
uniform vec4 wave[4];             // worms under the sand: xz, yaw, strength. The ground itself swells over them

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
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn0 = NORMAL;
	if (wave_n > 0) { float h = swell(wp.xz) * (1.0 - COLOR.r); VERTEX.y += h; wp.y += h; }
}

vec4 tap(sampler2D a, sampler2D b, vec2 u) { vec2 q = texture(a, u).rg; return vec4(q.x, texture(b, u).rg, q.y); }   // brightness, slope, roughness
float hash2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float tiled(sampler2DArray t, vec2 uv, float side, float n) { vec2 g = uv * side, c = min(floor(g), side - 1.0); return textureLod(t, vec3(((g - c) * n + 1.0) / (n + 2.0), c.y * side + c.x), 0.0).r; }
float deform(vec2 p) { return (tiled(deform_t, fract(p / deform_win.z), deform_side, 192.0) * 255.0 - 128.0) / 127.0 * deform_range; }

void fragment() {
	vec2 p = wp.xz; float dist = length(CAMERA_POSITION_WORLD - wp); vec3 n = normalize(wn0); float slope = 1.0 - n.y;
	vec4 m1 = texture(noise_t, p * 0.0017), m2 = texture(noise_t, p * 0.013), m3 = texture(noise_t, p * 0.11);
	// ---- sand colour: pale, slightly rose, darker in the hollows
	vec3 base = sand_color.rgb; vec3 c = mix(base * vec3(0.90, 0.84, 0.77), base * vec3(1.06, 1.05, 1.04), m1.r); c *= mix(0.93, 1.07, m2.g); c *= mix(1.10, 0.80, smoothstep(0.42, 0.75, COLOR.g));
	vec3 g = vec3(0.0); float ro = 0.94, grain = 1.0;
	// ---- wind ripples: three wavelengths, bent by noise, gone on slip faces
	float disturbed = tiled(track_t, clamp(p / 2048.0 + 0.5, 0.0, 1.0), 8.0, 128.0); float def = 0.0; vec2 dg = vec2(0.0); float winf = 0.0;
	if (detail_on) {
		vec2 q = (p - deform_win.xy) / deform_win.z; float e = min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y)); winf = smoothstep(0.0, 0.06, e);
		if (winf > 0.0) { float t = deform_win.w; def = deform(p); float hx = deform(p + vec2(t, 0.0)), hz = deform(p + vec2(0.0, t)), lx = deform(p - vec2(t, 0.0)), lz = deform(p - vec2(0.0, t)); dg = vec2(hx - lx, hz - lz) / (2.0 * t) * winf; def *= winf; }
	}
	if (wave_n > 0) { disturbed += smoothstep(0.05, 0.8, swell(p)); }
	disturbed = clamp(disturbed + smoothstep(0.012, 0.07, abs(def)), 0.0, 1.0);
	float ra = ripple_k * (1.0 - disturbed * 0.95) * (1.0 - smoothstep(0.10, 0.26, slope) * 0.85) * mix(0.15, 1.0, smoothstep(0.30, 0.70, m2.b));
	vec2 wd = vec2(0.86, 0.51); float bend = (m2.r - 0.5) * 9.0 + (m3.r - 0.5) * 1.1;
	for (int i = 0; i < 3; i++) {
		float wl = i == 0 ? 1.9 : (i == 1 ? 0.46 : 0.15); float u = (dot(p, wd) + bend * (i == 0 ? 1.6 : (i == 1 ? 0.55 : 0.16))) / wl; float fd = 1.0 - smoothstep(0.12, 0.42, fwidth(u)); if (fd <= 0.0) { continue; }
		u += sin(u * TAU) * 0.075; float s = sin(u * TAU), co = cos(u * TAU); float k = (i == 0 ? 0.055 : (i == 1 ? 0.20 : 0.16)) * ra * fd; float sl = co * (1.0 - 0.35 * s); g.xz -= wd * sl * k; grain *= 1.0 + s * k * 0.30;
	}
	// machinery rumble: fine standing waves around whatever is shaking
	float rd = distance(wp, rumble.xyz); if (rumble.w > 0.0 && rd < 26.0) { float a = rumble.w * (1.0 - rd / 26.0) * 0.55; vec2 dir = normalize(p - rumble.xz + 0.001); float wv = sin(rd * 16.0 - TIME * 34.0) * sin(rd * 9.0 + TIME * 21.0); g.xz += dir * wv * a; }
	// grains underfoot, crust and small slides further off
	if (dist < 60.0) { vec4 s = tap(sand_t, sand_n, p * 0.55); float k = 1.0 - smoothstep(20.0, 60.0, dist); g.x += (s.g - 0.5) * 0.9 * k; g.z += (s.b - 0.5) * 0.9 * k; grain *= mix(1.0, 0.28 + s.r * 1.44, k); }
	if (dist < 240.0) { vec4 s = tap(sand_t, sand_n, vec2(dot(p, vec2(0.80, 0.60)), dot(p, vec2(-0.60, 0.80))) * 0.117); float k = (1.0 - smoothstep(80.0, 240.0, dist)) * (0.45 + 0.55 * m2.b); vec2 q = (s.gb - 0.5) * k * 0.9; g.xz += vec2(0.80, 0.60) * q.x + vec2(-0.60, 0.80) * q.y; grain *= 1.0 + (s.r - 0.5) * 1.1 * k; }
	c *= grain;
	if (wave_n > 0) {   // churned, sliding sand on the swell
		float h = swell(p); if (h > 0.02) { g.xz -= vec2(swell(p + vec2(0.7, 0.0)) - h, swell(p + vec2(0.0, 0.7)) - h) / 0.7; float k = smoothstep(0.1, 1.6, h); g.xz += (m3.rg - 0.5) * 1.3 * k + (texture(noise_t, p * 0.35 + vec2(0.0, TIME * 0.05)).rg - 0.5) * 0.8 * k; c *= 1.0 - k * 0.10 * m3.b; }
	}
	// ---- sand on the move: grains stream downwind in snakes a hand above the ground, thickest over the crests
	if (dist < 260.0) {
		vec2 cw = vec2(-wd.y, wd.x); float al = dot(p, wd), ac = dot(p, cw) + (m2.r - 0.5) * 5.0; float gust = smoothstep(0.35, 0.75, texture(noise_t, vec2(al * 0.004 - TIME * 0.020, ac * 0.006)).r + storm * 0.5);
		float a = texture(noise_t, vec2(al * 0.035 - TIME * 0.21, ac * 0.42)).g, b = texture(noise_t, vec2(al * 0.09 - TIME * 0.47, ac * 1.10 + 0.4)).r; float run = smoothstep(0.52, 0.80, a * 0.62 + b * 0.38) * gust * (0.45 + 0.9 * smoothstep(0.52, 0.30, COLOR.g)) * (1.0 - smoothstep(120.0, 260.0, dist));
		c = mix(c, base * 1.22, run * (0.42 + storm * 0.4)); g *= 1.0 - run * 0.55;
	}
	// ---- footprints and tracks
	g.xz -= dg * 1.5; c *= 1.0 - clamp(-def * 3.6, 0.0, 0.48); c *= 1.0 + clamp(def * 1.6, 0.0, 0.16);
	// ---- spice
	float rich = texture(spice_t, p / 2048.0 + 0.5).r; float sp = 0.0;
	if (rich > 0.002) {
		float brk = m2.b * 0.45 + m3.g * 0.35 + texture(noise_t, p * 0.9).a * 0.20; float streak = texture(noise_t, vec2(dot(p, wd) * 0.02, dot(p, vec2(-0.51, 0.86)) * 0.16)).r;
		sp = smoothstep(0.0, 0.26, pow(rich, 0.6) * 1.10 - mix(brk, streak, 0.6) * 1.12); vec3 spice = mix(vec3(0.36, 0.105, 0.022), vec3(0.62, 0.23, 0.055), m3.b); c = mix(c, spice * (0.75 + 0.5 * m3.r) * grain, sp * 0.88); ro = mix(ro, 0.62, sp * 0.7);
	}
	// ---- glitter
	if (dist < 45.0 && storm < 0.6) { vec2 cell = floor(p * 95.0); float h = hash2(cell); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float sparkle = smoothstep(0.988, 1.0, h) * pow(max(0.0, sin(h * 911.0 + dot(v, vec3(31.0, 17.0, 23.0)))), 14.0); EMISSION = mix(vec3(1.0, 0.85, 0.65), vec3(1.0, 0.38, 0.10), sp) * sparkle * (0.22 + sp * 1.6) * (1.0 - smoothstep(12.0, 45.0, dist)); }
	// ---- rock
	float rk = COLOR.r;
	if (rk > 0.01) {
		vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z; vec4 top = tap(rock_t, rock_n, p * 0.11); vec2 top2 = texture(rock_t, p * 0.021 + 0.3).rg; vec3 rg = vec3(top.g - 0.5, 0.0, top.b - 0.5) * 1.9 * w.y; float rl = mix(top.r, top2.r, 0.5) * w.y; float rr = top.a * w.y;
		if (w.x > 0.03) { vec4 q = tap(cliff_t, cliff_n, wp.zy * vec2(0.055, 0.075)); rl += q.r * w.x; rg += vec3(0.0, q.b - 0.5, q.g - 0.5) * 2.2 * w.x; rr += q.a * w.x; }
		if (w.z > 0.03) { vec4 q = tap(cliff_t, cliff_n, wp.xy * vec2(0.055, 0.075)); rl += q.r * w.z; rg += vec3(q.g - 0.5, q.b - 0.5, 0.0) * 2.2 * w.z; rr += q.a * w.z; }
		if (dist < 160.0) {   // closer: the same stone again, five times finer
			float k = 1.0 - smoothstep(60.0, 160.0, dist); bool ax = w.x > w.z; vec2 u = w.y > 0.5 ? p * 0.53 : (ax ? wp.zy : wp.xy) * vec2(0.29, 0.37); vec4 q = w.y > 0.5 ? tap(rock_t, rock_n, u) : tap(cliff_t, cliff_n, u); vec2 s = (q.gb - 0.5) * k * smoothstep(0.0, 0.25, abs(w.y - 0.5)) * 1.5;
			rl += (q.r - 0.5) * k * 0.8; rg += w.y > 0.5 ? vec3(s.x, 0.0, s.y) : (ax ? vec3(0.0, s.y, s.x) : vec3(s.x, s.y, 0.0));
		}
		float ly = wp.y + (m1.g - 0.5) * 9.0 + (m2.r - 0.5) * 2.2; float band = texture(noise_t, vec2(ly * 0.021, 0.37)).r * 0.6 + texture(noise_t, vec2(ly * 0.11, 0.71)).g * 0.4;
		float seam = smoothstep(0.42, 0.5, abs(fract(ly / 5.5) - 0.5)) * (1.0 - w.y); rg.y -= (smoothstep(0.30, 0.44, fract(ly / 5.5)) - smoothstep(0.88, 0.99, fract(ly / 5.5))) * 0.35 * (1.0 - w.y);   // undercut beds
		if (dist < 700.0) { vec4 bx = tap(cliff_t, cliff_n, wp.zy * 0.017 + 0.2), bz = tap(cliff_t, cliff_n, wp.xy * 0.017 + 0.2); rg += (vec3(0.0, bx.b - 0.5, bx.g - 0.5) * w.x + vec3(bz.g - 0.5, bz.b - 0.5, 0.0) * w.z) * 2.0; rl = mix(rl, bx.r * w.x + bz.r * w.z + rl * w.y, 0.35); } vec3 rc = mix(vec3(0.085, 0.052, 0.036), vec3(0.265, 0.150, 0.085), smoothstep(0.32, 0.66, band)); rc = mix(rc, vec3(0.195, 0.128, 0.084), w.y * 0.75); rc *= 0.28 + rl * 1.45; rc *= 1.0 - seam * 0.45;
		float k = smoothstep(0.30, 0.62, rk + (rl - 0.5) * 0.7); float drift = smoothstep(0.42, 0.72, m2.r * 0.6 + m3.g * 0.4 - (rl - 0.5) * 0.9 + (n.y - 0.95) * 3.0); k *= 1.0 - drift * 0.80 * smoothstep(0.86, 0.96, n.y) * (1.0 - smoothstep(26.0, 60.0, wp.y) * 0.75);
		c = mix(c, rc, k); g = mix(g, rg, k); ro = mix(ro, clamp(rr * 1.2, 0.55, 1.0), k); EMISSION *= 1.0 - k; sp *= 1.0 - k;
	}
	c = mix(c, sand_color.rgb, storm * 0.25);
	vec3 wn = normalize(n + g); ALBEDO = c; ROUGHNESS = ro; SPECULAR = 0.28; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	AO = 1.0 - smoothstep(0.5, 0.9, COLOR.g) * 0.35;
}
