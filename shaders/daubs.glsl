#[compute]
#version 450
// Where every dab of paint lies. A dab is set down on a place in the world and stays there while you walk past, so the paint belongs to
// the things and not to the glass before your eyes. It keeps its size on the screen: where dabs drift apart new ones grow in between,
// where they crowd together the youngest shrink away. One tile holds one that lives and one that goes.
//   CLAIM   every dab moves to where its place is seen now, and the one that has lain longest takes the tile
//   YIELD   the others, and those whose place is hidden, ask for the second seat to fade in
//   SETTLE  every tile takes in who won. Empty ones get a new dab. What the painter needs goes into a picture
layout(local_size_x = 64) in;
struct Dab { vec4 at; vec4 mark; };   // at: place in the world, w 1, or a direction for the sky, w 2, or nothing, w 0. mark: number 0 to 1, angle, size 0 to 1, going
layout(set = 0, binding = 0) uniform sampler2D depth_t;
layout(set = 0, binding = 1) uniform sampler2D motion_t;
layout(std430, set = 0, binding = 2) restrict buffer A { Dab old[]; };
layout(std430, set = 0, binding = 3) restrict buffer B { Dab now[]; };
layout(std430, set = 0, binding = 4) buffer C { uint seat[]; };
layout(rgba32f, set = 0, binding = 5) uniform restrict writeonly image2D seeds;   // where on the screen, in screen heights, number, whole part: angle in 256ths of a turn, rest: size
layout(std140, set = 0, binding = 6) uniform P {
	vec4 right, up, back, eye;        // the camera. w: half the width and height of the view one metre away, near, 1 / far
	vec4 was_right, was_up, was_back, was_eye;
	vec4 grid;                        // tiles across, down, their size in screen heights, width of the screen in heights
	vec4 off;                         // how far the tiles are shifted, 0 to 1. Seconds, 1: everything is new. Which picture this is
} p;
layout(push_constant, std430) uniform Q { ivec4 stage; } q_;
#define STAGE q_.stage.x
#define BEAT p.off.w
float hash(vec2 q, float k) { vec3 a = fract(vec3(q.xyx) * vec3(0.1031, 0.1030, 0.0973) + k * 0.0137); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float field(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i, 1.0), hash(i + vec2(1, 0), 1.0), f.x), mix(hash(i + vec2(0, 1), 1.0), hash(i + vec2(1, 1), 1.0), f.x), f.y); }
float metres(vec2 u) { float d = textureLod(depth_t, clamp(u, 0.001, 0.999), 0.0).r; return d < 1e-7 ? 9000.0 : 1.0 / mix(p.eye.w, 1.0 / p.back.w, d); }   // depth runs from 1 near to 0 far
vec3 ray(vec2 u) { vec2 n = vec2(u.x * 2.0 - 1.0, 1.0 - u.y * 2.0) * vec2(p.right.w, p.up.w); return p.right.xyz * n.x + p.up.xyz * n.y - p.back.xyz; }
vec4 place(vec2 u, float m) { return m > 8000.0 ? vec4(ray(u), 2.0) : vec4(p.eye.xyz + ray(u) * m, 1.0); }
vec3 look(vec4 at, mat3 c, vec3 e, vec2 lens) { vec3 d = (at.w > 1.5 ? at.xyz : at.xyz - e) * c; return vec3(vec2(d.x, -d.y) / (max(-d.z, 1e-4) * lens) * 0.5 + 0.5, -d.z); }   // where on the screen, and how far
vec2 motion(vec2 u) { return textureLod(motion_t, clamp(u, 0.001, 0.999), 0.0).xy; }   // from here to where it was. -1: it stands still
bool held(vec2 u, float m) {   // is there something at that distance? Grass is thin, so all around counts
	float a = 1e9, b = 0.0, r = p.grid.z * 0.30; vec2 k = vec2(r / p.grid.w, r);
	for (int i = 0; i < 5; i++) { float d = metres(u + (i == 0 ? vec2(0) : vec2(i < 3 ? (i * 2 - 3) : 0, i > 2 ? (i * 2 - 7) : 0) * k)); a = min(a, d); b = max(b, d); }
	return m > a * 0.93 - 0.02 && m < b * 1.07 + 0.02;
}
int tile(vec2 u) { ivec2 c = ivec2(floor(u * vec2(p.grid.w, 1.0) / p.grid.z + p.off.xy)) + 1, n = ivec2(p.grid.xy); return any(lessThan(c, ivec2(0))) || any(greaterThanEqual(c, n)) ? -1 : c.y * n.x + c.x; }
void main() {
	int n = int(p.grid.x) * int(p.grid.y), i = int(gl_GlobalInvocationID.x); mat3 cam = mat3(p.right.xyz, p.up.xyz, p.back.xyz); vec2 lens = vec2(p.right.w, p.up.w);
	if (STAGE == 0) {
		if (i >= n * 2) { return; } Dab d = old[i]; if (d.at.w < 0.5) { now[i].at.w = 0.0; return; }
		vec3 s = look(d.at, cam, p.eye.xyz, lens); vec2 m = motion(s.xy); bool sky = d.at.w > 1.5, seen = s.z > 0.0 && all(greaterThan(s.xy, vec2(0))) && all(lessThan(s.xy, vec2(1))), ok = !seen || held(s.xy, sky ? 9000.0 : s.z);
		vec3 w = look(d.at, mat3(p.was_right.xyz, p.was_up.xyz, p.was_back.xyz), p.was_eye.xyz, vec2(p.was_right.w, p.was_up.w));
		if (!sky && w.z > 0.0) {   // on something that moves by itself it goes along
			vec2 v = motion(w.xy); if (v.x > -0.99) { vec2 u = w.xy - v; vec2 v2 = motion(u); if (v2.x > -0.99) { u = w.xy - v2; }
				if (distance(u, s.xy) * 1000.0 > 1.0 && all(greaterThan(u, vec2(0))) && all(lessThan(u, vec2(1))) && (m.x > -0.99 || !ok)) { float z = metres(u); if (abs(z - w.z) < 0.12 * w.z + 0.10 && z < 8000.0) { d.at = place(u, z); s = vec3(u, z); ok = true; } } }
		}
		if (!ok) { d.mark.w = 1.0; } now[i] = d; if (s.z <= 0.0) { now[i].at.w = 0.0; return; }
		int t = tile(s.xy); if (t < 0) { now[i].at.w = 0.0; return; }
		if (d.mark.w < 0.5) { atomicMax(seat[t * 2], (uint(d.mark.z * 255.0) << 24) | (uint(d.mark.x * 127.0) << 17) | uint(i + 1)); }
	} else if (STAGE == 1) {
		if (i >= n * 2 || now[i].at.w < 0.5) { return; } Dab d = now[i]; int t = tile(look(d.at, cam, p.eye.xyz, lens).xy); if (t < 0) { return; }
		if (d.mark.w > 0.5 || (seat[t * 2] & 0x1ffffu) != uint(i + 1)) { atomicMax(seat[t * 2 + 1], (uint(d.mark.z * 255.0) << 24) | (uint(d.mark.x * 127.0) << 17) | uint(i + 1)); }
	} else {
		if (i >= n) { return; } ivec2 c = ivec2(i % int(p.grid.x), i / int(p.grid.x)); uint a = seat[i * 2] & 0x1ffffu, b = seat[i * 2 + 1] & 0x1ffffu; Dab d; vec2 asp = vec2(p.grid.w, 1.0); float dt = p.off.z;
		if (a > 0u) { d = now[a - 1u]; d.mark.z = min(1.0, d.mark.z + dt / 0.22); }
		else {
			float r = hash(vec2(c), BEAT), r2 = hash(vec2(c) + 91.7, BEAT); vec2 at = (vec2(c) - 1.0 - p.off.xy + 0.5 + (vec2(r, r2) - 0.5) * 0.8) * p.grid.z, u = at / asp; bool room = true; bool out_ = any(lessThan(u, vec2(0))) || any(greaterThan(u, vec2(1)));
			for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) { ivec2 q = c + ivec2(x, y); if (any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, ivec2(p.grid.xy)))) { continue; } uint k = seat[(q.y * int(p.grid.x) + q.x) * 2] & 0x1ffffu; if (k > 0u && distance(look(now[k - 1u].at, cam, p.eye.xyz, lens).xy * asp, at) < p.grid.z * 0.38) { room = false; } } }
			d.at = room ? place(u, metres(u)) : vec4(0.0); d.mark = vec4(hash(vec2(c) + 7.3, BEAT + 3.0), (field(at * 7.0 + 40.0) - 0.5) * 5.0 + (hash(vec2(c) + 3.1, BEAT) - 0.5) * 0.7, dt > 0.5 || out_ ? 1.0 : 0.12, 0.0);
		}
		old[i * 2] = d; vec3 s = look(d.at, cam, p.eye.xyz, lens); imageStore(seeds, ivec2(c.x * 2, c.y), d.at.w < 0.5 ? vec4(0.0) : vec4(s.xy * asp, d.mark.x, floor(fract(d.mark.y / 6.2831853) * 256.0) + d.mark.z * 0.99));
		if (b > 0u) { d = now[b - 1u]; d.mark.w = 1.0; d.mark.z -= dt / 0.16; if (d.mark.z <= 0.0) { d.at.w = 0.0; } } else { d.at = vec4(0.0); d.mark = vec4(0.0); }
		old[i * 2 + 1] = d; s = look(d.at, cam, p.eye.xyz, lens); imageStore(seeds, ivec2(c.x * 2 + 1, c.y), d.at.w < 0.5 ? vec4(0.0) : vec4(s.xy * asp, d.mark.x, floor(fract(d.mark.y / 6.2831853) * 256.0) + d.mark.z * 0.99));
	}
}
