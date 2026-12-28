shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Nine hundred locusts that nobody moves one by one. An instance is a seat round the middle of the cloud, its height above the ground: below zero on the grass, or one
// hangs about over it. Height, flight and the beat of the wings come from here. INSTANCE_CUSTOM: four dice. lift: 0 they sit, 1 they fly. The ground is the one the grass grows on.
uniform vec4 tint : source_color = vec4(1.0); uniform highp sampler2D tall_t : filter_nearest, repeat_disable;
uniform float lift = 1.0; uniform float thick = 1.0; uniform float high = 0.0; uniform float yaw = 0.0; uniform vec2 off = vec2(0.0);   // thick: how many have come. high: the ground under the middle. yaw: the way they fly. off: from the middle, where the node is, to the middle of the seats
varying float wing;
float tall(vec2 p) { vec2 q = clamp((p + 1024.0) * 0.5, vec2(0.0), vec2(1023.99)); ivec2 i = ivec2(q); vec2 f = q - vec2(i); return mix(mix(texelFetch(tall_t, i, 0).r, texelFetch(tall_t, i + ivec2(1, 0), 0).r, f.x), mix(texelFetch(tall_t, i + ivec2(0, 1), 0).r, texelFetch(tall_t, i + ivec2(1, 1), 0).r, f.x), f.y); }
void vertex() {
	vec4 r = INSTANCE_CUSTOM; vec3 root = MODEL_MATRIX[3].xyz + vec3(off.x, 0.0, off.y), v = VERTEX; float t = TIME, up = smoothstep(r.x * 0.5, r.x * 0.5 + 0.5, lift);   // not all rise at once
	float roam = root.y < 0.0 ? step(0.5, r.w) : 0.0, own = step(0.965, fract(t * 0.21 + r.y * 7.0)), leap = max(own * sin(fract(t * 0.21 + r.y * 7.0) * 89.76 - 86.6), 0.0) * (1.0 - up) * (1.0 - roam);   // one here and there changes its seat
	wing = step(0.027, abs(v.x)) * step(0.030, v.y); float beat = max(max(up, roam), step(0.02, leap)), a = sin(t * (46.0 + 14.0 * r.z) + r.w * 40.0) * 0.85, side = sign(v.x);
	if (wing > 0.5) { float l = abs(v.x); v = mix(vec3(side * (0.018 + l * 0.16), v.y - l * 0.10, v.z + l * 0.72), vec3(side * l * cos(a), v.y + l * sin(a), v.z), step(0.5, beat)); }   // folded along the back, or beating
	float ring = t * (0.5 + 0.7 * r.x) * (r.y < 0.5 ? 1.0 : -1.0) + r.w * 60.0, way = mix(mix(r.y * 6.2832, 3.1416 - ring - (r.y < 0.5 ? 1.5708 : -1.5708), roam), yaw + (r.x - 0.5) * 0.9 + 0.35 * sin(t * 0.9 + r.w * 9.0), up), s = sin(way), c = cos(way), lean = 0.18 * beat;
	v *= 0.95 + 0.5 * r.z; v.yz = vec2(v.y * cos(lean) - v.z * sin(lean), v.z * cos(lean) + v.y * sin(lean)); if (root.y > 0.3) { v.yz = vec2(-v.z, v.y); }   // on a stalk they climb
	vec2 air = NODE_POSITION_WORLD.xz + vec2(cos(r.w * 40.0), sin(r.w * 40.0)) * 11.0 * sqrt(r.y) + vec2(sin(t * (0.7 + r.x) + r.y * 6.28), cos(t * (0.6 + r.z) + r.w * 6.28)) * (1.6 + 2.4 * r.w);
	vec3 at = root; at.xz = mix(root.xz + roam * vec2(cos(ring), sin(ring)) * (0.8 + 1.6 * r.z), air, up); float ground = tall(at.xz);
	float seat = root.y < 0.0 ? mix(0.10 + 0.22 * r.z, 0.7 + 4.6 * r.x + 0.4 * sin(t * 2.1 + r.y * 9.0), roam) : root.y, fly = high + 1.6 + 12.0 * r.z * r.x + 3.0 * r.w * r.w + 0.7 * sin(t * (1.1 + r.y) + r.x * 9.0); at.y = mix(ground + seat + leap * 0.9, max(fly, ground + 1.0), up);
	v = vec3(v.x * c + v.z * s, v.y, v.z * c - v.x * s) * smoothstep(0.5, 1.6, distance(at, CAMERA_POSITION_WORLD)); NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, NORMAL.z * c - NORMAL.x * s); if (wing > 0.5) { NORMAL = vec3(0.0, 1.0, 0.0); }   // none before your eyes
	if (r.y > thick) { v = vec3(0.0); at.y -= 40.0; }
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + v, 1.0)).xyz;
}
void fragment() { ALBEDO = tint.rgb * mix(0.80, 1.05, wing) * mix(0.85, 1.0, COLOR.r); ROUGHNESS = 0.8; SPECULAR = 0.2; BACKLIGHT = tint.rgb * 0.6; }
