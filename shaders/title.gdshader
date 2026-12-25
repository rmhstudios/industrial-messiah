shader_type canvas_item;
// Title backdrop: an eclipse in haze over slow moving dune ridges, with leaning towers of masonry standing in the sand. One full screen quad.
uniform float gone = 0.0;   // the real desert behind it is ready
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
// Dunes have long windward faces and short sharp crests, so each octave is a skewed ridge.
float crest(float x) { float f = fract(x); return f < 0.68 ? smoothstep(0.0, 0.68, f) : 1.0 - smoothstep(0.68, 1.0, f); }
float ridge(float x, float s, float o) { return crest(x * s + o + 0.13 * sin(x * s * 3.1 + o * 9.0)) * 0.6 + crest(x * s * 2.37 + o * 4.7) * 0.28 + sin(x * s * 1.3 + o * 7.0) * 0.12; }
/// Masses of masonry that lean inwards, one behind the other: four on each side, the lowest in front. `far` is what the haze takes.
vec3 keep(vec3 c, vec2 p, float x, float s, float far, float px) {
	vec3 dark = mix(vec3(0.24, 0.165, 0.11), vec3(0.80, 0.625, 0.44), far); vec3 lit = mix(vec3(0.60, 0.43, 0.28), vec3(0.89, 0.71, 0.50), far); float side = -sign(x);
	for (int i = 0; i < 4; i++) {
		float bx = x + side * s * vec4(-0.02, 0.27, -0.30, 0.04)[i]; float w = s * vec4(0.25, 0.20, 0.26, 0.56)[i]; float top = 0.66 - s * vec4(0.98, 0.66, 0.50, 0.20)[i]; float down = p.y - top; float hw = w * mix(vec4(0.62, 0.60, 0.72, 0.90)[i], 1.0, clamp(down / (0.70 - top), 0.0, 1.2));
		float u = (p.x - bx) / hw; float d = max((abs(u) - 1.0) * hw, -down); if (d > px) continue;
		float ribs = vec4(3.0, 2.0, 3.0, 7.0)[i]; float r = abs(fract(u * ribs * 0.5 + 0.5) - 0.5) * 2.0; float face = smoothstep(-1.05, 1.0, u * side); vec3 q = mix(dark, lit, face * 0.72);
		q = mix(q, dark, (1.0 - smoothstep(0.10, 0.16, r)) * 0.55 * smoothstep(0.10 * s, 0.13 * s, down)); q = mix(q, lit * 1.10, (1.0 - smoothstep(0.0, 0.007, down)) * 0.85); q = mix(q, dark, (1.0 - smoothstep(0.0, 0.004, abs(down - 0.095 * s))) * 0.8);
		float slit = step(abs(u - side * vec4(0.0, 0.5, 0.0, 0.0)[i]), 0.045) * step(0.20 * s, down) * step(down, 0.31 * s); if (i < 3) q = mix(q, i == 1 ? dark * 0.6 : vec3(1.0, 0.72, 0.36), slit * (1.0 - far * 0.55));
		q = mix(q, vec3(0.90, 0.71, 0.49), smoothstep(0.42, 0.72, p.y) * 0.55); c = mix(c, q, 1.0 - smoothstep(-px, px, d));
	}
	return c;
}
void fragment() {
	vec2 a = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0); vec2 p = (UV - vec2(0.5, 0.0)) * a; float t = TIME * 0.0035;
	vec3 c = mix(vec3(0.60, 0.515, 0.42), vec3(0.92, 0.735, 0.52), smoothstep(0.0, 0.66, UV.y));
	vec2 s = p - vec2(0.0, 0.33); float r = length(s); c += vec3(0.20, 0.16, 0.10) * exp(-r * 3.4);
	c = mix(c, vec3(1.0, 0.945, 0.82), smoothstep(0.252, 0.2495, r) * 0.80); c = mix(c, vec3(0.985, 0.87, 0.68), smoothstep(0.236, 0.2335, length(s - vec2(0.012, -0.006))) * 0.75);   // a pale moon almost covers the sun
	float px = SCREEN_PIXEL_SIZE.y; c = keep(c, p, 0.36, 0.17, 0.86, px); c = keep(c, p, -0.44, 0.24, 0.76, px); c = keep(c, p, 0.74, 0.50, 0.30, px); c = keep(c, p, -0.84, 0.40, 0.45, px);
	for (int i = 0; i < 6; i++) {
		float k = float(i) / 5.0; float sc = mix(1.9, 0.62, k); float o = 0.31 + k * 2.9 + t * (0.4 + k * 2.4); float h = 0.635 + k * 0.215 - (ridge(p.x, sc, o) - 0.4) * (0.045 + 0.10 * k); float e = UV.y - h;
		vec3 far = vec3(0.77, 0.57, 0.38); vec3 near = vec3(0.105, 0.066, 0.042); vec3 d = mix(far, near, pow(k, 0.62));
		float rip = texture(noise_t, vec2(p.x * 0.5 + t * k, e * 5.0 + k)).r - 0.5; d *= 1.0 + rip * 0.13 * smoothstep(0.0, 0.05, e);
		d = mix(d, vec3(0.90, 0.68, 0.45), exp(-max(e, 0.0) * 22.0) * 0.30 * (1.0 - k * 0.55)); d *= 1.0 - smoothstep(0.0, 0.30, e) * 0.35;
		c = mix(c, d, smoothstep(0.0, 0.0020, e));
	}
	c *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.7; c += (fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 37.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.02; COLOR = vec4(c, 1.0 - gone);
}
