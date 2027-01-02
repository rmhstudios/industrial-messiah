// What is seen in a vision: light in the shape of things. How it is painted, shared by vision.gdshader and vision_bones.gdshader.
uniform vec3 tone : source_color = vec3(1.0, 0.76, 0.30);
uniform vec3 edge : source_color = vec3(1.0, 0.95, 0.74);
uniform vec3 deep : source_color = vec3(0.62, 0.24, 0.20);   // times `tone`: the side that is turned away, so that a shape can be read
uniform float body = 0.34;       // how much of the world it hides where one looks straight at it
uniform float power = 1.0;
uniform float dim = 1.0;         // against how wide the eye stands open
uniform float fore = 0.0;        // above 0: nothing of the world stands before it, as if it hung nine metres off and nearer
uniform float fade = 1.0;        // of the whole vision
uniform float metal = 0.0;       // 0: gives light itself, 1: gleams like cast metal under a sky
uniform float grit = 0.0;        // unbaked clay
uniform float show = 1.0;        // 0: nothing of it is there yet, 1: all
uniform vec4 along = vec4(0.0);  // xyz: which way it appears, in its own metres, w: over how many. 0: everywhere at once
uniform float from = 0.0;
uniform float grain = 1.0;       // how many flecks a metre it breaks up into
uniform vec4 thin = vec4(0.0);   // xyz: which way it thins out into nothing, w: over how many metres, from `thin_at`
uniform float thin_at = 0.0;
uniform vec3 off = vec3(0.0);    // where a piece lay in the whole, so that it keeps its paint
uniform vec4 haze : source_color = vec4(0.0); uniform vec2 haze_up = vec2(0.0, 24.0);   // what lies in the air before something tall and far: its colour, how much at the foot, between which heights of the world
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
vec4 before(vec4 c, mat4 m) { vec4 q = m * vec4(0.0, 0.0, -9.0, 1.0); c.z += c.w * q.z / q.w * fore; return c; }   // the order among themselves stays
varying vec3 at; varying float tall; varying float own; varying float seed;
void fragment() {
	vec3 a = at + off; float n = texture(noise_t, a.xy * 0.21 * grain + a.z * 0.17 * grain + seed).r * 0.62 + texture(noise_t, a.zy * 0.47 * grain + a.x * 0.31 * grain + seed).r * 0.38; float m = n; n = clamp((n - 0.25) * 2.0, 0.0, 1.0);
	float s = show * own; float gone = along.w > 0.0 ? (dot(a, along.xyz) - from) / along.w + 0.12 * (n - 0.5) - s * 1.12 + 0.06 : n * 0.94 + 0.03 - s;
	if (gone > 0.0) discard;
	float seam = smoothstep(along.w > 0.0 ? -0.05 : -0.10, 0.0, gone) * step(s, 0.999), sky = mix(0.45, 1.0, COLOR.r), hollow = 1.0 - 0.45 * COLOR.b;
	vec3 N = normalize(NORMAL), L = normalize(vec3(-0.55, 0.45, 0.55)); float f = 1.0 - clamp(abs(dot(N, VIEW)), 0.0, 1.0), rim = pow(f, 1.7);
	float wave = smoothstep(0.42, 0.75, texture(noise_t, vec2(a.x + a.z, a.y - TIME * 0.55) * 0.16 * grain + seed).r);
	vec3 q = normalize((INV_VIEW_MATRIX * vec4(N, 0.0)).xyz), w = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, normalize(N + 0.10 * metal * (m - 0.5))), 0.0)).xyz);
	float lit = smoothstep(-0.15, 1.05, dot(N, L) + 0.25 * q.y) * sky; vec3 light = mix(mix(tone * deep, tone, lit), edge, clamp(pow(f, 2.6) * 0.95 + seam, 0.0, 1.0)) * (0.84 + 0.45 * rim + 0.18 * wave) * mix(1.0, hollow, 0.7);
	// a dark ground below, a bright line where it meets the sky, and the sky: that is how one tells silver from grey wool
	float band = 0.10 + 0.55 * smoothstep(-0.12, 0.10, w.y) * (1.0 - 0.45 * smoothstep(0.12, 0.55, w.y)) + 0.35 * smoothstep(0.5, 0.95, w.y); vec3 cast = mix(tone * deep * 0.75, tone * 1.10, clamp(band * 0.75 + lit * 0.45, 0.0, 1.0)) * sky * hollow + edge * (pow(max(dot(reflect(-VIEW, N), L), 0.0), 26.0) * 0.95 + pow(f, 4.0) * 0.45);
	vec3 clod = mix(tone * deep, tone, clamp(lit * 0.9 + 0.1, 0.0, 1.0)) * hollow * (0.62 + 0.62 * smoothstep(0.30, 0.62, m)) * (1.0 - 0.55 * smoothstep(0.035, 0.0, abs(m - 0.47)));
	ALBEDO = (mix(mix(light, cast, metal), clod, grit) + edge * seam * 1.2) * power * dim; ALBEDO = mix(ALBEDO, haze.rgb * dim, haze.a * (0.25 + 0.75 * smoothstep(mix(haze_up.x, haze_up.y, 0.55), haze_up.x, tall) + 0.40 * smoothstep(mix(haze_up.x, haze_up.y, 0.55), haze_up.y, tall)));
	ALPHA = clamp(body + (1.0 - body) * rim * 1.1 + 0.10 * wave + seam, 0.0, 1.0) * smoothstep(0.0, 0.25, s) * fade * (thin.w > 0.0 ? 1.0 - smoothstep(thin_at, thin_at + thin.w, dot(a, thin.xyz)) : 1.0);
}
