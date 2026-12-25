shader_type canvas_item;
// The seat under the old tree, drawn by the game itself (tools/trailer/shots.gd, eden_throne). It drifts a little and petals fall.
uniform float gone = 0.0;   // the living garden behind it is ready
uniform sampler2D art : source_color, filter_linear; uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
vec4 petals(vec2 p, float px, float s, float speed, float seed) {
	p *= s; p.y -= TIME * speed; p.x += TIME * speed * 0.45 + sin(p.y * 0.7 + seed) * 0.35; vec2 id = floor(p), f = fract(p) - 0.5; float r = fract(sin(dot(id + seed, vec2(12.99, 78.23))) * 43758.5); if (r > 0.20) { return vec4(0.0); }
	float a = r * 90.0 + TIME * (0.6 + r * 3.0); f += (vec2(fract(r * 57.0), fract(r * 131.0)) - 0.5) * 0.5; f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f; f.y *= 1.7 + sin(TIME * 1.7 + r * 60.0) * 0.6; float d = length(f) + f.x * 0.25; float w = s * 1.5 * px;
	return vec4(mix(vec3(0.62, 0.30, 0.46), mix(vec3(1.0, 0.60, 0.73), vec3(1.0, 0.82, 0.88), fract(r * 311.0)), smoothstep(0.085 + w, 0.085, d)), smoothstep(0.098 + w, 0.098, d));
}
void fragment() {
	float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, has = 16.0 / 9.0; vec2 u = UV - 0.5; if (asp > has) { u.y *= has / asp; } else { u.x *= asp / has; } u = u * (0.955 + 0.012 * sin(TIME * 0.09)) + 0.5 + vec2(sin(TIME * 0.07), cos(TIME * 0.05)) * 0.010;
	vec3 c = texture(art, vec2(1.0 - u.x, u.y)).rgb; vec2 p = (UV - 0.5) * vec2(asp, 1.0); vec4 a = petals(p, SCREEN_PIXEL_SIZE.y, 5.0, 0.22, 3.0); c = mix(c, a.rgb, a.a); a = petals(p + 0.3, SCREEN_PIXEL_SIZE.y, 8.0, 0.30, 9.0); c = mix(c, a.rgb, a.a * 0.9); COLOR = vec4(c, 1.0 - gone);
}
