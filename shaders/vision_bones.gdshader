shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// Ezekiel 37: bones that lie about, shake, come together, bone to his bone, and stand up as a host. One draw for each kind of bone, and each finds its own way here.
// The place of a man is his instance, his front is towards +Z. INSTANCE_CUSTOM: when he rises, his seed, how the ground slopes to x and z.
#include "vision.gdshaderinc"
uniform int part = 0;   // 0 pelvis, 1 chest, 2 skull, 3 4 upper arms, 5 6 forearms, 7 8 thighs, 9 10 shins, 11 spear, 12 shield
uniform float t = 0.0;
const float PI_ = 3.14159265;
float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float dice(float a, float b) { return fract(sin(a * 127.1 + b * 311.7) * 43758.5453); }
mat3 rx(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c)); }
mat3 ry(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0, -s), vec3(0, 1, 0), vec3(s, 0, c)); }
mat3 rz(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1)); }
mat4 joint(mat3 r, vec3 o) { return mat4(vec4(r[0], 0), vec4(r[1], 0), vec4(r[2], 0), vec4(o, 1)); }
vec4 quat(mat3 m) {
	float d = m[0].x + m[1].y + m[2].z; vec4 q;
	if (d > 0.0) q = vec4(m[1].z - m[2].y, m[2].x - m[0].z, m[0].y - m[1].x, 1.0 + d);
	else if (m[0].x > m[1].y && m[0].x > m[2].z) q = vec4(1.0 + m[0].x - m[1].y - m[2].z, m[1].x + m[0].y, m[2].x + m[0].z, m[1].z - m[2].y);
	else if (m[1].y > m[2].z) q = vec4(m[1].x + m[0].y, 1.0 + m[1].y - m[0].x - m[2].z, m[2].y + m[1].z, m[2].x - m[0].z);
	else q = vec4(m[2].x + m[0].z, m[2].y + m[1].z, 1.0 + m[2].z - m[0].x - m[1].y, m[0].y - m[1].x);
	return normalize(q);
}
vec3 turn(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
void vertex() { tall = 0.0;
	at = VERTEX; seed = INSTANCE_CUSTOM.y; float wait = INSTANCE_CUSTOM.x, k = float(part), s = (part % 2 == 1) ? -1.0 : 1.0;   // left first
	float u = clamp((t - 2.2 - wait) / 2.8, 0.0, 1.0), go = ease((t - 8.4) / 0.9), ph = t * 5.6 + seed * 0.8, sw = sin(ph) * 0.42 * go, arm = ease((t - 6.7 - wait * 0.4) / 0.9);
	mat3 one = mat3(1.0); mat4 pel = joint(ry(PI_ + (1.0 - go) * (seed - 0.5) * 0.7), vec3(0, 0.92 + 0.02 * abs(cos(ph)) * go, max(0.0, t - 8.4) * 0.95 * go)), che = pel * joint(rx(-0.04), vec3(0, 0.07, 0)), x = pel;
	mat4 up = che * joint(rx((s > 0.0 ? 0.35 : 0.55) - sw * s * 0.25) * rz(s * 0.14), vec3(s * 0.20, 0.48, 0)), leg = pel * joint(rx(sw * s), vec3(s * 0.09, -0.03, 0));
	if (part == 1) x = che;
	else if (part == 2) x = che * joint(rx(-0.35 * (1.0 - ease((t - 6.4 - wait * 0.5) / 1.0))), vec3(0, 0.57, 0));
	else if (part == 3 || part == 4) x = up;
	else if (part == 5 || part == 6) x = up * joint(rx(s > 0.0 ? 1.05 : 1.0), vec3(0, -0.29, 0));
	else if (part == 7 || part == 8) x = leg;
	else if (part == 9 || part == 10) x = leg * joint(rx(-max(0.0, cos(ph) * -s) * 0.7 * go), vec3(0, -0.42, 0));
	else if (part == 11) { s = 1.0; mat4 fist = che * joint(rx(0.35 - sw * 0.25) * rz(0.14), vec3(0.20, 0.48, 0)) * joint(rx(1.05), vec3(0, -0.29, 0)); x = joint(mat3(pel) * rx(-0.05), (fist * vec4(0, -0.36, 0, 1)).xyz); }
	else if (part == 12) { mat4 hand = che * joint(rx(0.55 + sw * 0.25) * rz(-0.14), vec3(-0.20, 0.48, 0)) * joint(rx(1.0), vec3(0, -0.29, 0)); x = joint(mat3(pel), (hand * vec4(0, -0.30, 0, 1)).xyz + mat3(pel) * vec3(-0.02, 0, -0.12)); }
	own = ease(t / 1.2);
	if (part >= 11) { own *= arm * ((part == 11 || seed < 0.36) ? 1.0 : 0.0); VERTEX = (x * vec4(VERTEX, 1)).xyz * (own > 0.001 ? 1.0 : 0.0); NORMAL = mat3(x) * NORMAL; }
	else {
		float r = dice(seed, k), a = dice(seed + 0.31, k) * 2.0 * PI_, far = mix(0.15, 0.95, dice(seed + 0.53, k)), v = clamp(u * 1.35 - r * 0.35, 0.0, 1.0), e = ease(v), shake = (1.0 - u) * ease((t - 1.0) / 1.2);
		vec3 lie = vec3(cos(a) * far, 0.0, sin(a) * far); lie.y = 0.07 + dot(lie.xz, INSTANCE_CUSTOM.zw) + abs(sin(t * 23.0 + r * 40.0)) * 0.08 * shake * step(v, 0.05);
		vec4 p = quat(ry(dice(seed + 0.77, k) * 2.0 * PI_) * rx(PI_ * 0.5 + (r - 0.5) * 0.4) * rz((dice(seed + 0.91, k) - 0.5) * 1.2)), q = quat(mat3(x)); if (dot(p, q) < 0.0) q = -q; q = normalize(mix(p, q, e));
		VERTEX = turn(q, VERTEX) + mix(lie, x[3].xyz, e) + vec3(0, sin(e * PI_) * 0.35, 0); NORMAL = turn(q, NORMAL);
	}
}
