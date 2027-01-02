// The tracing half of scripts/rt for Apple chips. The same light as raygen.txt, hit.txt and common.txt: change them together.
#include <metal_stdlib>
#include <metal_raytracing>
using namespace metal;
using namespace raytracing;

struct Cfg { float4x4 cam, prev_view; float4 proj, size, sun, sun_col, zenith, horizon, fog, opt; };
struct Mat { packed_float3 albedo; float rough; packed_float3 glow; float shine; uint vs, is, kind, pad; };
struct Placed { packed_float3 at[4]; uint options, mask, table, mesh, user; };   // MTLAccelerationStructureUserIDInstanceDescriptor
struct Hit { float3 n; float t; uint m; };
constant uint OBJ = 1, TER = 2, PPL = 4, MOV = 8, LOW = 16;
struct Found { float t; uint thing, part, face; float2 b; };   // thing: which instance

#ifdef SOFT
// Our own tree instead of Apple's, for Macs without ray tracing: the virtual ones that test this. Built in mac_rays.rs.
struct Node { packed_float3 lo; uint first; packed_float3 hi; uint count; };   // count 0: children at first and first + 1
struct Scene { device const Node *low; device const uint2 *faces; device const uint *roots; device const Node *top; device const uint *order; device const packed_float3 *back; device const packed_float3 *spots; };
static bool enters(device const Node &n, float3 o, float3 inv, float mn, float mx) { float3 a = (float3(n.lo) - o) * inv, b = (float3(n.hi) - o) * inv; float3 l = min(a, b), h = max(a, b); return max(max(l.x, l.y), max(l.z, mn)) <= min(min(h.x, h.y), min(h.z, mx)); }
static bool find(Scene S, device const Placed *placed, device const uint *index, device const Mat *mats, uint mask, float3 o, float3 d, float mn, float mx, bool any, thread Found &f) {
	f.t = mx; bool hit = false; float3 inv = 1.0f / d; uint up[32]; int u = 0; up[u++] = 0;
	while (u > 0) {
		device const Node &n = S.top[up[--u]]; if (!enters(n, o, inv, mn, f.t)) continue;
		if (n.count == 0) { up[u++] = n.first; up[u++] = n.first + 1; continue; }
		for (uint k = n.first; k < n.first + n.count; k++) {
			uint thing = S.order[k]; device const Placed &it = placed[thing]; if ((it.mask & mask) == 0) continue;
			device const packed_float3 *q = S.back + thing * 4; float3x3 m = float3x3(float3(q[0]), float3(q[1]), float3(q[2])); float3 lo = m * o + float3(q[3]), ld = m * d, li = 1.0f / ld; uint st[48]; int s = 0; st[s++] = S.roots[it.mesh];
			while (s > 0) {
				device const Node &c = S.low[st[--s]]; if (!enters(c, lo, li, mn, f.t)) continue;
				if (c.count == 0) { st[s++] = c.first; st[s++] = c.first + 1; continue; }
				for (uint j = c.first; j < c.first + c.count; j++) {
					uint2 w = S.faces[j]; uint i = mats[it.user + w.x].is + 3 * w.y; float3 a = float3(S.spots[index[i]]), e1 = float3(S.spots[index[i + 1]]) - a, e2 = float3(S.spots[index[i + 2]]) - a, p = cross(ld, e2); float det = dot(e1, p); if (det == 0.0f) continue;
					float3 v = lo - a, y = cross(v, e1); float2 b = float2(dot(v, p), dot(ld, y)) / det; float t = dot(e2, y) / det; if (b.x < 0.0f || b.y < 0.0f || b.x + b.y > 1.0f || t < mn || t >= f.t) continue;
					f = Found{t, thing, w.x, w.y, b}; hit = true; if (any) return true;
				}
			}
		}
	}
	return hit;
}
#else
typedef instance_acceleration_structure Scene;
static bool find(Scene S, device const Placed *, device const uint *, device const Mat *, uint mask, float3 o, float3 d, float mn, float mx, bool any, thread Found &f) {
	intersector<triangle_data, instancing> x; x.assume_geometry_type(geometry_type::triangle); x.force_opacity(forced_opacity::opaque); x.accept_any_intersection(any);
	auto r = x.intersect(ray(o, d, mn, mx), S, mask); if (r.type == intersection_type::none) return false;
	f = Found{r.distance, r.instance_id, r.geometry_id, r.primitive_id, r.triangle_barycentric_coord}; return true;
}
#endif

struct Tracer {
	constant Cfg &C; Scene scene; device const Placed *placed; device const packed_float3 *normals; device const uint *index; device const Mat *mats; uint s;

	float R() { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28) + 4)) ^ s) * 277803737u; return float((w >> 22) ^ w) / 4294967296.0f; }
	float3 sph() { float z = R() * 2.0f - 1.0f, a = R() * 6.2831853f; return float3(sqrt(max(1.0f - z * z, 0.0f)) * float2(cos(a), sin(a)), z); }
	float lin(float d) { return C.proj.z * C.proj.w / (C.proj.z + d * (C.proj.w - C.proj.z)); }
	float3 world(float2 uv, float z) { float2 q = float2(uv.x * 2.0f - 1.0f, 1.0f - uv.y * 2.0f); return (C.cam * float4(q.x / C.proj.x * z, q.y / C.proj.y * z, -z, 1.0f)).xyz; }
	float3 sky(float3 d) { return mix(C.horizon.rgb, C.zenith.rgb, smoothstep(0.0f, 0.75f, d.y)); }
	float3 amb(float3 n) { return mix(C.horizon.rgb, C.zenith.rgb, n.y > 0.0f ? mix(0.23f, 0.83f, n.y) : 0.23f * (1.0f + n.y)); }
	float fogf(float dist) { return 1.0f - exp(-dist * C.fog.w); }

	Hit go(uint mask, float3 o, float3 d, float mn, float mx) {
		Hit p; p.t = -1.0f; p.n = float3(0, 1, 0); p.m = 0; Found r; if (!find(scene, placed, index, mats, mask, o, d, mn, mx, false, r)) return p;
		device const Placed &it = placed[r.thing]; uint k = it.user + r.part; device const Mat &m = mats[k]; uint i = m.is + 3 * r.face;
		float3 a = float3(normals[m.vs + index[i]]) * (1.0f - r.b.x - r.b.y) + float3(normals[m.vs + index[i + 1]]) * r.b.x + float3(normals[m.vs + index[i + 2]]) * r.b.y;
		p.m = m.kind == 1 && dot(a, a) < 0.6f && normalize(a).y < 0.93f ? k + 1 : k;   // flat rock is dusted with sand, as in sand.gdshader
		p.n = normalize(float3(it.at[0]) * a.x + float3(it.at[1]) * a.y + float3(it.at[2]) * a.z); p.t = r.t; return p;
	}
	bool blocked(uint mask, float3 o, float3 d, float mn, float mx) { Found r; return find(scene, placed, index, mats, mask, o, d, mn, mx, true, r); }
	Hit near(float3 o, float3 ot, float3 d, float mx) { Hit b = go(OBJ, o, d, 0.01f, mx); Hit p = go(TER, ot, d, 0.03f, b.t >= 0.0f ? b.t : mx); if (p.t >= 0.0f) b = p; p = go(MOV | LOW, o, d, 0.7f, b.t >= 0.0f ? b.t : mx); return p.t < 0.0f ? b : p; }
	float3 to_sun() { return normalize(C.sun.xyz + sph() * C.sun.w); }
	float visible(float3 o, float3 n, float bias) { float3 d = to_sun(); return dot(d, n) <= 0.0f || blocked(OBJ, o + n * bias, d, 0.01f, 400.0f) || blocked(PPL | MOV, o + n * bias, d, 0.7f, 400.0f) || blocked(LOW, o + n * bias, d, 0.25f, 400.0f) || blocked(TER, o + n * 0.35f, d, 2.0f, 1600.0f) ? 0.0f : 1.0f; }
	float lit(float3 h, float3 n) { float3 d = to_sun(); return dot(d, n) <= 0.0f || blocked(OBJ | TER | MOV | LOW, h + n * 0.05f, d, 0.02f, 500.0f) ? 0.0f : 1.0f; }
	float3 shade(Hit p, float3 o, float3 d) {
		device const Mat &k = mats[p.m]; float3 n = dot(p.n, d) > 0.0f ? -p.n : p.n; float nl = max(dot(n, C.sun.xyz), 0.0f);
		float3 L = amb(n) * 0.75f; if (nl > 0.0f) L += C.sun_col.rgb * nl * lit(o + d * p.t, n); return mix(float3(k.albedo) * L + float3(k.glow), C.fog.rgb, fogf(p.t));
	}
	// The flood lies in none of the lists, it is one plane over everything: whatever a ray found below it is water instead.
	float3 seen(Hit p, float3 o, float3 d) {
		if (C.horizon.w > 0.5f && d.y < -1e-3f && o.y > C.zenith.w) {
			float t = (C.zenith.w - o.y) / d.y; if (p.t < 0.0f || t < p.t) return mix(float3(0.045f, 0.27f, 0.42f) * (amb(float3(0, 1, 0)) * 0.75f + C.sun_col.rgb * max(C.sun.y, 0.0f)), C.fog.rgb, fogf(t));
		}
		return p.t < 0.0f ? sky(d) : shade(p, o, d);
	}
};

kernel void trace(constant Cfg &C [[buffer(0)]],
#ifdef SOFT
		device const Node *low [[buffer(6)]], device const uint2 *faces [[buffer(7)]], device const uint *roots [[buffer(8)]], device const Node *top [[buffer(9)]], device const uint *order [[buffer(10)]], device const packed_float3 *back [[buffer(11)]], device const packed_float3 *spots [[buffer(12)]],
#else
		Scene scene [[buffer(1)]],
#endif
		device const Placed *placed [[buffer(2)]], device const packed_float3 *normals [[buffer(3)]], device const uint *index [[buffer(4)]], device const Mat *mats [[buffer(5)]],
		texture2d<float> t_depth [[texture(0)]], texture2d<float> t_norm [[texture(1)]], texture2d<float, access::write> o_irr [[texture(2)]], texture2d<float, access::write> o_ref [[texture(3)]], uint2 id [[thread_position_in_grid]]) {
#ifdef SOFT
	Scene scene{low, faces, roots, top, order, back, spots};
#endif
	uint2 q = id; if (C.sun_col.w > 0.5f) { q.x = q.x * 2 + ((q.y + uint(C.opt.y)) & 1); if (q.x >= uint(C.size.x)) return; }
	Tracer T{C, scene, placed, normals, index, mats, q.x * 1973u + q.y * 9277u * 131u + uint(C.opt.y) * 26699u * 977u}; T.R(); T.R();
	float dz = t_depth.read(q).r; if (dz <= 0.0f) { o_irr.write(float4(1, 1, 1, 0), q); o_ref.write(float4(0.0f), q); return; }
	float z = T.lin(dz); float3 w = T.world((float2(q) + 0.5f) * C.size.zw, z); float4 nr = t_norm.read(q); float ro = nr.w > 0.5f ? 1.0f - nr.w : nr.w; ro *= 255.0f / 127.0f;
	float3x3 turn = float3x3(C.cam[0].xyz, C.cam[1].xyz, C.cam[2].xyz); float3 n = normalize(turn * (nr.xyz * 2.0f - 1.0f)); float3 eye = C.cam[3].xyz; float3 v = normalize(w - eye); float bias = 0.02f + z * 0.0012f; int level = int(C.opt.x);
	float nl = max(dot(n, C.sun.xyz), 0.0f); float3 A = T.amb(n), S = C.sun_col.rgb * nl; float3 E = A; if (nl > 0.0f && z < 1500.0f) E += S * T.visible(w, n, bias); else E += S;
	if (level >= 2 && z < 700.0f) {
		float3 d = normalize(n + T.sph() * 0.999f), o = w + n * bias; Hit p = T.near(o, w + n * (0.12f + bias + z * 0.006f), d, 90.0f); float3 g = T.seen(p, o, d);
		E += min(g, float3(4.0f)) - A; E = max(E, 0.10f * A);
	}
	if (level == 7) { o_irr.write(float4(n * 0.5f + 0.5f, 1.0f), q); o_ref.write(float4(0.0f), q); return; }   // debug views, see docs/rendering/ray-tracing.md
	if (level == 8) { Hit p = T.go(OBJ | TER | MOV | LOW, eye, v, 0.05f, 2000.0f); float e = p.t < 0.0f ? 9.0f : abs(p.t - length(w - eye)) / length(w - eye); o_irr.write(float4(p.t < 0.0f ? 1.0f : 0.0f, exp(-e * 40.0f), 0.0f, 1.0f), q); o_ref.write(float4(0.0f), q); return; }
	if (level == 9) { o_irr.write(float4(float3(T.visible(w, n, bias)), 1.0f), q); o_ref.write(float4(0.0f), q); return; }
	o_irr.write(float4(E / max(A + S, float3(1e-4f)), 1.0f), q); float4 ref = float4(0.0f);
	if (level >= 3 && ro < 0.52f && z < 350.0f) {
		float3 rn = normalize(n + T.sph() * ro * ro * 0.7f), d = reflect(v, rn); if (dot(d, n) < 0.02f) d = reflect(v, n); float3 o = w + n * bias; Hit p = T.near(o, w + n * (0.12f + bias + z * 0.006f), d, 600.0f); float3 c = T.seen(p, o, d);
		float f0 = mix(0.42f, 0.05f, smoothstep(0.12f, 0.5f, ro)); float fr = f0 + (1.0f - f0) * pow(1.0f - clamp(dot(-v, n), 0.0f, 1.0f), 5.0f) * (1.0f - ro) * (1.0f - ro) * 0.6f;
		ref = float4((min(c, float3(5.0f)) - T.sky(reflect(v, n))) * fr, 1.0f);
	}
	o_ref.write(ref, q);
}
