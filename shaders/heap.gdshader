shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// The waters that stand as a wall on both sides of the dry road, and heap up over the river's level. One ring of it runs round the whole road, made once by
// WonderView for the full width: `open` pushes its sides apart and together again. VERTEX.y is measured from the river's surface.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; global uniform vec4 haze : source_color; global uniform float dark;
uniform float open = 0.0; uniform float wide = 4.0; uniform float rise = 0.0;   // metres from the middle to a wall now and at last, and how much of the crest stands
uniform float shake = 0.0; uniform float blood = 0.0;                          // it is about to fall, and the plague
#include "res://shaders/current.gdshaderinc"
varying vec3 at;   // metres along the ring, height, and how deep the bed lies there
void vertex() {
	at = vec3(UV.x, VERTEX.y, UV2.y); float up = clamp(VERTEX.y + UV2.y, 0.0, 2.0) * 0.5, wave = sin(UV.x * 0.9 + TIME * 1.5) * 0.6 + sin(UV.x * 2.3 - TIME * 2.3) * 0.4;
	VERTEX.x += UV2.x * (open - wide) + sign(UV2.x) * wave * up * (0.06 + 0.22 * shake) * step(VERTEX.y, 1.5);
	if (VERTEX.y > 0.0) VERTEX.y *= rise * (1.0 + 0.22 * wave);
}
void fragment() {
	vec2 p = vec2(at.x, -at.y); float n = texture(noise_t, p * 0.02).r, t = TIME * (0.30 + 0.5 * shake) + n * 0.7, a = fract(t), b = fract(t + 0.5), k = abs(a * 2.0 - 1.0), dist = length(VERTEX);
	vec4 s = mix(strokes(p, vec2(4.0, 5.0), 0.12, -a * 3.4, floor(t) * 0.37, 1.6), strokes(p, vec2(4.0, 5.0), 0.12, -b * 3.4, floor(t + 0.5) * 0.37 + 0.21, 1.6), k);
	float close = smoothstep(16.0, 3.0, dist); if (close > 0.0) { vec4 q = mix(strokes(p, vec2(4.0, 5.0), 0.12, -a * 3.4, floor(t) * 0.61, 4.6), strokes(p, vec2(4.0, 5.0), 0.12, -b * 3.4, floor(t + 0.5) * 0.61 + 0.3, 4.6), k); s = mix(s, s * 0.42 + q * 0.58, close); }
	float low = at.y + at.z, light = smoothstep(0.55, 0.62, s.r), shade = smoothstep(0.50, 0.42, s.b), foam = smoothstep(0.42, 0.20, low + (s.g - 0.5) * 0.9) + smoothstep(0.30, 0.90, at.y + (s.g - 0.5) * 1.3) * 0.80;
	vec3 c = mix(vec3(0.19, 0.62, 0.66), vec3(0.030, 0.24, 0.45), smoothstep(-0.2, 3.6, -at.y + (n - 0.5) * 1.2)); c = mix(c, c * vec3(0.50, 0.66, 0.86), shade * 0.7); vec3 white = vec3(0.95, 1.0, 0.98);
	vec3 red = mix(vec3(0.36, 0.012, 0.035), vec3(0.86, 0.20, 0.22), clamp(light * 0.5 + foam * 0.5, 0.0, 1.0)); c = mix(mix(c, white, clamp(light * 0.36 + foam * 0.85, 0.0, 1.0)), red, blood);
	vec2 w = (s.rg - 0.5) * 0.5; ALBEDO = c; ROUGHNESS = 0.16; SPECULAR = 0.55; NORMAL = normalize(NORMAL + vec3(w, 0.0));
	EMISSION = c * 0.30 * (1.0 - dark * 0.9) * smoothstep(-5.0, 0.6, at.y) + haze.rgb * (1.0 - exp(-max(dist - 60.0, 0.0) * 0.0012)) * 0.45;   // daylight comes through it from behind
}
