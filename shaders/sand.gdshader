shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The desert. Mesh gives the big dunes; ripples, footprints, spice, glitter and rock are all per pixel.
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : filter_linear_mipmap_anisotropic, repeat_enable;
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

float hash2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float tiled(sampler2DArray t, vec2 uv, float side, float n) { vec2 g = uv * side, c = min(floor(g), side - 1.0); return textureLod(t, vec3(((g - c) * n + 1.0) / (n + 2.0), c.y * side + c.x), 0.0).r; }
float deform(vec2 p) { return (tiled(deform_t, fract(p / deform_win.z), deform_side, 192.0) * 255.0 - 128.0) / 127.0 * deform_range; }

void fragment() {
	vec2 p = wp.xz; float dist = length(CAMERA_POSITION_WORLD - wp); vec3 n = normalize(wn0); float slope = 1.0 - n.y;
	vec4 m1 = texture(noise_t, p * 0.0017), m2 = texture(noise_t, p * 0.013), m3 = texture(noise_t, p * 0.11);
	// ---- sand colour: pale, slightly rose, darker in the hollows
	vec3 base = sand_color.rgb; vec3 c = mix(base * vec3(0.90, 0.84, 0.77), base * vec3(1.06, 1.05, 1.04), m1.r); c *= mix(0.93, 1.07, m2.g); c *= mix(1.10, 0.80, smoothstep(0.42, 0.75, COLOR.g));
	vec3 g = vec3(0.0); float ro = 0.94;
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
		float s = sin(u * TAU), co = cos(u * TAU); float k = (i == 0 ? 0.055 : (i == 1 ? 0.20 : 0.16)) * ra * fd; float sl = co * (1.0 - 0.35 * s); g.xz -= wd * sl * k; c *= 1.0 + s * k * 0.16;
	}
	// machinery rumble: fine standing waves around whatever is shaking
	float rd = distance(wp, rumble.xyz); if (rumble.w > 0.0 && rd < 26.0) { float a = rumble.w * (1.0 - rd / 26.0) * 0.55; vec2 dir = normalize(p - rumble.xz + 0.001); float wv = sin(rd * 16.0 - TIME * 34.0) * sin(rd * 9.0 + TIME * 21.0); g.xz += dir * wv * a; }
	if (dist < 60.0) { vec4 s = texture(sand_t, p * 0.55); float k = 1.0 - smoothstep(20.0, 60.0, dist); g.x += (s.g - 0.5) * 0.35 * k; g.z += (s.b - 0.5) * 0.35 * k; c *= mix(1.0, 0.72 + s.r * 0.56, k * 0.8); }
	if (wave_n > 0) {   // churned, sliding sand on the swell
		float h = swell(p); if (h > 0.02) { g.xz -= vec2(swell(p + vec2(0.7, 0.0)) - h, swell(p + vec2(0.0, 0.7)) - h) / 0.7; float k = smoothstep(0.1, 1.6, h); g.xz += (m3.rg - 0.5) * 1.3 * k + (texture(noise_t, p * 0.35 + vec2(0.0, TIME * 0.05)).rg - 0.5) * 0.8 * k; c *= 1.0 - k * 0.10 * m3.b; }
	}
	// ---- footprints and tracks
	g.xz -= dg * 1.5; c *= 1.0 - clamp(-def * 3.6, 0.0, 0.48); c *= 1.0 + clamp(def * 1.6, 0.0, 0.16);
	// ---- spice
	float rich = texture(spice_t, p / 2048.0 + 0.5).r; float sp = 0.0;
	if (rich > 0.002) {
		float brk = m2.b * 0.45 + m3.g * 0.35 + texture(noise_t, p * 0.9).a * 0.20; float streak = texture(noise_t, vec2(dot(p, wd) * 0.02, dot(p, vec2(-0.51, 0.86)) * 0.16)).r;
		sp = smoothstep(0.0, 0.26, pow(rich, 0.6) * 1.10 - mix(brk, streak, 0.6) * 1.12); vec3 spice = mix(vec3(0.36, 0.105, 0.022), vec3(0.62, 0.23, 0.055), m3.b); c = mix(c, spice * (0.75 + 0.5 * m3.r), sp * 0.88); ro = mix(ro, 0.62, sp * 0.7);
	}
	// ---- glitter
	if (dist < 45.0 && storm < 0.6) { vec2 cell = floor(p * 95.0); float h = hash2(cell); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float sparkle = smoothstep(0.988, 1.0, h) * pow(max(0.0, sin(h * 911.0 + dot(v, vec3(31.0, 17.0, 23.0)))), 14.0); EMISSION = mix(vec3(1.0, 0.85, 0.65), vec3(1.0, 0.38, 0.10), sp) * sparkle * (0.22 + sp * 1.6) * (1.0 - smoothstep(12.0, 45.0, dist)); }
	// ---- rock
	float rk = COLOR.r;
	if (rk > 0.01) {
		vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z; vec4 top = texture(rock_t, p * 0.11); vec4 top2 = texture(rock_t, p * 0.021 + 0.3); vec3 rg = vec3(top.g - 0.5, 0.0, top.b - 0.5) * 1.5 * w.y; float rl = mix(top.r, top2.r, 0.5) * w.y; float rr = top.a * w.y;
		if (w.x > 0.03) { vec4 q = texture(cliff_t, wp.zy * vec2(0.055, 0.075)); rl += q.r * w.x; rg += vec3(0.0, q.b - 0.5, q.g - 0.5) * 2.2 * w.x; rr += q.a * w.x; }
		if (w.z > 0.03) { vec4 q = texture(cliff_t, wp.xy * vec2(0.055, 0.075)); rl += q.r * w.z; rg += vec3(q.g - 0.5, q.b - 0.5, 0.0) * 2.2 * w.z; rr += q.a * w.z; }
		float band = texture(noise_t, vec2(wp.y * 0.021 + m1.g * 0.25, 0.37)).r; vec3 rc = mix(vec3(0.115, 0.068, 0.044), vec3(0.27, 0.165, 0.10), band); rc = mix(rc, vec3(0.215, 0.145, 0.098), w.y * 0.75); rc *= 0.35 + rl * 1.35;
		float k = smoothstep(0.30, 0.62, rk + (rl - 0.5) * 0.7); float drift = smoothstep(0.42, 0.72, m2.r * 0.6 + m3.g * 0.4 - (rl - 0.5) * 0.9 + (n.y - 0.93) * 3.0); k *= 1.0 - drift * 0.88 * smoothstep(0.78, 0.92, n.y);
		c = mix(c, rc, k); g = mix(g, rg, k); ro = mix(ro, clamp(rr * 1.2, 0.55, 1.0), k); EMISSION *= 1.0 - k; sp *= 1.0 - k;
	}
	c = mix(c, sand_color.rgb, storm * 0.25);
	vec3 wn = normalize(n + g); ALBEDO = c; ROUGHNESS = ro; SPECULAR = 0.28; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	AO = 1.0 - smoothstep(0.5, 0.9, COLOR.g) * 0.35;
}
