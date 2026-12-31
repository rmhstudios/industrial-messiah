shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The fire that draws the chariots: a sheath round a horse of gold, sheets of flame that rise from it, its mane and tail, the spokes of the wheels, and the
// lamps beside the track. Drawn anew twelve times a second, from white gold over orange to a deep red. It moves with the horse and never with the camera.
// UV.x: 2 a sheath, 3 something that keeps its form, 5 a sheet: metres along its foot, how far up, how high; 10 and up a tongue as many metres long as it is over 10, rooted at the other three numbers.
// INSTANCE_CUSTOM: gait, heat (0.25 burns low, over 1 it flares up), seed, load. Of a lamp: w is 1 while somebody holds the block behind it.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform bool lamp = false; uniform bool leg = false;
global uniform float dark;
global uniform float signs; global uniform vec4 lamp_free; global uniform vec3 lamp_held_lo; global uniform vec3 lamp_held_hi;   // the signal lamps, see Hues
varying vec3 at; varying vec4 fire;   // where in the model; how far along its tongue, what it is, heat, how much it flares
varying flat vec2 mood;   // seed, held
void vertex() {
	float t = TIME, seed = lamp ? fract(float(INSTANCE_ID) * 0.618) : INSTANCE_CUSTOM.z, heat = lamp ? 0.9 : clamp(INSTANCE_CUSTOM.y, 0.0, 1.0), flare = lamp ? 0.0 : clamp(INSTANCE_CUSTOM.y - 1.0, 0.0, 1.0); mood = vec2(seed, lamp ? INSTANCE_CUSTOM.w : 0.0); at = VERTEX;
	float l = 0.0; if (UV.x > 9.0) {
		vec3 root = vec3(UV.y, UV2.x, UV2.y), d = VERTEX - root; l = clamp(length(d) / (UV.x - 10.0), 0.0, 1.0); float s = seed * 40.0 + root.x * 9.0 + root.z * 7.0 + root.y * 5.0;
		float n = textureLod(noise_t, vec2(s * 0.13, t * 0.9), 0.0).r, tall = mix(0.42, 1.0, heat) * (0.74 + 0.62 * n) * (1.0 + flare); d *= mix(1.0, tall, smoothstep(0.0, 0.5, l));
		d += (vec3(sin(t * 9.1 + s), cos(t * 7.3 + s * 1.7), sin(t * 8.2 + s * 2.3)) * vec3(0.16, 0.13, 0.08)) * l * l * (UV.x - 10.0) * (0.5 + 0.5 * heat); VERTEX = root + d;
	} else if (UV.x > 4.0) {   // a sheet waves like a cloth that is fast at its foot
		l = UV2.x; float n = textureLod(noise_t, vec2(UV.y * 0.5 + seed, t * 0.55 - l * 0.35), 0.0).g - 0.5; VERTEX += vec3(n * 0.9, 0.0, 0.0) * l * -UV2.y; VERTEX.y += l * -UV2.y * flare; at = vec3(UV.y, l, -UV2.y);
	} else if (UV.x < 2.5 && UV.x > 1.5) {
		float n = textureLod(noise_t, vec2(VERTEX.z * 0.9 - t * 1.3 + seed, VERTEX.y * 0.9 + VERTEX.x - t * 0.5), 0.0).r; VERTEX += NORMAL * max(n - 0.32, 0.0) * (0.10 * heat + 0.15 * flare);   // never inwards, or the gold below comes through in splinters
	}
	fire = vec4(l, UV.x, heat, flare);
	if (leg) {   // it swings from the shoulder, and what is below the knee trails behind
		vec3 r = normalize(MODEL_MATRIX[0].xyz), u = normalize(MODEL_MATRIX[1].xyz), f = normalize(cross(vec3(0.0, 1.0, 0.0), r)); float back = dot(u, f), a = max(back, 0.0) * 1.5 + max(-back, 0.0) * 0.25, k = -0.52;
		float w = smoothstep(k + 0.06, k - 0.06, VERTEX.y); float s_ = sin(a * w), c_ = cos(a * w); vec2 q = vec2(VERTEX.y - k, VERTEX.z); VERTEX.yz = vec2(k, 0.0) + vec2(q.x * c_ + q.y * s_, q.y * c_ - q.x * s_);
	}
}
// What a flame looks like that is so hot, 0 to 1. By day AgX and the pastels take a dull red for brown, and a brown horse is a wooden one: so red is as bright
// as gold here. Only what burns low goes down to an ember.
vec3 glow(float h, float heat) {
	vec3 c = mix(mix(vec3(0.10, 0.012, 0.014), vec3(2.10, 0.095, 0.032), heat), mix(vec3(0.95, 0.060, 0.020), vec3(2.75, 0.29, 0.050), heat), smoothstep(0.04, 0.28, h));
	c = mix(c, vec3(3.10, 0.90, 0.085), smoothstep(0.26, 0.42, h)); c = mix(c, vec3(3.20, 1.78, 0.20), smoothstep(0.42, 0.62, h)); return mix(c, vec3(4.80, 3.60, 1.15), smoothstep(0.62, 0.92, h));
}
// Tongues that lie on a surface like scales and run along s, each `wide` and `tall` metres: 1 in the middle of its foot, 0 round its edge.
float licks(vec2 as_, vec2 size, float run, float seed) {
	vec2 q = as_ / size; q.x += sin(q.y * 1.7 - run * 2.0 + seed * 9.0) * 0.22; float id = floor(q.x), r = fract(sin(id * 12.9898 + seed * 31.7) * 43758.5453), y = fract(q.y - run * (0.8 + 0.4 * r) + r * 7.0 + id * 0.5), x = abs(fract(q.x) - 0.5) * 2.0;
	return clamp((1.0 - y) * 1.25 - x * (0.55 + 0.9 * y), 0.0, 1.0) * smoothstep(0.0, 0.10, y);
}
void fragment() {
	float t = TIME, heat = fire.z, flare = fire.w, l = fire.x, h, cut = 1.0;
	if (fire.y > 9.0) {   // a tongue: hot at its root, torn along its end
		float n = texture(noise_t, vec2(at.z * 0.62 - t * 1.25 + mood.x, at.y * 0.85 + at.x * 0.4 - t * 0.55)).r, m = texture(noise_t, vec2(at.z * 1.9 - t * 1.9, at.y * 2.1 - at.x * 1.3 - t * 1.1 + mood.x * 3.0)).b;
		h = 0.92 - l * 0.74 + (n - 0.48) * 0.55 + (m - 0.5) * 0.40; cut = h - 0.10;
	} else if (fire.y > 4.0) {   // a sheet: tongues side by side, each narrow at its end, that run upwards
		float k = min(sqrt(0.45 / at.z), 1.0), u = (at.x + sin(l * 5.0 - t * 6.0 + at.x * 3.0) * 0.035 / k * l) * k, n = texture(noise_t, vec2(u * 1.05 + mood.x, l * 0.24 - t * 0.62)).b, m = texture(noise_t, vec2(u * 2.6 - mood.x, l * 0.45 - t * 1.15)).b;   // the higher the wider
		float f = (n - 0.5) * 2.1 + (m - 0.5) * 0.9 + 0.62; cut = f - l * (1.15 + 2.2 * (1.0 - heat)) - 0.02; h = 0.24 - 0.14 * (1.0 - k) + cut * 0.56 + (1.0 - l) * 0.10;
	} else if (fire.y > 2.5) h = 0.66 + (texture(noise_t, vec2(at.z * 0.62 - t * 1.25 + mood.x, at.y * 0.85 + at.x * 0.4)).r - 0.45) * 0.6;
	else {   // the body: white gold at the breast and the back, red underneath, and tongues that run over it up and backwards
		vec2 as_ = vec2(at.y * 0.56 - at.z * 0.83 + at.x * 0.8, at.y * 0.83 + at.z * 0.56); as_.x += (texture(noise_t, vec2(at.z * 0.5 + mood.x, at.y * 0.5 - t * 0.30)).g - 0.5) * 0.22;
		float big = licks(as_, vec2(0.21, 0.52), t * 1.7, mood.x), small = licks(as_ + 0.07, vec2(0.105, 0.27), t * 2.6, mood.x + 0.37), m = texture(noise_t, vec2(as_.x * 2.3, as_.y * 0.8 - t * 1.05 + mood.x * 3.0)).b, face = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
		vec3 breast = at - vec3(0.0, 1.22, -0.72); float base = leg ? mix(0.12, 0.46, smoothstep(-0.95, -0.05, at.y)) : at.y < 0.65 ? 0.44 : mix(0.14, 0.44, smoothstep(0.82, 1.18, at.y)) + 0.20 * exp(-dot(breast, breast) * 6.0);   // the lowest are wheels
		h = base - 0.19 + big * 0.60 + small * 0.34 + (m - 0.5) * 0.34; cut = mix(h * 0.5 + 0.5 * m - 0.34, 1.0, smoothstep(0.5, 0.9, heat));   // burning low it tears and the gold shows
		h = mix(h, 0.08, smoothstep(0.32 + 0.45 * m, 0.06, face) * 0.85);   // no pen draws round it, so its rim does: red, and never the same twice
	}
	h = mix(h * 0.55 - 0.10, h, heat) + 0.18 * flare;
	if (cut < 0.0) discard;
	vec3 c = glow(clamp(h, 0.0, 1.0), heat); if (lamp) {
		if (lamp_free.a > 0.0) c = lamp_free.rgb * mix(1.8, 3.6, smoothstep(0.35, 0.9, h)) + smoothstep(0.75, 1.0, h) * 0.4;
		c = mix(c, mix(lamp_held_lo, lamp_held_hi, smoothstep(0.35, 0.9, h)), mood.y);
		if (signs > 0.0 && mood.y > 0.5 && fract(at.y * 9.0) < 0.42) c *= 0.04;   // dark level bands across a held one
	}
	ALBEDO = c * mix(1.0, 0.25, dark); ROUGHNESS = 1.0;   // no pen draws round a flame, see ink.gdshader. The eye opens at night: what glows would burn out to white
}
