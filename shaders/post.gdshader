shader_type canvas_item;
// The finish: a lit, ray traced picture becomes a painting. Three hands work on it, in this order:
//   oil      a ground coat, then two layers of dabs, broad and small. Each dab is one colour and runs along the form it stands on
//   pastel   tones settle into soft steps, shadows turn lilac instead of black, colours go to chalk, and the outlines are plum
//   surface  the paint stands up from the canvas: bristle ridges catch a light from the upper left, weave and chalk show where it is thin
// `wrath` is the other book: ink, bone and blood.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0; uniform float grain = 0.010; uniform float hurt = 0.0; uniform float veil = 0.0; uniform float letterbox = 0.0; uniform float fade = 0.0;
uniform float paint = 1.0;     // how far detail melts into strokes. 0 leaves only the colours, nothing that stands still on the glass, and costs next to nothing
uniform bool small = true;     // the second, smaller layer of dabs
uniform float relief = 1.0;    // how thick the paint stands
uniform float chalk = 1.0;     // pastel dust and canvas
uniform vec4 faces[6];         // people near by: middle on the screen, reach. The brush is finest on a face
uniform vec2 drift = vec2(0.0);   // the paint follows the view when it turns, in screen heights
uniform sampler2D seeds_a : filter_nearest, repeat_disable; uniform sampler2D seeds_b : filter_nearest, repeat_disable;   // where the broad and the small dabs lie, from daubs.glsl
uniform bool held = false;     // there are such places, and every dab stays on its thing in the world. Else the dabs lie on a grid that only turns with the view
uniform float plate = 1.0;     // how far tones settle into steps
uniform float rush = 0.0;      // a blow has just landed: every stroke flies out from the middle, and the rim goes dark
uniform float sunk = 0.0; uniform float beams = 0.0; uniform mat3 sight;   // under water: how far, how bright it falls in, and a place on the glass (-1 to 1, up, 1) as a direction seen along that light. See Depths
uniform float wrath = 0.0;     // 1: only ink, bone and blood are left
global uniform vec4 sand_color; global uniform float dark;
const vec3 W = vec3(0.2126, 0.7152, 0.0722), PLUM = vec3(0.165, 0.095, 0.215);
// One broken pixel must not become a black dab. Read from the bits, because a compiler in a hurry takes isnan() to be false.
bool bad(vec3 v) { uvec3 b = floatBitsToUint(v) & uvec3(0x7f800000u); return any(equal(b, uvec3(0x7f800000u))); }
// The ground coat: the calmest of four neighbourhoods wins, which keeps edges and flattens the rest. Every tap lies between
// four pixels, so four of them see what sixteen would.
vec3 coat(vec2 u, vec2 px) {
	vec3 best = vec3(0.0); float low = 1e9;
	for (int k = 0; k < 4; k++) {
		vec2 s = vec2(k % 2 == 0 ? 1.0 : -1.0, k < 2 ? 1.0 : -1.0) * px;
		vec3 a = textureLod(screen, u + s * vec2(0.4, 0.5), 0.0).rgb, b = textureLod(screen, u + s * vec2(2.4, 0.4), 0.0).rgb, c = textureLod(screen, u + s * vec2(0.5, 2.5), 0.0).rgb, d = textureLod(screen, u + s * vec2(2.3, 2.3), 0.0).rgb;
		vec3 m = (a + b + c + d) * 0.25, v = abs((a * a + b * b + c * c + d * d) * 0.25 - m * m); float e = v.r + v.g + v.b; if (e < low && !bad(m)) { low = e; best = m; }
	}
	return best;
}
vec3 hash(vec2 p, float k) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + k * 0.137); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
// Bristle marks along a dab, x along the stroke and y across it, both in dab widths.
float hairs(vec2 p, float id) { return textureLod(noise_t, vec2(p.x * 0.022 + id * 7.3, p.y * 0.17 + id * 3.1), 0.0).b * 0.55 + textureLod(noise_t, vec2(p.x * 0.05 + id * 1.7, p.y * 0.46 + id * 5.9), 0.0).r * 0.45; }
// How different two colours will look once they are pastel: hue counts as much as light.
float apart(vec3 a, vec3 b) { return distance(a / max(max(a.r, max(a.g, a.b)), 0.02), b / max(max(b.r, max(b.g, b.b)), 0.02)) + abs(sqrt(dot(a, W)) - sqrt(dot(b, W))) * 1.3; }
// One layer of dabs. Each picks up one colour where it stands, runs along the form there, and is refused where the colour is not its own.
// kept: 0 a grid shifted by `off`, 1 and 2 the places in seeds_a and seeds_b. grit: specks that belong to a dab and go where it goes.
void dabs(inout vec3 col, inout float lit, inout float body, inout vec3 grit, vec2 u0, vec2 asp, vec2 off, float s, float lod, float near, float amount, int kept) {
	vec2 at = u0 * asp + (kept > 0 ? vec2(0.0) : off); vec3 here = col; vec2 g = kept > 0 ? floor(at / s + fract(off / s)) + 1.0 : floor(at / s); float top = -1.0; vec3 pick = vec3(0.0); vec2 P = vec2(0.0), F = vec2(1.0, 0.0); float K = 0.0, M = 0.0, H = 0.5; int seats = kept > 0 ? 2 : 1;
	for (int i = -1; i <= 1; i++) { for (int j = -1; j <= 1; j++) { for (int k0 = 0; k0 < seats; k0++) {
		vec2 id = g + vec2(float(i), float(j)); vec3 r, r2; vec2 c; float turn, z = s;
		if (kept > 0) {
			ivec2 t = ivec2(int(id.x) * 2 + k0, int(id.y)); vec4 q = kept == 1 ? texelFetch(seeds_a, t, 0) : texelFetch(seeds_b, t, 0); z = s * fract(q.w); if (z <= 0.0) { continue; } c = q.xy; vec2 d0 = at - c; if (dot(d0, d0) > z * z * 1.10) { continue; }
			r = hash(vec2(q.z * 813.0, q.z * 97.0), 3.0); r2 = hash(vec2(q.z * 311.0, q.z * 571.0), 5.0); turn = floor(q.w) * 0.0245437 + 0.15;
		} else { r = hash(id, s * 91.0); r2 = hash(id + 17.0, s * 53.0); c = (id + 0.5 + (r.xy - 0.5) * 0.7) * s; turn = (textureLod(noise_t, c * 0.30, 3.0).g - 0.5) * 5.0 + (r2.x - 0.5) * 0.7 + 0.15; }
		vec2 d = at - c; if (r.z <= top || dot(d, d) > z * z * 1.10) { continue; }
		vec2 u = (kept > 0 ? c : c - off) / asp, e = vec2(s * 0.55) / asp; vec3 own = textureLod(screen, u, lod).rgb; if (bad(own) || apart(own, here) > near) { continue; }
		float lum = dot(own, W), a = (dot(textureLod(screen, u + vec2(e.x, 0.0), lod).rgb, W) - lum) * 1.5, b = (dot(textureLod(screen, u + vec2(0.0, e.y), lod).rgb, W) - lum) * 1.5;
		vec2 f = vec2(cos(turn), sin(turn)), t = vec2(-b, a); float n = length(t);
		if (dot(t, f) < 0.0) { t = -t; } f = normalize(mix(f, t / max(n, 1e-4), smoothstep(0.012, 0.07, n)) + 1e-4); if (rush > 0.01) { vec2 o = (u - 0.5) * asp; float far = length(o); o /= max(far, 1e-3); if (dot(o, f) < 0.0) { f = -f; } f = normalize(mix(f, o, rush * smoothstep(0.10, 0.45, far))); }
		vec2 p = vec2(dot(d, f), dot(d, vec2(-f.y, f.x))) / z; p.y += (r2.y - 0.5) * 0.45 * p.x * p.x; if (abs(p.x) > 1.0 || abs(p.y) > 0.40) { continue; } float k = r2.z, h = hairs(p / 0.34, k);
		float mask = min(0.98 - abs(p.x) - (h - 0.5) * 1.5 * step(0.0, p.x), (0.34 - abs(p.y)) * 1.6 - (h - 0.5) * 0.18); if (mask < 0.0) { continue; }
		top = r.z; pick = own; P = p; F = f; K = k; M = mask; H = h;
	} } }
	if (top < 0.0) { return; }
	float h = H; vec2 L = vec2(-0.62, -0.78), q = vec2(dot(L, F), dot(L, vec2(-F.y, F.x))) * 0.055;   // the lamp stands to the upper left
	float rise = smoothstep(0.0, 0.10, M) + h * 1.5; vec2 Q = P + q; float m2 = min(0.98 - abs(Q.x) - (h - 0.5) * 1.5 * step(0.0, Q.x), (0.34 - abs(Q.y)) * 1.6 - (h - 0.5) * 0.18), there = smoothstep(0.0, 0.10, m2) + hairs(Q / 0.34, K) * 1.5;
	float cover = smoothstep(0.0, 0.035, M) * amount; pick *= 1.0 + ((K - 0.5) * 0.15 + (h - 0.5) * 0.26) * mix(1.0, 0.6, smoothstep(0.45, 0.9, dot(pick, W))); pick *= mix(vec3(0.965, 0.99, 1.045), vec3(1.035, 1.005, 0.95), fract(K * 7.7));   // no two loads of paint are the same
	col = mix(col, pick, cover); lit = mix(lit, clamp(rise - there, -1.0, 1.0), cover); body = mix(body, h, cover);
	if (kept > 0) { grit = mix(grit, textureLod(noise_t, P * 0.05 + vec2(K * 7.1, K * 3.7), 1.0).rgb, cover); }
}
float steps(float l, float n, float rough) { float s = clamp(l + rough * smoothstep(0.02, 0.2, l) * smoothstep(1.0, 0.7, l), 0.0, 1.0) * n; return (floor(s) + smoothstep(0.30, 0.70, fract(s))) / n; }
vec3 pastel(vec3 c, float l, float rough) {
	float t = mix(l, steps(l, 6.0, rough * 0.5), plate * 0.30), hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)), sat = (hi - lo) / max(hi, 0.004); vec3 hue = c / max(hi, 0.004);
	float v = mix(0.30, 1.0, pow(smoothstep(0.02, mix(0.86, 0.60, dark), t), 0.88)); hue = mix(vec3(1.0), hue, mix(1.28, 0.76, smoothstep(0.25, 0.9, sat)));
	float leaf = smoothstep(0.10, 0.45, hue.g - max(hue.r, hue.b)); hue = mix(hue, hue * vec3(0.84, 0.86, 1.02), leaf);   // grass is the ground of every picture, so it holds back
	vec3 o = clamp(hue, 0.0, 1.0) * v; o = mix(o, o * vec3(0.90, 0.84, 1.22), smoothstep(0.50, 0.08, t) * 0.85);   // lilac shade
	o = mix(o, vec3(1.0, 0.985, 0.955), smoothstep(0.86, 1.0, l) * 0.20); return mix(mix(vec3(0.060, 0.022, 0.045), PLUM, smoothstep(0.0005, 0.005, l + dark * 0.05)), o, smoothstep(0.004, 0.050, l + dark * 0.05));   // only what gives back no light at all is black
}
vec3 inked(vec3 c, float l, float rough) {
	float t = mix(l, steps(l, 7.0, rough), plate * 0.62); t = smoothstep(0.035, 0.86, t); float red = smoothstep(0.12, 0.42, c.r - max(c.g, c.b) * 1.15); vec3 h = c / max(l, 0.004);
	return mix(vec3(0.030, 0.027, 0.030), vec3(0.985, 0.972, 0.945), t) * mix(vec3(1.0), h, red * 1.25 * (1.0 - smoothstep(0.80, 1.0, t) * 0.8));
}
void fragment() {
	float res = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0; vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0), px = SCREEN_PIXEL_SIZE * max(res, 0.6), u = SCREEN_UV, q = u - 0.5; float v = dot(q, q);
	vec2 at = u * asp + drift; vec3 n1 = vec3(0.5), n2 = vec3(0.5); if (paint > 0.0) { n1 = texture(noise_t, at * 2.3).rgb; n2 = texture(noise_t, at * vec2(9.0, 7.0) + 0.3).rgb; }   // 0.5 is no noise
	float fine = 0.0, near_by = 0.0; vec2 on = vec2(0.0); vec3 grit = vec3(0.5); for (int i = 0; i < 6; i++) { if (faces[i].z > 0.0) { float f = smoothstep(1.0, 0.55, length((u - faces[i].xy) * asp) / faces[i].z); if (f > fine) { fine = f; on = faces[i].xy * asp; } near_by = max(near_by, smoothstep(1.0, 0.7, length((u - faces[i].xy) * asp - vec2(0.0, faces[i].z * 2.0)) / (faces[i].z * 3.0))); } }
	vec3 raw = textureLod(screen, u, 0.0).rgb; if (bad(raw)) { raw = coat(u, px * 2.0); } float lit = 0.0, body = 0.5, load = mix(1.0, 0.55, fine);
	if (paint > 0.0) {
		vec2 br = px * mix(1.0, 0.40, fine); raw = mix(raw, coat(u + ((n2.rg - 0.5) * 1.6) * br * (1.0 - fine), br), paint * mix(1.0, 0.45, fine)); float pl = log2(1.0 / SCREEN_PIXEL_SIZE.y);
		dabs(raw, lit, body, grit, u, asp, drift, 0.030, pl - 6.8, 0.085, paint * (1.0 - near_by) * 0.80, held ? 1 : 0); if (small) { dabs(raw, lit, body, grit, u, asp, drift, 0.0135, pl - 8.0, 0.105, paint * (1.0 - fine) * mix(0.72, 0.45, near_by), held ? 2 : 0); }
		if (fine > 0.05) { dabs(raw, lit, body, grit, u, asp, held ? -on : drift, 0.0070, pl - 9.0, 0.06, paint * fine * 0.35, 0); }
	}
	if (held) { n2 = grit; n1.g = grit.r; }   // nothing of the paint lies on the glass
	float l = dot(raw, W), rough = (n2.b - 0.5) * 0.10 + (n1.g - 0.5) * 0.06;
	vec3 col = wrath < 1.0 ? pastel(raw, l, rough) : vec3(0.0); if (wrath > 0.0) { col = mix(col, inked(raw, l, rough), wrath); }
	if (paint > 0.0) {
		col += lit * load * relief * mix(0.16, 0.22, smoothstep(0.2, 0.9, l)) * mix(vec3(0.80, 0.74, 1.0), vec3(1.0, 0.98, 0.90), step(0.0, lit));
		vec2 w = at * 1080.0 / 2.6; float weave = sin(w.x * 3.14159) * sin(w.y * 3.14159) * (mod(floor(w.x) + floor(w.y), 2.0) * 2.0 - 1.0), dust = held ? grit.r + grit.b - 1.0 : textureLod(noise_t, at * 1.7, 0.0).r + textureLod(noise_t, at * 4.3, 0.0).b - 1.0, thin = smoothstep(0.60, 0.40, body); if (held) { weave = 0.0; }
		col += (weave * 0.016 + dust * 0.05) * thin * chalk * load; col = mix(col, vec3(1.0, 0.975, 0.94), smoothstep(0.04, 0.30, dust + weave * 0.05) * thin * 0.12 * chalk * load * (1.0 - wrath));
	}
	col = clamp(col, 0.0, 1.0); col = mix(col, col * col * (3.0 - 2.0 * col), 0.22 * (1.0 - wrath)); float grey = dot(col, W); col = mix(vec3(grey), col, 1.0 + 0.22 * smoothstep(0.55, 0.95, grey) * (1.0 - wrath)); col = pow(max(col, vec3(0.0)), vec3(1.0 + 0.60 * smoothstep(0.60, 0.92, grey) * (1.0 - wrath)));   // light paint keeps its colour, and pale things stand apart
	vec3 c = mix(raw, col, strength);
	if (sunk > 0.0) {   // light sinks in from above and stands in the water in broad shafts, which are the same whichever way you look. Darker below you than over you
		vec3 g = normalize(sight * vec3(q.x * 2.0, -q.y * 2.0, 1.0)); float round_ = atan(g.y, g.x) * 0.159155, across = length(g.xy); float f = texture(noise_t, vec2(round_ * 2.0, 0.31 + TIME * 0.006)).r * 0.6 + texture(noise_t, vec2(round_ * 5.0 + 0.2, 0.67 - TIME * 0.009)).g * 0.4;
		float shaft = smoothstep(0.47, 0.60, f) * smoothstep(0.10, 0.45, across) * smoothstep(-0.55, 0.55, g.z); vec3 k = c * mix(0.70, 1.12, smoothstep(-0.85, 0.75, g.z)); k += (1.0 - k) * shaft * beams * 0.16 * normalize(k + 0.15) ; c = mix(c, k, sunk);
	}
	// ---- lens and paper
	float edge = v + (n1.r - 0.5) * 0.10; c *= mix(vec3(1.0), mix(vec3(0.93, 0.88, 1.0), vec3(0.28), wrath), smoothstep(0.18, 0.62, edge) * strength); c = mix(c, c * vec3(0.62, 0.34, 0.50), rush * 0.45 * smoothstep(0.05, 0.42, edge)); c = mix(c, vec3(0.92, 0.22, 0.34), hurt * smoothstep(0.05, 0.45, edge)); c = mix(c, sand_color.rgb * 0.95, veil * (0.35 + v));
	float n = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 91.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5; c += (n * grain + (n2.g - 0.5) * 0.030 * smoothstep(0.3, 0.9, l)) * strength; c *= 1.0 - fade; if (abs(q.y) > 0.5 - letterbox) { c = vec3(0.0); }
	COLOR = vec4(c, 1.0);
}
