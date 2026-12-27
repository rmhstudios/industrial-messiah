shader_type canvas_item;
// The menu: one painting that moves, and nothing else to draw. `art` is the whole picture, `sky_t` the same view with only the sky, both by
// tools/trailer/still.gd. `cut_t` says what lies before the sky: red how much, green how far it sways, blue where the grass is. See tools/trailer/title.py.
uniform sampler2D art : source_color, filter_linear, repeat_disable; uniform sampler2D sky_t : source_color, filter_linear, repeat_disable; uniform sampler2D cut_t : filter_linear, repeat_disable; uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform vec2 seat = vec2(0.7227, 0.694);   // the small sun on the back of the throne, for the light round it
const float HAS = 16.0 / 9.0;
vec4 petals(vec2 p, float px, float s, float speed, float seed) {
	p *= s; p.y -= TIME * speed; p.x += TIME * speed * 0.45 + sin(p.y * 0.7 + seed) * 0.35; vec2 id = floor(p), f = fract(p) - 0.5; float r = fract(sin(dot(id + seed, vec2(12.99, 78.23))) * 43758.5); if (r > 0.10) { return vec4(0.0); }
	float a = r * 90.0 + TIME * (0.6 + r * 3.0); f += (vec2(fract(r * 57.0), fract(r * 131.0)) - 0.5) * 0.5; f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f; f.y *= 1.7 + sin(TIME * 1.7 + r * 60.0) * 0.6; float d = length(f) + f.x * 0.25; float w = s * 1.0 * px;
	return vec4(mix(vec3(0.86, 0.46, 0.60), mix(vec3(1.0, 0.60, 0.73), vec3(1.0, 0.82, 0.88), fract(r * 311.0)), smoothstep(0.085 + w, 0.085, d)), smoothstep(0.098 + w, 0.098, d));
}
// Strokes travel along a slow wind. Two copies take turns, each fades while it jumps back.
vec3 sky(vec2 u) {
	vec2 q = u * vec2(HAS, 1.0); vec2 n = textureLod(noise_t, q * 0.55 + 0.13, 2.0).rg - 0.5; vec2 wind = vec2(-1.0, 0.10) * 0.020 + n * 0.030; float t = TIME * 0.085 + textureLod(noise_t, q * 0.35, 2.0).b * 1.4; vec2 k = fract(vec2(t, t + 0.5));
	vec3 a = texture(sky_t, u + wind * (k.x - 0.5)).rgb, b = texture(sky_t, u + wind * (k.y - 0.5) + vec2(0.004, -0.003)).rgb; float w = smoothstep(0.2, 0.8, abs(k.x - 0.5) * 2.0); return mix(a, b, w);
}
void fragment() {
	float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x; vec2 u = UV - 0.5; if (asp > HAS) { u.y = (u.y - 0.5) * HAS / asp + 0.5; } else { u.x = (u.x - 0.5) * asp / HAS + 0.5; }   // a wide screen loses sky, a narrow one the left
	u = u * 0.944 + vec2(0.510, 0.5) + vec2(sin(TIME * 0.07), cos(TIME * 0.05)) * 0.004;
	vec2 q = u * vec2(HAS, 1.0); vec3 k = texture(cut_t, u).rgb; vec2 n = textureLod(noise_t, q * 1.6 + vec2(TIME * 0.021, TIME * 0.013), 1.0).rg - 0.5; float gust = 0.55 + 0.45 * sin(TIME * 0.31 + q.x * 1.7);
	vec2 sway = vec2(sin(TIME * 0.62 + q.y * 5.0 + q.x * 2.0) * 0.0021, sin(TIME * 0.83 + q.x * 6.0) * 0.0011) * gust + n * 0.0050; float wave = sin(q.x * 9.0 - TIME * 0.9 + n.x * 9.0) * 0.5 + 0.5;
	vec2 o = u + sway * k.g + vec2(n.x * 0.004 + (wave - 0.5) * 0.0016, n.y * 0.0012) * k.b; vec3 c = texture(art, o).rgb; float land = texture(cut_t, o).r; c *= 1.0 + (wave * wave - 0.35) * 0.075 * k.b;
	c = mix(sky(u), c, land); float away = length((u - seat) * vec2(HAS, 1.0)); c += vec3(1.0, 0.82, 0.46) * exp(-away * away * 300.0) * (0.12 + 0.08 * sin(TIME * 0.9));
	vec2 p = (UV - 0.5) * vec2(asp, 1.0); vec4 a = petals(p, SCREEN_PIXEL_SIZE.y, 8.0, 0.30, 3.0); c = mix(c, a.rgb, a.a); a = petals(p + 0.3, SCREEN_PIXEL_SIZE.y, 12.5, 0.40, 9.0); c = mix(c, a.rgb, a.a * 0.9); COLOR = vec4(c, 1.0);
}
