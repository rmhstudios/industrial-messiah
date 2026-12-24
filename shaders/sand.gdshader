shader_type spatial;
render_mode cull_back;
// The desert. The mesh gives the big dunes; ripples, prints, bare ground, spice, glitter and rock are all per pixel.
// What the light does with it is at the end: beyond the reach of the shadow map every spot knows when the sun leaves it.
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple_t : filter_linear_mipmap_anisotropic, repeat_enable;   // slope along and across the wind, height
uniform sampler2D pan_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_t : filter_linear_mipmap_anisotropic, repeat_disable;  // normal x z, hollow, rock above the sand at its foot. NativeTerrain.ground
uniform sampler2D sunlit_t : filter_linear, repeat_disable;       // first and last sun
uniform sampler2D spice_t : filter_linear, repeat_disable;
uniform sampler2DArray deform_t : filter_linear, repeat_disable;   // tiles of 192 texels, each with a border of its neighbours
uniform sampler2DArray track_t : filter_linear, repeat_disable;   // long lived coarse disturbance (whole world)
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

void fragment() {
	vec2 p = wp.xz; vec3 eye = CAMERA_POSITION_WORLD - wp; float dist = length(eye); vec4 gr = texture(ground_t, (p + 1.0) / 2048.0 + 0.5); vec3 n = vec3(gr.x, 0.0, gr.y); float cav = gr.z, above = gr.w * 16.0, rk = COLOR.r;
	// crests: the wind keeps them sharper than two metres can tell. Near the top the two sides meet at an angle
	float st = length(n.xz); n.xz *= mix(1.0, clamp(0.30 / max(st, 0.001), 1.0, 2.1), smoothstep(0.12, 0.55, -cav) * (1.0 - rk)); n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.004));
	vec4 m1 = texture(noise_t, p * 0.0017), m2 = texture(noise_t, p * 0.013), m3 = texture(noise_t, p * 0.11);
	float lee = smoothstep(0.26, 0.46, dot(n.xz, WD));   // slip face
	// ---- sand colour: bleached bone, ochre, and fields with iron in them. Paler on crests, darker in the hollows
	vec3 base = sand_color.rgb; vec3 c = mix(base * vec3(1.00, 0.89, 0.74), base * vec3(1.13, 1.12, 1.10), smoothstep(0.34, 0.66, m1.r)); c = mix(c, base * vec3(1.02, 0.76, 0.54), smoothstep(0.50, 0.74, m1.g) * 0.75);
	c *= mix(0.94, 1.06, m2.g) * mix(1.07, 0.84, smoothstep(-0.6, 1.1, cav)); c = mix(c, c * vec3(0.96, 0.90, 0.83), lee);
	vec3 g = vec3(0.0); float ro = 0.94, grain = 1.0;
	// ---- who walked here
	float disturbed = tiled(track_t, clamp(p / 2048.0 + 0.5, 0.0, 1.0), 8.0, 128.0); float def = 0.0; vec2 dg = vec2(0.0); float winf = 0.0;
	if (detail_on) {
		vec2 q = (p - deform_win.xy) / deform_win.z; float e = min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y)); winf = smoothstep(0.0, 0.06, e);
		if (winf > 0.0) { float t = deform_win.w; def = deform(p); float hx = deform(p + vec2(t, 0.0)), hz = deform(p + vec2(0.0, t)), lx = deform(p - vec2(t, 0.0)), lz = deform(p - vec2(0.0, t)); dg = vec2(hx - lx, hz - lz) / (2.0 * t) * winf; def *= winf; }
	}
	if (wave_n > 0) { disturbed += smoothstep(0.05, 0.8, swell(p)); }
	disturbed = clamp(disturbed + smoothstep(0.012, 0.07, abs(def)), 0.0, 1.0);
	// ---- bare ground between the dunes: dried mud and gravel, sand still lying in its cracks
	float bare = smoothstep(0.50, 0.72, m1.b * 0.35 + m2.r * 0.35 + m1.a * 0.30 + clamp(cav, -0.4, 0.4) * 0.35 - st * 1.1 + 0.04) * (1.0 - rk), pan = 0.0; vec4 pt = vec4(0.5);
	if (bare > 0.01) { pt = tap(pan_t, pan_n, p / 5.6); pan = smoothstep(0.0, 0.30, bare * 1.5 - (1.0 - pt.a) * 0.95) * (1.0 - disturbed * 0.6); }
	// ---- wind ripples: one grown pattern in three sizes, bent by the ground, gone on slip faces
	float ra = ripple_k * (1.0 - disturbed * 0.95) * (1.0 - lee) * (1.0 - pan) * mix(0.35, 1.0, smoothstep(0.32, 0.62, m2.b)); vec2 q = vec2(dot(p, WD), dot(p, CW)) + (m1.rg - 0.5) * 30.0 + (m2.ra - 0.5) * vec2(3.4, 2.0) + n.xz * 5.0;
	vec3 r1 = texture(ripple_t, q / 23.0).rgb, r2 = texture(ripple_t, vec2(q.x + q.y * 0.12, q.y - q.x * 0.12) / 190.0 + 0.3).rgb; vec2 rs = (r1.xy - 0.5) * 0.62 * (0.35 + 0.65 * ra) * (1.0 - lee) * (1.0 - pan) + (r2.xy - 0.5) * 0.40 * (1.0 - lee);
	grain *= 1.0 + (r1.z - 0.5) * 0.16 * ra;
	if (dist < 90.0) { float k = ra * (1.0 - smoothstep(50.0, 90.0, dist)); vec3 r0 = texture(ripple_t, vec2(q.x - q.y * 0.07, q.y + q.x * 0.07) / 2.7).rgb; rs += (r0.xy - 0.5) * 1.05 * k; grain *= 1.0 + (r0.z - 0.5) * 0.34 * k; }
	g.xz += WD * rs.x + CW * rs.y;
	if (lee > 0.02 && dist < 320.0) {   // tongues where the slip face last gave way
		vec2 u = vec2(dot(p, CW) * 0.085 + m3.r * 0.05, dot(p, WD) * 0.010 + m1.b); float a = texture(noise_t, u).g, b = texture(noise_t, u + vec2(0.012, 0.0)).g; float k = lee * (1.0 - smoothstep(120.0, 320.0, dist)); g.xz += CW * (a - b) * 2.6 * k; grain *= 1.0 + (a - 0.5) * 0.35 * k;
	}
	// machinery rumble: fine standing waves around whatever is shaking
	float rd = distance(wp, rumble.xyz); if (rumble.w > 0.0 && rd < 26.0) { float a = rumble.w * (1.0 - rd / 26.0) * 0.55; vec2 dir = normalize(p - rumble.xz + 0.001); float wv = sin(rd * 16.0 - TIME * 34.0) * sin(rd * 9.0 + TIME * 21.0); g.xz += dir * wv * a; }
	if (dist < 46.0) { vec4 s = tap(sand_t, sand_n, p * 0.55); float k = (1.0 - smoothstep(14.0, 46.0, dist)) * (1.0 - pan * 0.7); g.xz += (s.gb - 0.5) * 0.62 * k; grain *= mix(1.0, 0.42 + s.r * 1.16, k); }   // grains underfoot
	if (pan > 0.0) { vec3 mud = mix(base * vec3(0.92, 0.90, 0.88), base * vec3(0.80, 0.63, 0.50), smoothstep(0.35, 0.65, m2.a)); c = mix(c, mud * (0.30 + pt.r * 1.35), pan * 0.92); g.xz += (pt.gb - 0.5) * 1.5 * pan; ro = mix(ro, 0.80, pan); }
	c *= grain;
	if (wave_n > 0) {   // churned, sliding sand on the swell
		float h = swell(p); if (h > 0.02) { g.xz -= vec2(swell(p + vec2(0.7, 0.0)) - h, swell(p + vec2(0.0, 0.7)) - h) / 0.7; float k = smoothstep(0.1, 1.6, h); g.xz += (m3.rg - 0.5) * 1.3 * k + (texture(noise_t, p * 0.35 + vec2(0.0, TIME * 0.05)).rg - 0.5) * 0.8 * k; c *= 1.0 - k * 0.10 * m3.b; }
	}
	// ---- sand on the move: grains stream downwind in snakes a hand above the ground, thickest over the crests
	if (dist < 260.0) {
		float al = dot(p, WD), ac = dot(p, CW) + (m2.r - 0.5) * 5.0; float gust = smoothstep(0.35, 0.75, texture(noise_t, vec2(al * 0.004 - TIME * 0.020, ac * 0.006)).r + storm * 0.5);
		if (gust > 0.0) { float a = texture(noise_t, vec2(al * 0.035 - TIME * 0.21, ac * 0.42)).g, b = texture(noise_t, vec2(al * 0.09 - TIME * 0.47, ac * 1.10 + 0.4)).r; float run = smoothstep(0.52, 0.80, a * 0.62 + b * 0.38) * gust * (0.45 + 0.9 * smoothstep(0.1, -0.5, cav)) * (1.0 - smoothstep(120.0, 260.0, dist)); c = mix(c, base * 1.22, run * (0.42 + storm * 0.4)); g *= 1.0 - run * 0.55; }
	}
	// ---- footprints and tracks
	g.xz -= dg * 1.5; c *= 1.0 - clamp(-def * 3.6, 0.0, 0.48); c *= 1.0 + clamp(def * 1.6, 0.0, 0.16);
	// ---- spice: drawn out by the wind, lying in the troughs first. The more there is the darker and the closer the streaks
	float rich = texture(spice_t, (p + (m2.rg - 0.5) * 18.0) / 2048.0 + 0.5).r; float sp = 0.0;
	if (rich > 0.002) {
		float streak = texture(noise_t, vec2(q.x * 0.009, q.y * 0.085)).r, fine = texture(noise_t, vec2(q.x * 0.045, q.y * 0.36) + 0.5).g; float pat = streak * 0.42 + fine * 0.26 + (1.0 - r1.z) * 0.20 + m3.g * 0.12;
		sp = smoothstep(-0.05, 0.13, pow(rich, 0.75) * 0.92 - pat); float deep = smoothstep(0.02, 0.50, rich * 0.95 - pat + 0.06); vec3 spice = mix(vec3(0.46, 0.175, 0.050), vec3(0.235, 0.062, 0.014), deep);
		c = mix(c, c * vec3(1.02, 0.74, 0.50), smoothstep(0.0, 0.5, rich) * 0.75); c = mix(c, spice * (0.62 + 0.76 * m3.r) * grain, sp * 0.90); ro = mix(ro, 0.60, sp * 0.7);
	}
	// ---- glitter: single flat grains, larger cells further off so that they never fall between pixels
	glint = vec4(0.0);
	if (dist < 70.0 && storm < 0.6) { float o = floor(log2(max(dist, 1.0))); vec2 u = p * (240.0 / exp2(o)); vec3 h = hash3(floor(u)); float in_ = smoothstep(0.42, 0.15, length(fract(u) - 0.5)); glint = vec4(h.xy * 2.0 - 1.0, h.x * h.y * 4.0 - 1.0, step(0.93 - sp * 0.10, h.z) * in_ * (1.0 + sp * 3.5) * (1.0 - smoothstep(35.0, 70.0, dist)) * (1.0 - pan)); }
	// ---- rock
	float hug = 1.0;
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
		if (dist < 700.0) { vec4 bx = tap(cliff_t, cliff_n, wp.zy * 0.017 + 0.2), bz = tap(cliff_t, cliff_n, wp.xy * 0.017 + 0.2); rg += (vec3(0.0, bx.b - 0.5, bx.g - 0.5) * w.x + vec3(bz.g - 0.5, bz.b - 0.5, 0.0) * w.z) * 2.0; rl = mix(rl, bx.r * w.x + bz.r * w.z + rl * w.y, 0.35); }
		vec3 rc = mix(vec3(0.085, 0.052, 0.036), vec3(0.265, 0.150, 0.085), smoothstep(0.32, 0.66, band)); rc = mix(rc, vec3(0.195, 0.128, 0.084), w.y * 0.75); rc *= 0.28 + rl * 1.45; rc *= 1.0 - seam * 0.45;
		// sand never clings to a wall. It lies on ledges, and against the foot as high as the wind has piled it
		float steep = smoothstep(0.80, 0.66, n.y) * smoothstep(0.02, 0.14, rk), k = max(smoothstep(0.30, 0.62, rk + (rl - 0.5) * 0.7), steep); float drift = smoothstep(0.42, 0.72, m2.r * 0.6 + m3.g * 0.4 - (rl - 0.5) * 0.9 + (n.y - 0.95) * 3.0); k *= 1.0 - drift * 0.80 * smoothstep(0.86, 0.96, n.y) * (1.0 - smoothstep(26.0, 60.0, wp.y) * 0.75);
		float over = above - (0.25 + 3.4 * smoothstep(0.38, 0.80, m2.b * 0.65 + m1.b * 0.35)) + (rl - 0.5) * 1.1; k *= smoothstep(-0.15, 0.20, over); hug = mix(1.0, smoothstep(-0.6, 2.4, over) * 0.45 + 0.55, k);
		n = normalize(mix(vec3(n.x * 0.55, max(n.y, 0.62), n.z * 0.55), n, max(k, 1.0 - steep)));
		c = mix(c, rc, k); g = mix(g * (1.0 - steep * 0.6), rg, k); ro = mix(ro, clamp(rr * 1.2, 0.55, 1.0), k); glint.w *= 1.0 - k;
	}
	// ---- first and last sun. The space between the two is how much sky a spot sees
	vec2 su = texture(sunlit_t, p / 2048.0 + 0.5).rg; lit = day < 0.0 ? 1.0 : smoothstep(su.x - 0.010, su.x + 0.012, day) * (1.0 - smoothstep(su.y - 0.012, su.y + 0.010, day)); lit = mix(1.0, lit, smoothstep(0.55, 0.92, dist / max(shadow_far, 0.01)));
	c = mix(c, sand_color.rgb, storm * 0.25) * hug;
	// ---- dust that hangs low: it fills the hollows between far dunes and drowns the feet of the mountains, their tops stand clear
	float a = exp(-max(wp.y - 2.0, 0.0) / 16.0), b = exp(-max(CAMERA_POSITION_WORLD.y - 2.0, 0.0) / 16.0), dy = (CAMERA_POSITION_WORLD.y - wp.y) / 16.0; float low = abs(dy) < 0.02 ? a : (a - b) / dy; float dust = (1.0 - exp(-max(dist - 60.0, 0.0) * 0.00125 * max(low, 0.0))) * (1.0 - storm);
	vec3 wn = normalize(n + g); ALBEDO = c * (1.0 - dust); EMISSION = haze.rgb * mix(vec3(1.0), vec3(1.0, 0.90, 0.76), 0.6) * dust; ROUGHNESS = ro; SPECULAR = 0.25 * (1.0 - dust); NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	AO = (1.0 - smoothstep(-0.2, 1.6, cav) * 0.35) * mix(0.55, 1.0, smoothstep(0.25, 0.85, su.y - su.x)); glint.w *= 1.0 - dust;
}
void light() {
	float sh = LIGHT_IS_DIRECTIONAL ? lit : 1.0; vec3 l = LIGHT_COLOR * ATTENUATION * sh; float nl = dot(NORMAL, LIGHT), f = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	DIFFUSE_LIGHT += l * (max(nl, 0.0) / PI);
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW); SPECULAR_LIGHT += l * SPECULAR_AMOUNT * nl * f * f * f * pow(max(dot(NORMAL, h), 0.0), 9.0) * (1.0 - ROUGHNESS * 0.7) * 0.35;   // grains shine against the light
		if (glint.w > 0.0) { SPECULAR_LIGHT += l * glint.w * pow(max(dot(h, normalize(NORMAL + glint.xyz * 0.55)), 0.0), 90.0) * 2.2; }
	}
}
