// What an imbuement does to a blade: a pattern let into the flat and a clean line of colour along the edge that cuts. Set into the surface of the weapons by Figures._armed.
// The first imbuement is the pattern, the second is the line, so any pair is told apart. Numbers as in Data.IMBUE.
uniform float half_wide = 0.045;    // half the width of the blade in metres: what the patterns are measured in
uniform bool block = false;    // a hammer's head: its pattern runs over the face as well
varying flat ivec2 imb;
const vec3 I_BODY[13] = vec3[13](vec3(0.0), vec3(0.055, 0.018, 0.022), vec3(0.20, 0.55, 0.80), vec3(0.055, 0.045, 0.24), vec3(0.01, 0.20, 0.34), vec3(0.75, 0.29, 0.012), vec3(0.24, 0.045, 0.12), vec3(0.10, 0.018, 0.19), vec3(0.018, 0.035, 0.19), vec3(0.055, 0.075, 0.14), vec3(0.33, 0.012, 0.055), vec3(0.40, 0.17, 0.012), vec3(0.20, 0.008, 0.012));
const vec3 I_INK[13] = vec3[13](vec3(0.0), vec3(1.0, 0.24, 0.02), vec3(0.88, 0.97, 1.0), vec3(1.0, 0.93, 0.55), vec3(0.20, 0.82, 0.90), vec3(0.24, 0.055, 0.008), vec3(1.0, 0.40, 0.52), vec3(0.62, 0.16, 0.90), vec3(1.0, 0.92, 0.62), vec3(0.42, 0.55, 0.80), vec3(1.0, 0.34, 0.36), vec3(1.0, 0.72, 0.16), vec3(1.0, 0.30, 0.02));
const vec3 I_RIM[13] = vec3[13](vec3(0.0), vec3(1.0, 0.34, 0.03), vec3(0.62, 0.93, 1.0), vec3(1.0, 0.80, 0.10), vec3(0.08, 0.66, 0.80), vec3(1.0, 0.60, 0.04), vec3(1.0, 0.42, 0.56), vec3(0.50, 0.10, 0.85), vec3(1.0, 0.88, 0.50), vec3(0.45, 0.55, 0.85), vec3(1.0, 0.16, 0.24), vec3(1.0, 0.74, 0.12), vec3(1.0, 0.70, 0.14));
float i_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float i_seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float i_on(float d, float px) { return smoothstep(px, -px, d); }   // inside where d is below 0, one pixel soft
// -> how much of the ink lies here. q: along the blade and across, in halves of its width. px: a pixel in the same measure. heat: light the ink gives, 0 to 1
float i_pattern(int k, vec2 q, float px, float t, inout vec3 body, inout vec3 ink, out float heat) {
	heat = 0.35;
	if (k == 1) {   // a crust with embers in its cracks
		vec2 g = q * vec2(0.85, 1.05), c = floor(g), f = fract(g); float a = 9.0, b = 9.0;
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) { vec2 o = vec2(float(i), float(j)); vec2 h = vec2(i_hash(c + o), i_hash(c + o + 17.0)); float d = length(o + h - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; } }
		float breath = 0.5 + 0.5 * sin(t * 1.9 + q.x * 0.9 + 2.0 * i_hash(c)); heat = 0.75 + 0.5 * breath; ink = mix(ink, vec3(1.0, 0.55, 0.10), breath * 0.7); return i_on(b - a - 0.12 - 0.05 * breath, px * 1.3);
	}
	if (k == 2) {   // rime: a feather of ice along the ridge
		float a = abs(q.y), s = (q.x - a * 0.95) / 0.62, n = floor(s), f = (fract(s) - 0.5) * 0.62, len = 0.50 + 0.45 * i_hash(vec2(n, sign(q.y))); float barb = max(abs(f) * 0.74 - 0.085 * (1.15 - a / len), a - len);
		heat = 0.30 + 0.35 * pow(max(sin(q.x * 0.6 - t * 1.3), 0.0), 12.0); return i_on(min(a - 0.05, barb), px);
	}
	if (k == 3) {   // a vein of lightning that finds a new way along the steel ten times a second
		float n = floor(t * 9.0), x = q.x / 0.85, i = floor(x), f = fract(x); vec2 a = vec2(i, (i_hash(vec2(i, n)) - 0.5) * 1.05), b = vec2(i + 1.0, (i_hash(vec2(i + 1.0, n)) - 0.5) * 1.05);
		float d = i_seg(vec2(x, q.y), a, b) - 0.065; float h = i_hash(vec2(i, n + 5.0)); vec2 m = mix(a, b, 0.45); if (h > 0.4) { d = min(d, i_seg(vec2(x, q.y), m, m + vec2(0.45, h > 0.7 ? 0.42 : -0.42)) - 0.035); }
		heat = 1.0; body = mix(body, vec3(0.20, 0.16, 0.62), smoothstep(0.5, 0.0, d)); return i_on(d, px);
	}
	if (k == 4) {   // water runs towards the tip
		float d = 9.0; for (int i = 0; i < 3; i++) { float fi = float(i), y = (fi - 1.0) * 0.44 + 0.13 * sin(q.x * 1.5 - t * 2.6 + fi * 1.9); float swell_ = 0.5 + 0.5 * sin(q.x * 0.75 - t * 1.9 + fi * 2.3); d = min(d, abs(q.y - y) - 0.085 * swell_); }
		body = mix(body, vec3(0.01, 0.36, 0.48), 0.5 + 0.5 * sin(q.x * 1.5 - t * 2.6 + q.y * 3.0)); ink = mix(ink, vec3(0.85, 1.0, 1.0), 0.35); return i_on(d, px);
	}
	if (k == 5) {   // a comb, and honey in some of its cells
		vec2 g = q * 1.15, r = vec2(1.0, 1.7320508), h = r * 0.5, a = mod(g, r) - h, b = mod(g - h, r) - h; vec2 c = dot(a, a) < dot(b, b) ? a : b, id = g - c; c = abs(c); float e = 0.5 - max(dot(c, normalize(r)), c.x);
		float full = i_hash(floor(id * 2.0 + 0.5)); body = mix(body, vec3(1.0, 0.58, 0.05), 0.5 + 0.5 * sin(t * 0.8 + full * 25.0)); heat = 0.0; return i_on(e - 0.075, px * 1.5);
	}
	if (k == 6) {   // almond blossom on its twig
		float w = 2.1, i = floor(q.x / w), x = (fract(q.x / w) - 0.5) * w, s = mod(i, 2.0) * 2.0 - 1.0; vec2 c = vec2(x, q.y - s * 0.16); float r = length(c), a = atan(c.y, c.x) + i * 1.3 + 0.10 * sin(t * 0.9 + i);
		float petal = r - (0.34 + 0.25 * sqrt(abs(cos(a * 2.5)))), twig = abs(q.y + 0.22 * sin(q.x * 3.14159 / w + 1.57)) - 0.055; vec2 bud = vec2(abs(x) - w * 0.5, q.y - 0.05); float round_ = length(bud) - 0.17;
		body = mix(body, vec3(0.62, 0.36, 0.30), i_on(twig, px)); ink = mix(ink, vec3(1.0, 0.86, 0.88), smoothstep(0.12, 0.45, r)); ink = mix(ink, vec3(1.0, 0.78, 0.12), i_on(r - 0.13, px)); heat = 0.22; return max(i_on(petal, px), i_on(round_, px));
	}
	if (k == 7) {   // gall that seethes
		float m = 0.0; vec2 g = vec2(q.x - t * 0.35, q.y); for (int i = -1; i <= 1; i++) for (int j = 0; j < 2; j++) { float n = floor(g.x) + float(i); float h = i_hash(vec2(n, float(j))); vec2 c = vec2(n + h, (float(j) - 0.5) * 0.85 + 0.22 * sin(t * 1.1 + h * 20.0)); float r = 0.17 + 0.15 * i_hash(vec2(n, float(j) + 9.0)); vec2 d = g - c; m += r * r / max(dot(d, d), 1e-3); }
		ink = mix(ink, vec3(0.90, 0.52, 1.0), smoothstep(2.0, 4.0, m)); heat = 0.40; return smoothstep(1.0 - px * 3.0, 1.0 + px * 3.0, m);
	}
	if (k == 8) {   // the stars in their courses
		float d = 9.0, lit = 0.0; for (int j = 0; j < 2; j++) { float w = j == 0 ? 1.7 : 1.1; float x = q.x / w + float(j) * 0.37, i = floor(x), h = i_hash(vec2(i, float(j) + 3.0)); vec2 c = vec2((fract(x) - 0.5) * w, q.y - (h - 0.5) * (j == 0 ? 0.55 : 1.2)); float tw = 0.75 + 0.25 * sin(t * 2.2 + h * 30.0), size = (j == 0 ? 0.52 : 0.22) * tw; vec2 a = abs(c) / size; d = min(d, (sqrt(a.x) + sqrt(a.y) - 1.0) * size * 0.5); }
		body = mix(body, vec3(0.10, 0.08, 0.38), smoothstep(-0.8, 0.8, sin(q.x * 0.7 + q.y))); heat = 0.8; return i_on(d, px * 0.7);
	}
	if (k == 9) {   // the bars of a bedstead of iron, riveted where they cross
		vec2 r = vec2(q.x + q.y, q.x - q.y) / 1.35, f = abs(fract(r) - 0.5); float bars = 0.5 - max(f.x, f.y) - 0.085, rivet = length(vec2(0.5) - f) - 0.19; heat = 0.12; ink = mix(ink, vec3(0.80, 0.88, 1.0), i_on(rivet, px)); return i_on(min(bars, rivet), px * 1.4);
	}
	if (k == 10) {   // it presses on
		float f = fract((q.x + abs(q.y) * 0.85) / 1.5 - t * 0.6), d = (abs(f - 0.5) - 0.17) * 0.8; heat = 0.45; return i_on(d, px);
	}
	if (k == 11) {   // eyes that look about
		float w = 2.7, x = (fract(q.x / w) - 0.5) * w; vec2 c = vec2(x, q.y); float lid = max(length(c - vec2(0.0, 0.62)) , length(c + vec2(0.0, 0.62))) - 1.06; vec2 look = vec2(0.20 * sin(t * 0.7 + floor(q.x / w)), 0.0); float iris = length(c - look) - 0.27, pupil = length(c - look) - 0.12;
		ink = mix(ink, vec3(1.0, 0.95, 0.80), i_on(lid + 0.09, px)); ink = mix(ink, vec3(0.10, 0.035, 0.10), i_on(iris, px)); ink = mix(ink, vec3(1.0, 0.72, 0.16), i_on(pupil, px)); heat = 0.35; return max(i_on(lid, px), i_on(abs(q.y) - 0.045, px));
	}
	// 12: seven times heated: tongues of fire lick from the ridge out to the edge
	float a = abs(q.y), x = q.x - a * 0.9 - t * 1.5, lick = 0.5 + 0.5 * sin(x * 2.6 + sign(q.y)) , tongue = 0.24 + 0.62 * pow(lick, 1.6) + 0.10 * sin(x * 6.1 + t * 2.0); ink = mix(ink, vec3(1.0, 0.86, 0.36), i_on(a - tongue * 0.52, px * 1.5)); heat = 0.8; return i_on(a - tongue, px);
}
// s: how far along the edge that cuts. a: 0 where nothing cuts
void imbued(vec3 at, vec3 n, vec2 uv, float a, inout vec3 c, inout vec3 e, inout float ro, inout float me) {
	float s = uv.x, across = uv.y; vec2 q = vec2(-at.z, block ? (abs(n.x) > 0.7 ? at.y : at.x) : across * half_wide) / half_wide; float px = clamp(max(fwidth(q.x), fwidth(q.y)), 0.004, 1.0) * 0.75, ps = fwidth(s) + 1e-4;
	float here = smoothstep(0.045, 0.045 + ps, s) * step(0.015, a) * (block ? smoothstep(0.42, 0.42 + fwidth(across) , across) : 1.0); if (here <= 0.0) { return; }
	int k = imb.x, k2 = imb.y > 0 ? imb.y : k; float heat; vec3 body = I_BODY[k], ink = I_INK[k]; float m = i_pattern(k, q, px, TIME, body, ink, heat);
	float far = smoothstep(0.20, 0.55, px); m = mix(m, 0.45, far);   // too small to be read: only its colour is left
	float d = block ? 0.86 - across : 0.74 - abs(across), pt = fwidth(across) * 0.75 + 1e-4, rim = smoothstep(pt, -pt, d), bed = smoothstep(pt, -pt, d - 0.09) * (1.0 - far);
	float shade = clamp(dot(c, vec3(0.4)) + 0.55, 0.6, 1.15); vec3 to = mix(body, ink, m) * shade; to = mix(to, vec3(0.045, 0.012, 0.05), bed * (1.0 - rim)); to = mix(to, I_RIM[k2] * shade, rim);
	float night = 0.45 + 0.9 * dark; c = mix(c, to, here); e = e * (1.0 - here) + (ink * m * heat * (1.0 - max(rim, bed)) + I_RIM[k2] * rim * 0.55) * here * night; ro = mix(ro, 0.45, here); me *= 1.0 - here;
}
