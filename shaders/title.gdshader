shader_type canvas_item;
// Title backdrop: an eclipse in haze over slow moving dune ridges. One full screen quad.
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
// Dunes have long windward faces and short sharp crests, so each octave is a skewed ridge.
float crest(float x) { float f = fract(x); return f < 0.68 ? smoothstep(0.0, 0.68, f) : 1.0 - smoothstep(0.68, 1.12, f) * 1.0; }
float ridge(float x, float s, float o) { return crest(x * s + o + 0.13 * sin(x * s * 3.1 + o * 9.0)) * 0.6 + crest(x * s * 2.37 + o * 4.7) * 0.28 + sin(x * s * 1.3 + o * 7.0) * 0.12; }
void fragment() {
	vec2 a = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0); vec2 p = (UV - vec2(0.5, 0.0)) * a; float t = TIME * 0.0035;
	vec3 c = mix(vec3(0.36, 0.30, 0.265), vec3(0.84, 0.65, 0.45), smoothstep(0.0, 0.72, UV.y));
	vec2 s = p - vec2(0.0, 0.33); float r = length(s); c += vec3(0.42, 0.30, 0.18) * exp(-r * 4.2);
	c = mix(c, vec3(0.98, 0.90, 0.76), smoothstep(0.202, 0.199, r) * 0.55); c = mix(c, vec3(0.13, 0.09, 0.065), smoothstep(0.1845, 0.182, length(s - vec2(0.012, -0.006))) * 0.30);
	for (int i = 0; i < 6; i++) {
		float k = float(i) / 5.0; float sc = mix(1.9, 0.62, k); float o = 0.31 + k * 2.9 + t * (0.4 + k * 2.4); float h = 0.635 + k * 0.215 - (ridge(p.x, sc, o) - 0.4) * (0.045 + 0.10 * k); float e = UV.y - h;
		vec3 far = vec3(0.77, 0.57, 0.38); vec3 near = vec3(0.105, 0.066, 0.042); vec3 d = mix(far, near, pow(k, 0.62));
		float rip = texture(noise_t, vec2(p.x * 0.5 + t * k, e * 5.0 + k)).r - 0.5; d *= 1.0 + rip * 0.13 * smoothstep(0.0, 0.05, e);
		d = mix(d, vec3(0.90, 0.68, 0.45), exp(-max(e, 0.0) * 22.0) * 0.30 * (1.0 - k * 0.55)); d *= 1.0 - smoothstep(0.0, 0.30, e) * 0.35;
		c = mix(c, d, smoothstep(0.0, 0.0020, e));
	}
	c *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.7; c += (fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 37.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.02; COLOR = vec4(c, 1.0);
}
