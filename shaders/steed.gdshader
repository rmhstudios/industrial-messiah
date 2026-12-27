shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The fire that draws the chariots: a sheath round a horse of gold, its mane and tail, the spokes of the wheels, and the lamps beside the track.
// Drawn anew twelve times a second in the colours of the flaming sword: white within, gold, coral at the tongues.
// UV.x: 2 a sheath that blows backwards, 3 something that keeps its form, 10 and up a tongue as many metres long as it is over 10, rooted at the other three numbers.
// INSTANCE_CUSTOM: gait, heat (0.25 burns low), seed, load. Of a lamp: w is 1 while somebody holds the block behind it.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform bool lamp = false; uniform bool leg = false;
global uniform float dark;
varying vec3 at; varying vec3 fire;   // where in the model; how far along its tongue, what it is, heat
varying flat vec2 mood;   // seed, held
varying float over;   // how much a place looks up
void vertex() {
	float t = floor(TIME * 12.0) / 12.0, seed = lamp ? fract(float(INSTANCE_ID) * 0.618) : INSTANCE_CUSTOM.z, heat = lamp ? 0.9 : clamp(INSTANCE_CUSTOM.y, 0.0, 1.0); mood = vec2(seed, lamp ? INSTANCE_CUSTOM.w : 0.0); at = VERTEX;
	vec3 root = vec3(UV.y, UV2.x, UV2.y); float l = 0.0; if (UV.x > 9.0) {
		vec3 d = VERTEX - root; l = clamp(length(d) / (UV.x - 10.0), 0.0, 1.0); float s = seed * 40.0 + root.x * 9.0 + root.z * 7.0 + root.y * 5.0;
		float n = textureLod(noise_t, vec2(s * 0.13, t * 0.9), 0.0).r, tall = mix(0.42, 1.0, heat) * (0.74 + 0.62 * n); d *= mix(1.0, tall, smoothstep(0.0, 0.5, l));
		d += (vec3(sin(t * 9.1 + s), cos(t * 7.3 + s * 1.7), sin(t * 8.2 + s * 2.3)) * vec3(0.16, 0.13, 0.08)) * l * l * (UV.x - 10.0) * (0.5 + 0.5 * heat); VERTEX = root + d;
	} else if (UV.x < 2.5 && UV.x > 1.5) {
		float n = textureLod(noise_t, vec2(VERTEX.z * 0.9 - t * 1.3 + seed, VERTEX.y * 0.9 + VERTEX.x - t * 0.5), 0.0).r; VERTEX += NORMAL * max(n - 0.32, 0.0) * 0.11 * heat;   // never inwards, or the gold below comes through in splinters
	}
	fire = vec3(l, UV.x, heat); over = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	if (leg) {   // it swings from the shoulder, and what is below the knee trails behind
		vec3 r = normalize(MODEL_MATRIX[0].xyz), u = normalize(MODEL_MATRIX[1].xyz), f = normalize(cross(vec3(0.0, 1.0, 0.0), r)); float back = dot(u, f), a = max(back, 0.0) * 1.5 + max(-back, 0.0) * 0.25, k = -0.52;
		float w = smoothstep(k + 0.06, k - 0.06, VERTEX.y); float s_ = sin(a * w), c_ = cos(a * w); vec2 q = vec2(VERTEX.y - k, VERTEX.z); VERTEX.yz = vec2(k, 0.0) + vec2(q.x * c_ + q.y * s_, q.y * c_ - q.x * s_);
	}
}
void fragment() {
	float t = floor(TIME * 12.0) / 12.0, heat = fire.z, face = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), f; bool tongue = fire.y > 9.0;
	float n = texture(noise_t, vec2(at.z * 0.62 - t * 1.25 + mood.x, at.y * 0.85 + at.x * 0.4 - t * 0.55)).r, m = texture(noise_t, vec2(at.z * 1.9 - t * 1.9, at.y * 2.1 - at.x * 1.3 - t * 1.1 + mood.x * 3.0)).b;
	if (tongue) f = 0.92 - fire.x * 0.95 + (n - 0.45) * 0.65 + (m - 0.5) * 0.35;
	else if (fire.y > 2.5) f = 0.62 + (n - 0.45) * 0.5;
	else {   // the body: long streaks that run from the breast to the tail, bright where it is full, coral where it turns away, gold shows through
		vec2 q = vec2(at.z * 0.34 - t * 0.85 + mood.x, at.y * 1.25 + at.x * 0.9 - at.z * 0.30 + sin(at.z * 5.0 + t * 4.0) * 0.05); float s = texture(noise_t, q).r, s2 = texture(noise_t, q * vec2(2.1, 1.7) - vec2(t * 0.7, 0.0)).b;
		f = -0.02 + 0.50 * face + 0.13 * over + (s - 0.45) * 0.85 + (s2 - 0.5) * 0.40 - 0.14 * dark * heat;
	}
	f = mix(f - 0.30, f, heat); if (!tongue) f = max(f, 0.14 * max(smoothstep(0.5, 0.9, heat), step(0.5, dark)));   // burning low it tears and gold shows. At night gold would be a black hole, there it is an ember if (f < (tongue ? 0.04 : 0.10)) discard;
	vec3 c = mix(mix(vec3(0.98, 0.32, 0.22), vec3(1.0, 0.68, 0.22), smoothstep(0.05, 0.28, f)), vec3(1.0, 0.96, 0.76), smoothstep(0.36, 0.72, f * (0.75 + 0.35 * face)));
	c = mix(mix(c, vec3(1.0, 0.44, 0.30), 0.5), c, smoothstep(0.2, 0.8, heat)); if (lamp) c = mix(c, mix(vec3(1.0, 0.24, 0.20), vec3(1.0, 0.62, 0.46), smoothstep(0.35, 0.9, f)), mood.y);
	ALBEDO = c * mix(0.74, 1.12, heat) * mix(1.0, 0.46, dark);   // the eye opens at night: what glows would burn out to white
}
