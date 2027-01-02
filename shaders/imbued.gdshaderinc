// What an imbuement does to a blade: its pattern is cut into the flat as grooves, with its light at the bottom of them. The blade stays what it is made of.
// Set into the surface of the weapons, see arms.gdshader. The first imbuement is the pattern, the second the groove along the edge. Numbers as in Data.IMBUE.
// Nothing that is cut moves. Only the light in it does.
uniform float half_wide = 0.045;    // half the width of the blade in metres: what the patterns are measured in
uniform bool block = false;    // a hammer's head: its pattern runs over the face as well
uniform vec3 smooth_ : source_color = vec3(0.70, 0.71, 0.80);   // what it is cut into, ground smooth for it
varying flat ivec2 imb;
const vec3 I_INK[13] = vec3[13](vec3(0.0), vec3(1.0, 0.27, 0.02), vec3(0.22, 0.78, 1.0), vec3(1.0, 0.76, 0.10), vec3(0.02, 0.66, 0.74), vec3(1.0, 0.50, 0.02), vec3(1.0, 0.25, 0.42), vec3(0.52, 0.10, 0.90), vec3(1.0, 0.82, 0.34), vec3(0.22, 0.36, 0.95), vec3(1.0, 0.09, 0.16), vec3(1.0, 0.64, 0.05), vec3(1.0, 0.20, 0.01));
float i_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float i_seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
// How far it is to the lip of the nearest groove, below 0 inside. q: along the blade and across, in halves of its width.
float i_cut(int k, vec2 q) {
	if (k == 1) {   // cracks as of a crust over embers
		vec2 g = q * vec2(0.85, 1.05), c = floor(g), f = fract(g); float a = 9.0, b = 9.0;
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) { vec2 o = vec2(float(i), float(j)); vec2 h = vec2(i_hash(c + o), i_hash(c + o + 17.0)); float d = length(o + h - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; } }
		return (b - a) * 0.6 - 0.075;
	}
	if (k == 2) {   // a feather of ice along the ridge
		float a = abs(q.y), s = (q.x - a * 0.95) / 0.72, n = floor(s), f = (fract(s) - 0.5) * 0.72, len = 0.50 + 0.30 * i_hash(vec2(n, sign(q.y))); return min(a - 0.055, max(abs(f) * 0.74 - 0.10 * (1.15 - a / len), a - len));
	}
	if (k == 3) {   // a vein of lightning
		float x = q.x / 0.85, i = floor(x); vec2 a = vec2(i, (i_hash(vec2(i, 3.0)) - 0.5) * 1.05), b = vec2(i + 1.0, (i_hash(vec2(i + 1.0, 3.0)) - 0.5) * 1.05); float d = i_seg(vec2(x, q.y), a, b) - 0.075, h = i_hash(vec2(i, 8.0)); vec2 m = mix(a, b, 0.45);
		if (h > 0.35) { d = min(d, i_seg(vec2(x, q.y), m, m + vec2(0.45, h > 0.7 ? 0.42 : -0.42)) - 0.05); } return d;
	}
	if (k == 4) { float d = 9.0; for (int i = 0; i < 3; i++) { float fi = float(i); d = min(d, abs(q.y - (fi - 1.0) * 0.42 - 0.12 * sin(q.x * 1.9 + fi * 0.6)) - 0.062); } return d; }   // three waves side by side
	if (k == 5) { vec2 g = q * 1.05, r = vec2(1.0, 1.7320508), h = r * 0.5, a = mod(g, r) - h, b = mod(g - h, r) - h, c = abs(dot(a, a) < dot(b, b) ? a : b); return 0.5 - max(dot(c, normalize(r)), c.x) - 0.062; }   // a comb
	if (k == 6) {   // almond blossom on its twig, in outline
		float w = 2.1, i = floor(q.x / w), x = (fract(q.x / w) - 0.5) * w, s = mod(i, 2.0) * 2.0 - 1.0; vec2 c = vec2(x, q.y - s * 0.12); float r = length(c), a = atan(c.y, c.x) + i * 1.3, petal = r - (0.32 + 0.26 * sqrt(abs(cos(a * 2.5))));
		float twig = max(abs(q.y + 0.20 * sin(q.x * 3.14159 / w + 1.57)) - 0.045, 0.06 - petal), bud = length(vec2(abs(x) - w * 0.5, q.y - 0.05)) - 0.15; return min(min(abs(petal) * 0.8 - 0.052, r - 0.12), min(twig, bud));
	}
	if (k == 7) {   // bowls, as if gall had eaten them out
		float d = 9.0; for (int i = -1; i <= 1; i++) for (int j = 0; j < 2; j++) { float n = floor(q.x / 0.8) + float(i), h = i_hash(vec2(n, float(j))); d = min(d, length(q - vec2((n + h) * 0.8, (float(j) - 0.5) * 0.78 + 0.18 * sin(h * 20.0))) - 0.08 - 0.19 * i_hash(vec2(n, float(j) + 9.0))); } return d;
	}
	if (k == 8) {   // stars of four points
		float d = 9.0; for (int j = 0; j < 2; j++) { float w = j == 0 ? 1.7 : 1.1, x = q.x / w + float(j) * 0.37, i = floor(x), h = i_hash(vec2(i, float(j) + 3.0)), size = j == 0 ? 0.62 : 0.28; vec2 c = vec2((fract(x) - 0.5) * w, q.y - (h - 0.5) * (j == 0 ? 0.45 : 1.0)), a = abs(c) / size; d = min(d, (sqrt(a.x) + sqrt(a.y) - 1.0) * size * 0.42); } return d;
	}
	if (k == 9) { vec2 r = vec2(q.x + q.y, q.x - q.y) / 1.35, f = abs(fract(r) - 0.5); return min((0.5 - max(f.x, f.y)) * 0.95 - 0.055, length(vec2(0.5) - f) * 0.95 - 0.15); }   // bars of iron, riveted where they cross
	if (k == 10) { return (abs(fract((q.x + abs(q.y) * 0.85) / 1.2) - 0.5) * 1.2 - 0.15) * 0.76; }   // arrowheads
	if (k == 11) {   // eyes, one after the other on a line
		float w = 2.7, x = (fract(q.x / w) - 0.5) * w; vec2 c = vec2(x, q.y); float lid = max(length(c - vec2(0.0, 0.62)), length(c + vec2(0.0, 0.62))) - 1.10, r = length(c); return min(min(abs(lid) - 0.055, max(abs(q.y) - 0.045, -lid)), min(abs(r - 0.27) - 0.045, r - 0.11));
	}
	float a = abs(q.y), x = q.x - a * 0.9, lick = 0.5 + 0.5 * sin(x * 2.6 + sign(q.y)), tongue = 0.16 + 0.60 * pow(lick, 1.6);   // 12: tongues of fire that lick from the ridge to the edge
	return min(abs(a - tongue) * 0.6 - 0.055, a - 0.05);
}
// How bright the light in the grooves is here, about 1.
float i_light(int k, vec2 q, float t) {
	if (k == 1 || k == 12) { return 0.85 + 0.30 * sin(t * (k == 1 ? 1.9 : 5.0) + q.x * 0.9) + 0.15 * sin(t * 3.7 - q.x * 2.1); }
	if (k == 2) { return 0.80 + 0.9 * pow(max(sin(q.x * 0.6 - t * 1.3), 0.0), 12.0); }
	if (k == 3) { float n = floor(t * 9.0); return 0.75 + 1.1 * step(0.72, i_hash(vec2(n, 4.0))) * smoothstep(2.5, 0.0, abs(q.x - 20.0 * i_hash(vec2(n, 7.0)))); }
	if (k == 4) { return 0.85 + 0.55 * sin(q.x * 1.3 - t * 3.0 + floor(q.y * 2.4 + 0.5) * 1.9); }
	if (k == 8) { return 0.85 + 0.45 * sin(t * 2.2 + 30.0 * i_hash(vec2(floor(q.x / 1.1), 3.0))); }
	if (k == 9) { return 0.80; }
	if (k == 10) { return 0.55 + 0.95 * pow(0.5 + 0.5 * sin(q.x * 0.9 - t * 4.0), 3.0); }
	return 0.90 + 0.25 * sin(t * 1.4 + q.x * 0.8);
}
// uv: how far along the edge that cuts, and across. a: 0 where nothing cuts. tilt: how the surface leans here, in the space of the model
void imbued(vec3 at, vec3 n, vec2 uv, float a, inout vec3 c, inout vec3 e, inout float ro, inout float me, out vec3 tilt) {
	tilt = vec3(0.0); float s = uv.x, across = uv.y; bool face = block && abs(n.x) > 0.7; vec2 q = vec2(-at.z, block ? (face ? at.y : at.x) : across * half_wide) / half_wide; float px = clamp(max(fwidth(q.x), fwidth(q.y)), 0.004, 1.0) * 0.75;
	float here = smoothstep(0.045, 0.045 + fwidth(s) + 1e-4, s) * step(0.015, a) * (block ? smoothstep(0.42, 0.42 + fwidth(across), across) : 1.0); if (here <= 0.0) { return; }
	int k = imb.x, k2 = imb.y > 0 ? imb.y : k; float flat_ = block ? 1.0 : smoothstep(0.80, 0.80 - fwidth(across), abs(across));
	c = mix(c, smooth_ * clamp(dot(c, vec3(0.45)) + 0.55, 0.70, 1.05), here * flat_ * 0.85);   // ground smooth, so that verse and grain do not run through it
	// the pattern keeps clear of the groove along the edge
	float room = block ? 9.0 : (0.66 - abs(across)), line = block ? 9.0 : abs(abs(across) - 0.76) - 0.045; float d = max(i_cut(k, q) - 0.018, -room), all = min(d, line); vec3 ink = line < d ? I_INK[k2] : I_INK[k];
	const float NEAR_ = 0.02; vec2 g = line < d ? vec2(0.0, sign(across) * sign(abs(across) - 0.76)) : clamp(vec2(i_cut(k, q + vec2(NEAR_, 0.0)), i_cut(k, q + vec2(0.0, NEAR_))) / NEAR_ - i_cut(k, q) / NEAR_, vec2(-1.4), vec2(1.4));
	float far = smoothstep(0.10, 0.30, px), in_ = smoothstep(px, -px, all), floor_ = smoothstep(0.026 - px, 0.046 + px, -all), wall = in_ * (1.0 - floor_);
	vec3 along = vec3(0.0, 0.0, -1.0), over = face ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0); tilt = -(along * g.x + over * g.y) * wall * 1.5 * here * (1.0 - far);
	float up = clamp((mat3(bx, by, bz) * tilt).y * 0.9, -1.0, 1.0), lit = line < d ? 0.85 : i_light(k, q, TIME), night = 0.75 + 0.9 * dark;
	vec3 deep = ink * 0.55, hot = mix(ink, vec3(1.0), 0.62 * smoothstep(0.045, 0.095, -all)); float spill = exp(-max(all, 0.0) * 13.0) * (1.0 - in_);
	vec3 to = mix(c * (1.0 + 0.10 * spill), c * max(0.16 + 0.70 * up, 0.03), wall); to = mix(to, deep, floor_); to = mix(to, mix(c, ink, 0.42), far);
	c = mix(c, to, here); e = e * (1.0 - here) + (hot * floor_ * 2.0 * lit + ink * wall * 0.16 * lit + ink * spill * 0.20 * lit) * here * (1.0 - far) * night + ink * far * 0.20 * here * night; ro = mix(ro, 0.42, here); me *= 1.0 - here * max(in_, 0.7);
}
