shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Drawn outlines on solid things. A quad before the camera, after all solid things and before dust and glass; it reads depth and
// normals only, so it costs the same whatever is on screen. Two pens: a heavy one that runs round every silhouette on its outside,
// and a finer one for the folds inside. Neither covers: the colour below shows through, so a line on grass is a deep green one.
// What tells things apart is shade: a narrow shadow falls behind whatever stands before something else, and its rim catches light. The line is even, unbroken and stands still: nothing here may change with time or with the place on the screen, or every edge flickers.
// Only who asks for it (`wiggle`) gets a line drawn anew 8 times a second, and only on what is near: far things are a few pixels wide and would flash all over.
// What grows says so by its roughness: 1.0 is grass (no pen at all), 0.97 is leaves (only round the whole crown, and none far away: they never hold still, and a line round something that small and restless blinks).
uniform sampler2D depth_t : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_t : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float wiggle = 0.0;   // 1: the line is drawn by hand, anew 8 times a second
uniform float soft = 1.0;     // shade behind things and light on their rims
uniform float amount = 1.0; uniform float width = 1.0; uniform float murk = 0.0;   // murk: as env.fog_density in a darkness that swallows things, or their outlines would still stand in it
const float NEAR_PEN = 3.0, FAR_PEN = 1.7, FOLD_PEN = 1.1;   // pixels at 1080 lines
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float metres(vec2 u, float d, mat4 ip) { if (d < 1e-6) { return 6000.0; } vec4 v = ip * vec4(u * 2.0 - 1.0, d, 1.0); return clamp(-v.z / v.w, 0.01, 6000.0); }
float raw(vec2 u) { return textureLod(depth_t, u, 0.0).r; }
vec2 snap(vec2 u, vec2 px) { return (floor(u / px) + 0.5) * px; }   // the middle of a pixel. Depth is read whole pixels at a time, so whatever compares two of them has to know which two
float least(float a, float b) { return abs(a) < abs(b) ? a : b; }
void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE, u = SCREEN_UV; float res = VIEWPORT_SIZE.y / 1080.0; u = snap(u, px); vec2 still_u = u; float press = width;
	mat4 ip = INV_PROJECTION_MATRIX;
	if (wiggle > 0.0) {   // how near is the nearest thing a line here could belong to?
		float top = raw(u); for (int i = 0; i < 4; i++) { vec2 o = vec2(i < 2 ? 1.0 : -1.0, i % 2 == 0 ? 1.0 : -1.0) * 4.0 * res * px; top = max(top, raw(snap(u + o, px))); }
		float k = wiggle * smoothstep(24.0, 10.0, metres(u, top, ip));
		if (k > 0.0) { vec2 q = u * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0); float beat = floor(TIME * 8.0) * 0.137; vec3 a = texture(noise_t, q * 1.3 + beat).rgb, b = texture(noise_t, q * 4.5 - beat * 1.7).rgb; u = snap(u + ((a.rg - 0.5) * 2.2 + (b.rg - 0.5) * 1.4) * px * res * k, px); press *= mix(1.0, 0.55 + 0.9 * smoothstep(0.25, 0.65, a.b * 0.6 + b.b * 0.4), k); }
	}
	float d0 = raw(u); vec4 nr = textureLod(normal_t, u, 0.0); bool meadow = d0 > 1e-6 && nr.a > 0.985; float c = metres(u, d0, ip), line = 0.0, by = c;
	// Flat things are straight lines in raw depth. `lean` is that line here, so a wall or floor seen at a low angle is not taken for one long edge and blackened.
	float r0 = raw(still_u); vec2 two = 2.0 * px, lean = vec2(least(raw(still_u + vec2(two.x, 0.0)) - r0, r0 - raw(still_u - vec2(two.x, 0.0))) / two.x, least(raw(still_u + vec2(0.0, two.y)) - r0, r0 - raw(still_u - vec2(0.0, two.y))) / two.y);
	// ---- the heavy pen: am I just outside something nearer than what I see?
	for (int i = 0; i < 16; i++) {   // ten far, six near
		bool far = i < 10; float t = far ? float(i) * 0.628319 : float(i) * 1.047198 + 0.3142, k = far ? 1.0 : 0.5, reach = NEAR_PEN * k * press; vec2 w = snap(u + vec2(cos(t), sin(t)) * reach * res * px, px); float d = raw(w); float m = metres(w, d, ip), slope = dot(lean, w - u), jump = (min(c, metres(w, d0 + slope, ip)) - m) / m;
		if (jump < 0.004) { continue; }
		float grown = textureLod(normal_t, w, 0.0).a, pen = mix(NEAR_PEN, FAR_PEN, smoothstep(5.0, 140.0, m)) * press, lim = 0.07 + 0.10 * k; if (grown > 0.985) { continue; } else if (grown > 0.95) { pen *= 0.7 * smoothstep(140.0, 50.0, m); lim = max(lim, 2.5 / m); } else if (meadow) { lim *= 0.10; }
		lim = max(lim, 1.5 * abs(slope) / max(d0, 1e-6));   // the ground is not quite flat, and the lower the view the more that shows
		line = max(line, smoothstep(lim, lim * 1.6, jump) * smoothstep(pen + 0.7, pen - 0.7, reach)); by = min(by, m);
	}
	// ---- the fine pen: flat ground is a straight line in raw depth, so only true folds bend it
		if (c < 160.0 && nr.a < 0.95) {
		float bend = (abs(lean.x) * px.x + abs(lean.y) * px.y) / max(d0, 1e-6), fold = 0.0, turn = 0.0; vec2 f = px * res * FOLD_PEN * press * mix(1.0, 0.6, smoothstep(10.0, 120.0, c));
		for (int i = 0; i < 4; i++) { float t = float(i) * 0.785398; vec2 o = vec2(cos(t), sin(t)) * f / px; o = sign(round(o * 4.0)) * max(round(abs(o)), vec2(1.0)) * px; fold = max(fold, (raw(u + o) + raw(u - o) - 2.0 * d0) / d0 * -1.0); turn = max(turn, 1.0 - dot(textureLod(normal_t, u + o, 0.0).xyz * 2.0 - 1.0, textureLod(normal_t, u - o, 0.0).xyz * 2.0 - 1.0)); }
		line = max(line, max(smoothstep(0.012, 0.030, abs(fold) - 0.25 * bend), smoothstep(0.45, 0.85, turn)) * smoothstep(160.0, 70.0, c));
	}
	// ---- shade behind, light on the rim
	float back = 0.0, rim = 0.0, sum = 0.0; float c1 = metres(still_u, r0, ip), by1 = c1;
	for (int i = 0; i < 12; i++) {
		float k = (float(i) + 0.5) / 12.0, t = float(i) * 2.39996; vec2 o = vec2(cos(t), sin(t)); float reach = mix(3.0, 18.0, k); vec2 w = snap(still_u + o * reach * res * px, px); float d = raw(w), m = metres(w, d, ip), weight = 1.0 - k * 0.75; sum += weight;
		float fall = dot(lean, w - still_u), rough = 0.8 * abs(fall) / max(r0, 1e-6), over = smoothstep(0.06 + rough, 0.45 + rough, (min(c1, metres(w, r0 + fall, ip)) - m) / m); if (over > 0.0 && d > 1e-6 && textureLod(normal_t, w, 0.0).a < 0.985) { back += weight * over; by1 = min(by1, m); }
		if (o.y < 0.35) { rim += weight * smoothstep(0.10, 0.5, (m - c1) / c1) * smoothstep(20.0, 6.0, reach); }
	}
	back = back / sum * smoothstep(5500.0, 5000.0, c1) * 1.15; rim = clamp(rim / sum * 3.2, 0.0, 1.0) * (nr.a < 0.985 ? 1.0 : 0.0) * smoothstep(220.0, 60.0, c1);
	float la = clamp(line * amount * mix(0.74, 0.40, smoothstep(40.0, 600.0, c * step(c, 5000.0))) * (c > 5000.0 ? 0.80 : 1.0), 0.0, 1.0), sa = clamp(back * 0.55 * soft * amount, 0.0, 0.5), ra = rim * 0.30 * soft * amount * (1.0 - la);
	if (murk > 0.0) { la *= exp(-by * murk); sa *= exp(-by1 * murk); ra *= exp(-c1 * murk); }
	vec3 col = vec3(0.022, 0.010, 0.034) * la + vec3(0.045, 0.030, 0.120) * sa * (1.0 - la) + vec3(1.0, 0.86, 0.66) * ra; float al = 1.0 - (1.0 - la) * (1.0 - sa) * (1.0 - ra);
	ALBEDO = col / max(al, 0.001); ALPHA = al;
}
