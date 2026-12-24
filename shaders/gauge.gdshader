shader_type canvas_item;
// The instruments. They move by themselves here, so a script only speaks up when a value changes.
// 0 water in a glass tube, 1 blocks of a tally, 2 spice heaped in a hopper, 3 a paper strip that a needle writes on, 4 a sunk bar
uniform int kind = 0; uniform vec2 size = vec2(60.0); uniform float value = 1.0; uniform vec4 color : source_color = vec4(1.0); uniform float parts = 10.0;
uniform float from = 0.0;   // paper: where the written part begins, 0..1
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap;
float oct(vec2 p, vec2 a, vec2 b, float c) { vec2 q = abs(p - (a + b) * 0.5) - (b - a) * 0.5; return max(max(q.x, q.y), (q.x + q.y + c) * 0.70711); }
float cap(vec2 p, vec2 a, vec2 b) { float r = (b.x - a.x) * 0.5; vec2 q = p - (a + b) * 0.5; q.y = max(abs(q.y) - (b.y - a.y) * 0.5 + r, 0.0); return length(q) - r; }
float fill(float d, float px) { return 1.0 - smoothstep(-0.5 * px, 0.5 * px, d); }
vec3 sunk(vec3 c, float d, vec2 p, vec2 a, vec2 b, float px, inout float al) {   // a hole with a shaded upper and a lit lower edge
	float t = (p.y - a.y) / (b.y - a.y); vec3 e = mix(vec3(0.015, 0.01, 0.007), vec3(0.46, 0.37, 0.27), smoothstep(0.35, 1.0, t)); float s = fill(d - 1.6, px); c = mix(c, e, s); al = max(al, s); return mix(c, vec3(0.040, 0.029, 0.021) * (0.7 + 0.9 * t), fill(d, px)); }
float ink(float x) { return sin(x * 0.61) * 0.45 + sin(x * 1.37 + 1.0) * 0.35 + sin(x * 2.9 + 2.0) * 0.28; }
void fragment() {
	vec2 p = UV * size; float px = max(fwidth(p.y), 0.4); vec3 c = vec3(0.0); float al = 0.0; vec2 a = vec2(2.0); vec2 b = size - 2.0; float g = texture(grain_t, p / 260.0).r;
	if (kind == 0) {
		float W = size.x - 14.0; a = vec2(2.0, 7.0); b = vec2(W, size.y - 7.0); float d = cap(p, a, b); float u = (p.x - a.x) / (b.x - a.x); float round_ = sqrt(max(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)));
		al = fill(d - 1.4, px); c = vec3(0.02, 0.014, 0.01); vec3 glass = mix(vec3(0.035, 0.045, 0.045), vec3(0.15, 0.18, 0.175), round_ * 0.8);
		float y = mix(b.y - 3.0, a.y + 5.0, clamp(value, 0.0, 1.0)) + sin(p.x * 0.35 + TIME * 1.7) * 0.7 + (1.0 - round_) * 1.0; float wet = smoothstep(y - 0.6, y + 0.6, p.y);
		vec3 water = color.rgb * (0.26 + 0.70 * round_) * (1.12 - 0.62 * (p.y - y) / size.y); water += vec3(0.75, 0.95, 1.0) * 0.42 * (1.0 - smoothstep(0.0, 2.0, abs(p.y - y - 1.0)));
		float bub = fract(p.y / 26.0 + TIME * 0.14); vec2 bp = vec2((u - 0.62 - 0.1 * sin(floor(p.y / 26.0 + TIME * 0.14) * 3.7)) * W, (bub - 0.5) * 26.0); water += vec3(0.4) * (1.0 - smoothstep(0.5, 1.5, abs(length(bp) - 1.5))) * smoothstep(0.0, 8.0, p.y - y);
		vec3 in_ = mix(glass, water, value > 0.002 ? wet : 0.0); in_ += vec3(1.0, 0.95, 0.85) * (0.34 * exp(-pow((u - 0.24) * 13.0, 2.0)) + 0.10 * exp(-pow((u - 0.82) * 16.0, 2.0))); c = mix(c, in_, fill(d, px));
		for (int i = 0; i < 2; i++) { float t = i == 0 ? 0.0 : size.y - 11.0; float k = oct(p, vec2(0.0, t), vec2(W + 2.0, t + 11.0), 2.5); float s = fill(k, px); al = max(al, s); vec3 cu = vec3(0.50, 0.285, 0.155) * (0.45 + 0.85 * round_) * (0.7 + 0.6 * g); cu *= 1.0 - 0.6 * (1.0 - smoothstep(0.6, 1.4, abs(p.y - t - 5.5))); c = mix(c, mix(cu, vec3(0.03, 0.02, 0.012), smoothstep(-1.3, -0.5, k)), s); }
		for (int i = 0; i <= 8; i++) { float t = mix(size.y - 14.0, 14.0, float(i) / 8.0); float l = i % 4 == 0 ? 8.0 : 4.5; float s = fill(max(abs(p.y - t) - 0.75, max(W + 4.0 - p.x, p.x - W - 4.0 - l)), px); c = mix(c, vec3(0.72, 0.62, 0.48), s); al = max(al, s); }
	} else if (kind == 1) {
		float w = (b.x - a.x) / parts; float i = clamp(floor((p.x - a.x) / w), 0.0, parts - 1.0); vec2 q0 = vec2(a.x + i * w + 1.0, a.y); vec2 q1 = vec2(a.x + (i + 1.0) * w - 1.0, b.y); float d = oct(p, q0, q1, 3.0); c = sunk(c, d, p, q0, q1, px, al);
		float k = clamp(value * parts - i, 0.0, 1.0); float dd = max(oct(p, q0 + 1.0, q1 - 1.0, 3.0), p.x - mix(q0.x, q1.x, k)); float t = (p.y - a.y) / (b.y - a.y); c = mix(c, color.rgb * (0.80 + 0.36 * g) * (1.14 - 0.42 * t) + 0.16 * (1.0 - smoothstep(0.0, 1.2, abs(p.y - a.y - 1.8))), fill(dd, px) * step(0.001, k));
	} else if (kind == 2) {
		float d = oct(p, a, b, 7.0); c = sunk(c, d, p, a, b, px, al); float u = (p.x - a.x) / (b.x - a.x); float H = b.y - a.y; float v = clamp(value, 0.0, 1.0); float heap = (1.0 - abs(u - 0.46) * 2.0) * 8.0 * (1.0 - v) * smoothstep(0.0, 0.12, v) + (texture(grain_t, vec2(u * 0.5, 0.3)).b - 0.5) * 4.0 * (1.0 - v);
		float y = b.y - v * H - heap + 1.0; float deep = p.y - y; float n = mix(texture(grain_t, p / 38.0).r, texture(grain_t, p / 95.0 + 0.4).g, 0.35); vec3 s = color.rgb * (0.62 + 0.75 * n) * mix(1.25, 0.62, clamp(deep / H, 0.0, 1.0)); s += vec3(1.0, 0.72, 0.36) * 0.38 * exp(-max(deep, 0.0) * 0.35); s += vec3(1.0, 0.8, 0.5) * 0.5 * smoothstep(0.80, 0.90, n);
		vec3 air = c + color.rgb * 0.22 * exp(-max(-deep, 0.0) * 0.16) * step(0.01, v); c = mix(c, mix(air, s, smoothstep(-0.6, 0.6, deep) * step(0.004, v)), fill(d + 1.0, px));
	} else if (kind == 3) {
		float d = oct(p, a, b, 4.0); c = sunk(c, d, p, a, b, px, al); float t = (p.y - a.y) / (b.y - a.y); float mid = (a.y + b.y) * 0.5; float run = TIME * 13.0; vec3 s = vec3(0.79, 0.68, 0.50) * (0.88 + 0.22 * texture(grain_t, vec2((p.x + run) / 300.0, p.y / 300.0)).g) * (0.80 + 0.5 * t * (1.3 - t)); s *= 0.82 + 0.18 * smoothstep(0.0, 9.0, p.x - a.x) * smoothstep(0.0, 9.0, b.x - p.x);
		float hole = length(vec2(mod(p.x + run, 13.0) - 6.5, min(p.y - a.y, b.y - p.y) - 3.6)); s = mix(s, vec3(0.10, 0.07, 0.045), fill(hole - 1.1, px) * step(size.x * from, p.x));
		float x0 = size.x * from; float X = p.x + run; float amp = (0.035 + 0.95 * value * value * (0.55 + 0.45 * sin(X * 0.043) * sin(X * 0.017 + 1.0))) * (b.y - a.y - 12.0) * 0.5; float f = ink(X * 0.55) * amp; float sl = (ink((X + 0.6) * 0.55) * amp - f) / 0.6; float e = abs(p.y - mid - f) / sqrt(1.0 + sl * sl);
		float pen = b.x - 9.0; s = mix(s, mix(vec3(0.22, 0.10, 0.045), vec3(0.62, 0.10, 0.03), smoothstep(0.6, 1.0, value)), (1.0 - smoothstep(0.5, 0.5 + 1.1 * px, e)) * step(x0, p.x) * step(p.x, pen)); float P = pen + run; float tip = mid + ink(P * 0.55) * (0.035 + 0.95 * value * value * (0.55 + 0.45 * sin(P * 0.043) * sin(P * 0.017 + 1.0))) * (b.y - a.y - 12.0) * 0.5;
		s = mix(s, vec3(0.42, 0.10, 0.04), fill(max(abs(p.y - tip) - (p.x - pen) * 0.45, max(pen - p.x, p.x - b.x)), px)); c = mix(c, s, fill(d + 0.6, px));
	} else {
		float d = oct(p, a, b, 3.0); c = sunk(c, d, p, a, b, px, al); float x = mix(a.x, b.x, clamp(value, 0.0, 1.0)); float t = (p.y - a.y) / (b.y - a.y); vec3 s = color.rgb * (0.72 + 0.56 * texture(grain_t, p / 90.0).r) * (1.22 - 0.5 * t) + color.rgb * 0.5 * exp(-(x - p.x) * 0.22); c = mix(c, s, fill(max(d + 1.0, p.x - x), px)); float w = (b.x - a.x) / parts;
		float m = abs(mod(p.x - a.x + w * 0.5, w) - w * 0.5); c *= 1.0 - 0.7 * fill(max(m - 0.7, a.y + (b.y - a.y) * 0.5 - p.y), px) * step(w * 0.5, p.x - a.x) * step(w * 0.5, b.x - p.x);
	}
	COLOR = vec4(c, al * COLOR.a);
}
