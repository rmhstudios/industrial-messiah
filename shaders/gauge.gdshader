shader_type canvas_item;
// The instruments. They move by themselves here, so a script only speaks up when a value changes.
// 0 water in a glass tube, 1 blocks of a tally, 2 manna heaped in a hopper, 3 a paper strip that a needle writes on, 4 a sunk bar, 5 a tongue of flame, 6 a feather that fills from the quill
uniform int kind = 0; uniform vec2 size = vec2(60.0); uniform float value = 1.0; uniform vec4 color : source_color = vec4(1.0); uniform float parts = 10.0;
uniform float from = 0.0;   // paper: where the written part begins, 0..1
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap;
float oct(vec2 p, vec2 a, vec2 b, float c) { vec2 q = abs(p - (a + b) * 0.5) - (b - a) * 0.5; return max(max(q.x, q.y), (q.x + q.y + c) * 0.70711); }
float cap(vec2 p, vec2 a, vec2 b) { float r = (b.x - a.x) * 0.5; vec2 q = p - (a + b) * 0.5; q.y = max(abs(q.y) - (b.y - a.y) * 0.5 + r, 0.0); return length(q) - r; }
float fill(float d, float px) { return 1.0 - smoothstep(-0.5 * px, 0.5 * px, d); }
vec3 sunk(vec3 c, float d, vec2 p, vec2 a, vec2 b, float px, inout float al) {   // an empty field with a plum line round it
	float t = (p.y - a.y) / (b.y - a.y); float s = fill(d - 1.4, px); c = mix(c, vec3(0.228, 0.137, 0.286), s); al = max(al, s); return mix(c, mix(vec3(0.91, 0.87, 0.95), vec3(0.985, 0.965, 0.985), t), fill(d, px)); }
float ink(float x) { return sin(x * 0.61) * 0.45 + sin(x * 1.37 + 1.0) * 0.35 + sin(x * 2.9 + 2.0) * 0.28; }
void fragment() {
	vec2 p = UV * size; float px = max(fwidth(p.y), 0.4); vec3 c = vec3(0.0); float al = 0.0; vec2 a = vec2(2.0); vec2 b = size - 2.0; float g = texture(grain_t, p / 260.0).r;
	if (kind == 0) {
		bool small = size.y < 52.0; float W = size.x - (small ? 2.0 : 14.0); float C = small ? 7.0 : 11.0; a = vec2(2.0, C - 4.0); b = vec2(W, size.y - C + 4.0); float d = cap(p, a, b); float u = (p.x - a.x) / (b.x - a.x); float round_ = sqrt(max(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)));
		al = fill(d - 1.4, px); c = vec3(0.228, 0.137, 0.286); vec3 glass = mix(vec3(0.80, 0.86, 0.95), vec3(0.965, 0.985, 1.0), round_ * 0.8);
		float y = mix(small ? size.y - C : b.y - 3.0, small ? C : a.y + 5.0, clamp(value, 0.0, 1.0)) + sin(p.x * 0.35 + TIME * 1.7) * 0.7 + (1.0 - round_) * 1.0; float wet = smoothstep(y - 0.6, y + 0.6, p.y);
		vec3 water = color.rgb * (0.80 + 0.26 * round_) * (1.08 - 0.20 * (p.y - y) / size.y); water += vec3(0.75, 0.95, 1.0) * 0.42 * (1.0 - smoothstep(0.0, 2.0, abs(p.y - y - 1.0)));
		float bub = fract(p.y / 26.0 + TIME * 0.14); vec2 bp = vec2((u - 0.62 - 0.1 * sin(floor(p.y / 26.0 + TIME * 0.14) * 3.7)) * W, (bub - 0.5) * 26.0); water += vec3(0.4) * (1.0 - smoothstep(0.5, 1.5, abs(length(bp) - 1.5))) * smoothstep(0.0, 8.0, p.y - y);
		vec3 in_ = mix(glass, water, value > 0.002 ? wet : 0.0); in_ += vec3(1.0, 0.95, 0.85) * (0.34 * exp(-pow((u - 0.24) * 13.0, 2.0)) + 0.10 * exp(-pow((u - 0.82) * 16.0, 2.0))); c = mix(c, in_, fill(d, px));
		for (int i = 0; i < 2; i++) { float t = i == 0 ? 0.0 : size.y - C; float k = oct(p, vec2(0.0, t), vec2(W + 2.0, t + C), 2.5); float s = fill(k, px); al = max(al, s); vec3 cu = vec3(1.0, 0.84, 0.52) * (0.84 + 0.18 * round_) * (0.95 + 0.1 * g); cu *= 1.0 - 0.3 * (1.0 - smoothstep(0.6, 1.4, abs(p.y - t - C * 0.5))); c = mix(c, mix(cu, vec3(0.228, 0.137, 0.286), smoothstep(-1.3, -0.5, k)), s); }
		for (int i = 0; i <= (small ? -1 : 8); i++) { float t = mix(size.y - 14.0, 14.0, float(i) / 8.0); float l = i % 4 == 0 ? 8.0 : 4.5; float s = fill(max(abs(p.y - t) - 0.75, max(W + 4.0 - p.x, p.x - W - 4.0 - l)), px); c = mix(c, vec3(0.43, 0.345, 0.52), s); al = max(al, s); }
	} else if (kind == 1) {
		float w = (b.x - a.x) / parts; float i = clamp(floor((p.x - a.x) / w), 0.0, parts - 1.0); vec2 q0 = vec2(a.x + i * w + 1.0, a.y); vec2 q1 = vec2(a.x + (i + 1.0) * w - 1.0, b.y); float d = oct(p, q0, q1, 3.0); c = sunk(c, d, p, q0, q1, px, al);
		float k = clamp(value * parts - i, 0.0, 1.0); float dd = max(oct(p, q0 + 1.0, q1 - 1.0, 3.0), p.x - mix(q0.x, q1.x, k)); float t = (p.y - a.y) / (b.y - a.y); c = mix(c, color.rgb * (0.92 + 0.12 * g) * (1.08 - 0.12 * t) + 0.12 * (1.0 - smoothstep(0.0, 1.2, abs(p.y - a.y - 1.8))), fill(dd, px) * step(0.001, k));
	} else if (kind == 2) {
		float d = oct(p, a, b, 7.0); c = sunk(c, d, p, a, b, px, al); float u = (p.x - a.x) / (b.x - a.x); float H = b.y - a.y; float v = clamp(value, 0.0, 1.0); float heap = (1.0 - abs(u - 0.46) * 2.0) * 8.0 * (1.0 - v) * smoothstep(0.0, 0.12, v) + (texture(grain_t, vec2(u * 0.5, 0.3)).b - 0.5) * 4.0 * (1.0 - v);
		float y = b.y - v * H - heap + 1.0; float deep = p.y - y; float n = mix(texture(grain_t, p / 38.0).r, texture(grain_t, p / 95.0 + 0.4).g, 0.35); vec3 s = color.rgb * (0.86 + 0.24 * n) * mix(1.12, 0.92, clamp(deep / H, 0.0, 1.0)); s += vec3(1.0, 0.86, 0.60) * 0.18 * exp(-max(deep, 0.0) * 0.35); s += vec3(1.0, 0.95, 0.80) * 0.25 * smoothstep(0.80, 0.90, n);
		vec3 air = c - (1.0 - color.rgb) * 0.18 * exp(-max(-deep, 0.0) * 0.16) * step(0.01, v); c = mix(c, mix(air, s, smoothstep(-0.6, 0.6, deep) * step(0.004, v)), fill(d + 1.0, px));
	} else if (kind == 3) {
		float d = oct(p, a, b, 4.0); c = sunk(c, d, p, a, b, px, al); float t = (p.y - a.y) / (b.y - a.y); float mid = (a.y + b.y) * 0.5; float run = TIME * 13.0; vec3 s = vec3(1.0, 0.965, 0.89) * (0.90 + 0.22 * texture(grain_t, vec2((p.x + run) / 300.0, p.y / 300.0)).g) * (0.96 + 0.1 * t * (1.3 - t)); s *= 0.93 + 0.07 * smoothstep(0.0, 9.0, p.x - a.x) * smoothstep(0.0, 9.0, b.x - p.x);
		float hole = length(vec2(mod(p.x + run, 13.0) - 6.5, min(p.y - a.y, b.y - p.y) - 3.6)); s = mix(s, vec3(0.72, 0.62, 0.82), fill(hole - 1.1, px) * step(size.x * from, p.x));
		float x0 = size.x * from; float X = p.x + run; float amp = (0.035 + 0.95 * value * value * (0.55 + 0.45 * sin(X * 0.043) * sin(X * 0.017 + 1.0))) * (b.y - a.y - 12.0) * 0.5; float f = ink(X * 0.55) * amp; float sl = (ink((X + 0.6) * 0.55) * amp - f) / 0.6; float e = abs(p.y - mid - f) / sqrt(1.0 + sl * sl);
		float pen = b.x - 9.0; s = mix(s, mix(vec3(0.43, 0.30, 0.60), vec3(0.88, 0.20, 0.36), smoothstep(0.6, 1.0, value)), (1.0 - smoothstep(0.5, 0.5 + 1.1 * px, e)) * step(x0, p.x) * step(p.x, pen)); float P = pen + run; float tip = mid + ink(P * 0.55) * (0.035 + 0.95 * value * value * (0.55 + 0.45 * sin(P * 0.043) * sin(P * 0.017 + 1.0))) * (b.y - a.y - 12.0) * 0.5;
		s = mix(s, vec3(0.88, 0.24, 0.38), fill(max(abs(p.y - tip) - (p.x - pen) * 0.45, max(pen - p.x, p.x - b.x)), px)); c = mix(c, s, fill(d + 0.6, px));
	} else if (kind == 4) {
		float d = oct(p, a, b, 3.0); c = sunk(c, d, p, a, b, px, al); float x = mix(a.x, b.x, clamp(value, 0.0, 1.0)); float t = (p.y - a.y) / (b.y - a.y); vec3 s = color.rgb * (0.90 + 0.18 * texture(grain_t, p / 90.0).r) * (1.08 - 0.12 * t) + color.rgb * 0.15 * exp(-max(x - p.x, 0.0) * 0.22); c = mix(c, s, fill(max(d + 1.0, p.x - x), px)); float w = (b.x - a.x) / parts;
		float m = abs(mod(p.x - a.x + w * 0.5, w) - w * 0.5); c *= 1.0 - 0.35 * fill(max(m - 0.7, a.y + (b.y - a.y) * 0.5 - p.y), px) * step(w * 0.5, p.x - a.x) * step(w * 0.5, b.x - p.x);
	} else if (kind == 6) {
		float H = size.y - 5.0, y = clamp((size.y - 2.5 - p.y) / H, 0.0, 1.0); float bow = (y - 0.35) * (y - 0.35) * size.x * 0.34 - size.x * 0.05; float x = p.x - size.x * 0.46 - bow;   // a little bent, as they are
		float vane = smoothstep(0.13, 0.30, y) * sqrt(max(1.0 - pow(max(y - 0.30, 0.0) / 0.70, 2.6), 0.0)); float side = x < 0.0 ? 0.30 : 0.42; float r = size.x * side * vane; float barb = (p.y + abs(x) * 1.1) / H;
		float split = smoothstep(0.012, 0.0, abs(barb - 0.52) - 0.008 * step(0.0, x)) * step(0.0, x) + smoothstep(0.012, 0.0, abs(barb - 0.70) - 0.006 * step(x, 0.0)) * step(x, 0.0); r *= 1.0 - 0.45 * split;
		float d = max(abs(x) - r, max(-(y - 0.13), y - 1.0) * H); float quill = max(abs(x) - mix(1.7, 0.7, y), max(p.y - size.y + 2.5, 4.0 - p.y)); float any = min(d, quill); al = fill(any - 1.4, px); c = vec3(0.228, 0.137, 0.286);
		float full = smoothstep(-0.012, 0.012, clamp(value, 0.0, 1.0) * 1.02 - (1.0 - barb)); vec3 s = mix(vec3(0.93, 0.89, 0.96), color.rgb * vec3(1.0, 0.92, 0.74), full); s *= 0.93 + 0.10 * sin(barb * H * 1.9) + 0.06 * (g - 0.5); s = mix(s, s * vec3(0.93, 0.82, 0.62), full * 0.55 * smoothstep(0.35, 1.0, abs(x) / max(r, 0.5)));
		c = mix(c, s, fill(d, px)); c = mix(c, vec3(0.43, 0.30, 0.42), fill(quill, px) * 0.85);
	} else {   // small at rest, tall and wide with the voice
		float v = clamp(value, 0.0, 1.0), H = (size.y - 3.0) * mix(0.50, 0.94, v), W = size.x * mix(0.27, 0.42, v), y = (size.y - 1.5 - p.y) / H; float sway = (sin(TIME * 3.1 + y * 2.6) * 0.6 + sin(TIME * 5.3 - y * 4.1) * 0.4) * y * y * size.x * 0.10;
		float r = W * sqrt(max(y, 0.0)) * 2.3 * pow(max(1.0 - y, 0.0), 0.85), x = abs(p.x - size.x * 0.5 - sway + (g - 0.5) * 1.2), d = max(x - r, max(-y, y - 0.96) * H); float in_ = clamp(1.0 - x / max(r, 0.1), 0.0, 1.0) * smoothstep(1.0, 0.25, y);
		al = fill(d - 1.2, px); vec3 f = mix(color.rgb, vec3(1.0, 0.97, 0.86), smoothstep(0.30, 0.85, in_)); f = mix(f, color.rgb * vec3(1.0, 0.86, 0.70), smoothstep(0.45, 1.0, y) * 0.6); c = mix(vec3(0.62, 0.40, 0.30), f, fill(d, px));
	}
	COLOR = vec4(c, al * COLOR.a);
}
