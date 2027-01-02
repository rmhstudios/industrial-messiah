#include "res://shaders/strokes.gdshaderinc"
// Shared surface model for every building, vehicle, worm and person.
// Object space triplanar detail from two packed textures (brightness and roughness, slopes), desert dust on
// anything that faces up, and all machine animation done here so it costs no CPU.
uniform sampler2D det : filter_linear_mipmap_anisotropic, repeat_enable;     // R brightness, G roughness
uniform sampler2D det_n : filter_linear_mipmap_anisotropic, repeat_enable;   // slope along u and v
vec4 tap(vec2 u, vec2 ux, vec2 uy) { vec2 q = textureGrad(det, u, ux, uy).rg; return vec4(q.x, textureGrad(det_n, u, ux, uy).rg, q.y); }
uniform vec3 tint : source_color = vec3(0.5);
uniform float uv_scale = 0.35;
uniform float detail = 1.0;
uniform float bump = 1.0;
uniform float metallic = 0.0;
uniform float rough = 0.8;
uniform float dust = 0.8;
uniform float wear = 0.7;       // rubbed edges
uniform vec3 wear_tint : source_color = vec3(0.55);
uniform float wear_metal = 0.6;
uniform float wear_rough = 0.35;
uniform float through = 0.0;    // daylight through a sail
uniform int blazon = 0;        // whose cloth it is, house number + 1, see Hues. 0 nobody's
global uniform float signs;
uniform float settle = 1.0;     // sand that drifts up against the foot of things
uniform float grime = 0.0;      // rust and oil running down steep faces, a dirty lower hull, blotches. For big machines
uniform float flake = 0.0;      // old paint: chips through primer to rust, faded patches, scratches. For hulls people stand next to
uniform float seams = 0.0;      // panel spacing in metres, 0 = none
uniform int joint = 0;          // what the panels are held with: 1 tie holes of cast concrete, 2 rivets
uniform float macro = 1.0;      // broad patches, so the texture's repeat does not show
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
global uniform float dark;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;
uniform float moon = 0.0;       // how much of its colour a coat keeps at night, as if the moon lay on it. It lights nothing
uniform int anim = 0;           // what moves, see ANIM in mats.gd and clockwork() below
uniform bool chevrons = false;   // the water of a stream. anim 6 straight, 7 and 8 bends
#ifdef CUT
uniform vec3 cut_lo; uniform vec3 cut_hi;   // the part of a hull that makes room for the cab you sit in, see cockpit.gd
#endif
global uniform vec4 sand_color;
global uniform float storm;
global uniform float beat;       // of every drumstake, 1 is the blow
vec3 unit(vec3 v) { return v / sqrt(max(dot(v, v), 1e-12)); }   // a chip that divides nothing by nothing paints it black
varying vec4 baked;   // sky seen, worn edge, hollow
global uniform vec4 gears;       // seconds of the clockwork, how far the wind has turned, where the sun stands, how far panels lean to it. BuildView sets it
varying vec3 op; varying vec3 on;
varying flat float lamp; varying flat float harm; varying flat float big;   // how bright its lights are, how broken it is, how much larger than it was made
#ifdef FIRE
varying vec3 run;
#else
varying flat vec3 run;   // of a stream: where its channel stands, and metres a second
#endif
#ifdef WRAITH
varying vec3 shift;
#else
varying flat vec3 shift;   // no two machines wear the same stains
#endif
varying flat vec3 bx; varying flat vec3 by; varying flat vec3 bz;
#ifdef FIGURE
uniform sampler2D joints : filter_nearest, repeat_disable;
uniform bool light = false;   // made of light: the pen leaves it alone
uniform sampler2D guise : filter_nearest, repeat_disable;   // a row of colours and proportions for everybody who chose their looks, see Figures.wear. Row 0: the pilgrim as modelled
uniform int dye = -1;   // which of those colours this is. -1 its own
uniform int part = 0;   // 0 a soldier, 1 a pilgrim's body, 2 hair, 3 beard, 4 crown, 5 light, 6 raiment, 7 cloak
uniform float hang = 0.0;   // hair and beard: the height from which their length is measured
varying flat vec3 tone; varying flat vec4 hemmed; varying vec2 seam_at;   // hemmed: the hem's colour and pattern
uniform sampler2D capes : filter_nearest, repeat_disable;   // points of the simulated cloth, native/src/cloth.rs
uniform bool house_slot = false;
uniform bool soft = false;          // cloth: light shines through
varying flat vec4 who; varying flat float limb;   // 1 an arm, 2 what it holds, 3 what you hold yourself while you look through your own eyes
uniform bool flesh = false;
const ivec2 CAPE = ivec2(17, 21);
vec3 cape_at(ivec2 q, int row) { q = clamp(q, ivec2(0), CAPE - 1); return texelFetch(capes, ivec2(q.y * CAPE.x + q.x, row), 0).xyz; }
// A smooth surface through the points: position, and the two directions along it.
void cape_surface(vec2 uv, int row, out vec3 p, out vec3 du, out vec3 dv) {
	vec2 g = uv * vec2(CAPE - 1); ivec2 i = ivec2(min(floor(g), vec2(CAPE - 2))); vec2 t = g - vec2(i); vec2 s = 1.0 - t;
	vec4 a = vec4(s.x * s.x * s.x, 3.0 * t.x * t.x * t.x - 6.0 * t.x * t.x + 4.0, 3.0 * s.x * s.x * s.x - 6.0 * s.x * s.x + 4.0, t.x * t.x * t.x) / 6.0, b = vec4(s.y * s.y * s.y, 3.0 * t.y * t.y * t.y - 6.0 * t.y * t.y + 4.0, 3.0 * s.y * s.y * s.y - 6.0 * s.y * s.y + 4.0, t.y * t.y * t.y) / 6.0;
	vec4 da = vec4(-s.x * s.x, 3.0 * t.x * t.x - 4.0 * t.x, 1.0 + 2.0 * t.x - 3.0 * t.x * t.x, t.x * t.x) * 0.5, db = vec4(-s.y * s.y, 3.0 * t.y * t.y - 4.0 * t.y, 1.0 + 2.0 * t.y - 3.0 * t.y * t.y, t.y * t.y) * 0.5;
	p = vec3(0.0); du = p; dv = p;
	for (int y = 0; y < 4; y++) { vec3 r = vec3(0.0), d = r; for (int x = 0; x < 4; x++) { vec3 c = cape_at(i + ivec2(x - 1, y - 1), row); r += c * a[x]; d += c * da[x]; } p += r * b[y]; du += d * b[y]; dv += r * db[y]; }
}
vec4 look(int i, int row) { return texelFetch(guise, ivec2(i, row), 0); }
float bump3(vec3 d, vec3 r) { d /= r; return exp(-dot(d, d)); }
// Everybody has the same head. Its proportions, and all that grows or sits on it, are drawn out here before it moves with the neck.
vec3 likeness(vec3 v, vec3 n, int row) {
	vec4 a = look(12, row), b = look(13, row); float side = v.x < 0.0 ? -1.0 : 1.0; vec3 m = vec3(abs(v.x), v.yz);
	if (part == 2 || part == 3) {
		vec3 c = vec3(0.0, clamp(v.y, 1.60, 1.71), -0.01), d = v - c; float l = length(d), full = look(3, row).a; if (part == 2) v += d / max(l, 0.01) * max(l - 0.095, 0.0) * full * (full > 0.0 ? 0.55 : 0.42);
		float len = part == 2 ? look(4, row).a : look(5, row).a * 1.5; if (hang > 0.0) v.y -= max(hang - v.y, 0.0) * len * 0.42;
		float hat = part == 2 ? look(2, row).a : 0.0;
		if (hat > 1.5) {   // under a hood: what would poke through lies against it
			vec3 q = (v - vec3(0.0, 1.688, -0.010)) / vec3(0.124, 0.155, 0.146); float t = length(q); if (v.y > 1.60 && t > 1.0) v = vec3(0.0, 1.688, -0.010) + q / t * vec3(0.124, 0.155, 0.146);
			else if (v.y <= 1.60) { vec2 r = mix(vec2(0.112, 0.122), vec2(0.150, 0.150), smoothstep(1.54, 1.44, v.y)), p = (v.xz - vec2(0.0, -0.005)) / r; float u = length(p); if (u > 1.0) v.xz = vec2(0.0, -0.005) + p / u * r; }
		} else if (hat > 0.5) { vec3 r = vec3(0.104, 0.112, 0.124), q = (v - vec3(0.0, 1.690, -0.018)) / r; float t = length(q); if (t > 1.0) v = mix(v, vec3(0.0, 1.690, -0.018) + q / t * r, smoothstep(1.665, 1.715, v.y)); }   // under a wrap only the crown of the head
		m = vec3(abs(v.x), v.yz); side = v.x < 0.0 ? -1.0 : 1.0;
	}
	if (part == 4) { vec3 d = v - vec3(0.0, 1.690, -0.018); v += normalize(d) * look(1, row).a * smoothstep(1.60, 1.66, v.y); m = vec3(abs(v.x), v.yz); }
	float head = smoothstep(1.500, 1.545, v.y), fore = smoothstep(0.04, -0.05, v.z);
	v.x *= 1.0 + 0.075 * a.x * head * smoothstep(1.86, 1.70, v.y) + 0.17 * a.y * smoothstep(1.645, 1.585, v.y) * smoothstep(1.505, 1.555, v.y) * mix(0.35, 1.0, fore);
	float ch = smoothstep(1.592, 1.556, v.y) * head * fore * (1.0 - smoothstep(0.02, 0.07, m.x)); v.y -= 0.013 * a.z * ch; v.z -= 0.007 * a.z * ch;
	float k = bump3(m - vec3(0.054, 1.622, -0.088), vec3(0.020, 0.020, 0.030)); v += vec3(side * 0.0065, 0.0, -0.0045) * a.w * k;
	if (part < 2) {
		k = bump3(v - vec3(0.0, 1.626, -0.130), vec3(0.017, 0.020, 0.024)); v.z -= 0.0095 * b.x * k; v.x *= 1.0 + 0.34 * b.x * k;
		k = bump3(m - vec3(0.0375, 1.665, -0.088), vec3(0.020, 0.013, 0.030)); v.xy += vec2(side * (m.x - 0.0375), v.y - 1.665) * vec2(0.13, 0.42) * b.y * k;
		k = bump3(v - vec3(0.0, 1.5855, -0.120), vec3(0.026, 0.010, 0.026)); v.z -= 0.0042 * b.z * k; v.y += (v.y - 1.5855) * 0.55 * b.z * k;
		if (dye == 3) v += n * 0.0011 * b.w;
	}
	return v;
}
// The pattern along a hem. uv.x counts its repeats, uv.y - 1 is the height above the edge.
vec3 hem(vec3 c, vec2 uv, vec4 e) {
	float h = uv.y - 1.0, px = max(fwidth(uv.y), 0.0004), a = fract(uv.x), y = (h - 0.012) / 0.046, s = px / 0.046, m = 0.0; int id = int(e.a + 0.5); if (id == 0 || h < 0.0 || h > 0.07) return c;
	float rails = max(smoothstep(0.11 + s, 0.11, abs(y - 0.03)), smoothstep(0.11 + s, 0.11, abs(y - 0.97)));
	switch (id) {
		case 1: m = smoothstep(0.5 + s, 0.5, abs(y - 0.5)); break;
		case 2: m = max(smoothstep(0.10 + s, 0.10, abs(y - 0.12)), smoothstep(0.24 + s, 0.24, abs(y - 0.68))); break;
		case 3: { ivec2 q = ivec2(int(a * 7.0), int(floor((y - 0.14) / 0.72 * 5.0))); if (q.y >= 0 && q.y < 5) { const int KEY[5] = int[](95, 81, 85, 69, 125); m = float((KEY[q.y] >> q.x) & 1); } m = max(m, rails); break; }
		case 4: m = max(smoothstep(0.13 + s, 0.13, abs(y - 0.5 - 0.30 * sin(uv.x * TAU))), max(smoothstep(0.09 + s, 0.09, abs(y + 0.02)), smoothstep(0.09 + s, 0.09, abs(y - 1.02)))); break;
		case 5: { vec2 q = abs(vec2(a - 0.5, (y - 0.5) * 0.8)); float d = q.x + q.y + 1.9 * sqrt(q.x * q.y); m = max(smoothstep(0.40 + s, 0.40, d), smoothstep(0.09 + s, 0.09, length(vec2(abs(a - 0.5) - 0.5, (y - 0.5) * 0.8)))); break; }
		case 6: { vec2 q = vec2(fract(uv.x * 2.0) - 0.5, (y - 0.5) * 1.1); q.y = abs(q.y) - 0.23; q = mat2(vec2(0.76, 0.64), vec2(-0.64, 0.76)) * q; m = max(smoothstep(0.23 + s, 0.23, length(q * vec2(1.0, 2.1))), smoothstep(0.045 + s, 0.045, abs(y - 0.5))); break; }
	}
	return mix(c, e.rgb, mix(m, 0.5 * smoothstep(0.5 + s, 0.5, abs(y - 0.5)), smoothstep(0.15, 0.5, s)) * 0.92);
}
global uniform vec3 house1; global uniform vec3 house2; global uniform vec3 house3; global uniform vec3 house4;   // the four houses, in the colours that are chosen
const vec3 HOUSE[6] = vec3[](vec3(.60,.24,.05), vec3(.20,.012,.012), vec3(.02,.07,.24), vec3(.42,.27,.03), vec3(.03,.12,.03), vec3(.40,.36,.30));
#endif

mat2 rot2(float a) { float s = sin(a), c = cos(a); return mat2(vec2(c, s), vec2(-s, c)); }
float hash1(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

#ifndef FIGURE
#include "res://shaders/pool.gdshaderinc"
// The little waves on every stream: how high, and how they slope along x and z. What floats there rides the same sum, see `ripple` in native/src/belts.rs.
vec3 ripple(vec2 q, float t, float v) {
	float a = 0.011 + 0.0007 * v, p = 1.7 * q.x + 1.1 * q.y - 2.3 * t, r = -1.3 * q.x + 2.1 * q.y - 3.1 * t + 1.7, u = 3.3 * q.x - 0.7 * q.y - 4.3 * t;
	return a * vec3(sin(p) + 0.7 * sin(r) + 0.5 * sin(u), 1.7 * cos(p) - 0.91 * cos(r) + 1.65 * cos(u), 1.1 * cos(p) + 1.47 * cos(r) - 0.35 * cos(u));
}
// Everything a building does is worked out here from four numbers that change only when it starts, stops, aims or is hit:
// INSTANCE_CUSTOM.x how far its gears had turned, y how fast they turned then and are to turn (two numbers up to 250), z what it is
// (1 a thing, 2 a machine, 3 one without power, plus 8 times its damage, plus 4096 for a belt and its speed), w when that was.
// So a machine runs up and down in its own time, nothing jumps, and it costs the processor nothing per frame. See BuildView._gear.
const float LAG = 1.7, T60 = 0.10471976;   // whole multiples of T60 come round every minute, so the clock may be wound back
float ease5(float a, float b, float x) { x = clamp((x - a) / (b - a), 0.0, 1.0); return x * x * x * (x * (x * 6.0 - 15.0) + 10.0); }
mat3 about_x(float a) { float s = sin(a), c = cos(a); return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c)); }
mat3 about_y(float a) { float s = sin(a), c = cos(a); return mat3(vec3(c, 0, -s), vec3(0, 1, 0), vec3(s, 0, c)); }
mat3 about_z(float a) { float s = sin(a), c = cos(a); return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1)); }
// Looks one way, waits, turns, looks another way. -1 to 1.
float look(float t, float seed, float hold) { float k = t / hold + seed * 37.0, i = floor(k); vec2 h = fract(sin(vec2(i, i + 1.0) * 12.9898 + seed * 78.233) * 43758.5453) * 2.0 - 1.0; return mix(h.x, h.y, ease5(0.0, 0.32, k - i)); }
const float TL = 1.45, TR = 0.56;   // half the length of a harvester's track between its end wheels, and their radius with the plates on. tools/blender/models.py
vec4 tread(float s) {   // a point of the track: ahead, up, and how far the plate there has turned over
	float l = 2.0 * TL, a = PI * TR; s = mod(s, 2.0 * (l + a)); if (s < l) return vec4(TL - s, -TR, 0.0, 0.0); s -= l; if (s < a) { float q = s / TR; return vec4(-TL - TR * sin(q), -TR * cos(q), q, 0.0); }
	s -= a; if (s < l) return vec4(s - TL, TR, PI, 0.0); float q = (s - l) / TR; return vec4(TL + TR * sin(q), TR * cos(q), PI + q, 0.0);
}
// A harvester's track unit after it ran so many metres: the plates go round, the wheels turn.
mat3 track(float metres, vec3 v, vec2 uv, vec2 uv2, out vec3 from, out vec3 to) {
	from = vec3(uv.y, uv2.x, uv2.y); to = from; if (uv.x > 10.0) return about_x(-metres * TAU / (4.0 * TL + TAU * TR) * (abs(from.z) > 1.1 ? 3.0 : 6.0));   // whole turns in a lap, as metres start over after one
	 if (uv.x > 0.5) return mat3(1.0);
	vec2 q = vec2(-v.z, v.y), n = vec2(q.x - clamp(q.x, -TL, TL), q.y); float len = max(length(n), 0.001);
	float s = abs(q.x) <= TL ? (q.y < 0.0 ? TL - q.x : 3.0 * TL + PI * TR + q.x) : (q.x < 0.0 ? 2.0 * TL + TR * acos(clamp(-n.y / len, -1.0, 1.0)) : 4.0 * TL + PI * TR + TR * acos(clamp(n.y / len, -1.0, 1.0)));
	vec4 a = tread(s), b = tread(s + metres); from = vec3(v.x, a.y, -a.x); to = vec3(v.x, b.y, -b.x); return about_x(-(b.z - a.z));
}
// Small moving parts of a hull: uv.x what it does, the rest where it turns.
mat3 rigged(vec2 uv, vec2 uv2, float work, float act, out vec3 from, out vec3 to) {
	int k = int(uv.x + 0.5); from = vec3(uv.y, uv2.x, uv2.y); to = from; float w = work * T60 * 19.0, f = fract(work / 4.0);
	switch (k) {
		case 1: return about_x(-w);
		case 2: return about_z(w);
		case 3: return about_y(w * 3.0);
		case 8: return about_y(work * T60 * 9.0);
		case 4: to.y += 0.13 * sin(w); break;
		case 5: to.y -= 0.13 * sin(w); break;
		case 6: return about_x(0.17 * sin(w));
		case 9: { float t = TIME, h = act * (0.88 + 0.17 * sin(t * 4.1 + from.x * 9.0 + from.z * 5.0) + 0.10 * sin(t * 6.7 - from.z * 13.0)); return mat3(vec3(0.35 + 0.65 * act, 0.0, 0.0), vec3(sin(t * 2.9 + from.z * 7.0) * 0.13, 0.10 + h, cos(t * 2.4 + from.x * 7.0) * 0.13), vec3(0.0, 0.0, 0.35 + 0.65 * act)); }   // a tongue of fire: embers when nothing feeds it
		case 10: { float g = fract(work / 3.0 + from.z * 3.1); to.y -= 4.0 * g * g; return mat3(step(0.001, act) * smoothstep(0.0, 0.12, g)); }   // a drop
		case 11: return about_y(-work * T60 * 6.0);
		case 7: return about_x(0.34 * sin(work * T60 * 7.0 - from.y * 1.1) * (0.35 + 0.65 * act));
	}
	return mat3(1.0);
}
// -> how the point is turned, about `from`, which ends up at `to`.
vec2 swell(vec2 q) { return vec2(q.x * 7.0 + TIME * 1.1, q.y * 6.0 - TIME * 0.8 + sin(q.x * 4.0 + TIME * 0.5) * 1.5); }   // the sand in the planning basin
// A beast of the field, in pieces made by Beast in tools/blender/eden.py. uv, uv2: which piece, and after the point how high the belly is; the joint it turns about.
// 30 trunk, 31 32 front legs, 33 34 hind legs, 35 neck, 39 head (x: how long the neck is), 36 tail, 37 38 wings. Odd is left.
// c, see NativeHerdView in native/src/herd.rs: the step as it is drawn, 0 to 63, and after the point as it is. Stride. How low the neck is. 0 to 1 lying, 1 to 2 flying.
// Feet go by the step as it is, so that they stay where they stand. The rest is drawn on twos, like people.
mat3 beast(vec4 c, vec3 v, vec2 uv, vec2 uv2, out vec3 from, out vec3 to) {
	int k = int(uv.x); float low = fract(uv.x), t = fract(c.x), p = floor(c.x) / 64.0, stride = c.y, lie = clamp(c.w, 0.0, 1.0) * step(c.w, 1.0), fly = clamp(c.w - 1.0, 0.0, 1.0), clock = TIME, own = t * 6.283 * (1.0 - stride); vec3 at = vec3(uv.y, uv2);
	vec3 sit = vec3(0.0, low * (-0.96 * lie - 0.07 * stride + 0.055 * stride * cos(p * 12.566) - 0.17 * c.z * clamp(0.5 - (k == 30 ? v.z : at.z) / low, 0.0, 1.2)), 0.0);   // the trunk goes down in the middle of every step, and in front when it grazes
	from = v; to = v + sit;
	if (k == 30) { float b = 1.0 + 0.013 * sin(clock * 1.7 + own) * (1.0 - stride); to = v * vec3(b, 1.0, 1.0) + sit; return mat3(1.0); }
	if (k >= 31 && k <= 34) {
		bool hind = k > 32; float L = at.y, pair = smoothstep(0.6, 1.0, stride), on_ = 0.62 - 0.40 * pair, A = 0.55 * stride, reach = L * tan(A) * step(0.02, stride);
		float f = fract(t + (k == 33 ? 0.0 : k == 31 ? mix(0.25, 0.5, pair) : k == 34 ? 0.5 : mix(0.75, 1.0, pair))), air = max(f - on_, 0.0) / (1.0 - on_), e = smoothstep(0.0, 1.0, air);
		float along = f < on_ ? mix(-reach, reach, f / on_) : mix(reach, -reach, e), lift = sin(3.1416 * air) * L * (0.10 + 0.16 * stride) * smoothstep(0.0, 0.25, stride);   // +z is behind it
		along += lie * L * (hind ? -0.42 : 0.30) + fly * L * 0.85; lift += fly * L * 0.45;
		float d = clamp((at.y - v.y) / (L * 0.86), 0.0, 1.0), up = L + sit.y, high = up - lift, whole = sqrt(high * high + along * along), bend = 0.42 * sqrt(max(L * L - whole * whole, 0.0)) * (hind ? 1.0 : -1.0) * (1.0 - 0.5 * fly - 0.5 * lie);
		to = v + vec3(lie * (v.x > 0.0 ? 0.22 : -0.22) * L * sin(d * 3.1416), mix(sit.y, lift, d), along * d + bend * sin(d * 3.1416) * (air > 0.0 || lie + fly > 0.0 ? 1.0 : 0.6));
		float lean = atan(along + bend * 3.0 * cos(d * 3.1416), high) * smoothstep(0.0, 0.1, d) * smoothstep(1.0, 0.86, d); return about_x(-lean);
	}
	if (k == 35 || k == 39) {   // it bends down until its mouth is at the grass, however long the neck is, and the head hangs from its end
		vec3 b = vec3(0.0, at.y, at.z); float l = at.x, far = (b.y - 0.9 * l) / l, deep = 1.05 + asin(clamp(far, -1.0, 0.95)), longer = mix(1.0, clamp(far, 1.0, 1.7), c.z), a = -deep * c.z + 0.16 * lie + 0.05 * stride * sin(p * 12.566 + 0.8) - 0.22 * pow(stride, 3.0) + fly * -0.45;
		if (k == 35) { float u = dot(v - b, vec3(0.0, 0.866, -0.5)) / l; mat3 n = about_x(a * smoothstep(-0.10, 0.85, u)); from = v; to = b + sit + n * (v - b + vec3(0.0, 0.866, -0.5) * l * (longer - 1.0) * clamp(u, 0.0, 1.0)); return n; }   // it bends like a bough
		mat3 m = about_x(a);
		vec3 J = b + l * vec3(0.0, 0.866, -0.5); from = J; to = b + sit + m * (J - b) * longer; return about_x(-0.95 * c.z + 0.05 * sin(clock * 4.2 + own) * c.z);
	}
	if (k == 36) { from = at; to = at + sit; return about_y(0.10 * sin(clock * 2.3 + own) + 0.16 * stride * sin(p * 6.283)) * about_x(0.10 * stride - 0.10 * lie + 0.05 * sin(clock * 1.3 + own)); }
	if (k == 37 || k == 38) {   // from its side out into the air: rolled flat, turned forwards, and longer
		float s = k == 38 ? 1.0 : -1.0, w = smoothstep(0.0, 1.0, fly); vec3 q = (v - at) * vec3(1.0, 1.0 + 0.3 * w, 1.0 + 0.7 * w); mat3 m = about_z(s * 0.9 * sin(p * 6.283) * w) * about_y(s * 1.25 * w) * about_z(s * 1.57 * w); from = v; to = at + sit + m * q; return m;
	}
	return mat3(1.0);
}
// A servant of clay, see tools/blender/eden.py. Its pieces: 1 trunk, 2 3 arms, 4 5 legs, 6 head, 7 the cracks. uv.y and uv2 say where each turns.
// c, see NativeClayView in native/src/clay.rs: share of a stride, how far it strides, arms: carrying 0 to 1, and in twos the hundredths at work. 0 to 1 how dry, 1 to 2 how cracked.
mat3 servant(vec4 c, vec3 v, vec2 uv, vec2 uv2, out vec3 from, out vec3 to) {
	int k = int(uv.x + 0.5); float work = floor(c.z * 0.5) / 100.0, hold = c.z - 200.0 * work, w = c.x * 6.2832, dry = smoothstep(0.5, 1.0, c.w), clock = floor(TIME * 12.0) / 12.0;
	vec3 at = vec3(uv.y, uv2), sit = vec3(0.0, 0.030 * c.y * cos(2.0 * w) - 0.030 * c.y - 0.02 * dry + 0.012 * work * sin(clock * 11.0), 0.0); from = at; to = at + sit; float s = k == 2 || k == 5 ? 1.0 : -1.0;
	if (k == 2 || k == 3) return about_x(mix(mix(0.75 * c.y * sin(w) * s, 1.42, hold), 1.05 + 0.65 * sin(clock * 11.0 + s * 0.9), work) - 0.1 * dry) * about_z(at.x > 0.0 ? 0.10 : -0.10);
	if (k == 4 || k == 5) { to = at + vec3(0.0, max(sit.y, 0.0), 0.0); return about_x(0.62 * c.y * sin(w) * s); }
	if (k == 6) return about_z(0.07 * c.y * sin(w)) * about_x(-0.30 * dry - 0.12 * work + 0.04 * sin(clock * 1.7 + c.x * 6.0) * (1.0 - c.y));
	if (k == 7) { from = at; to = at + sit; return mat3(1.0) * mix(0.86, 1.0, smoothstep(1.0, 1.35, c.w)); }   // they lie within until it is parched
	return mat3(1.0);
}
mat3 clockwork(vec4 c, vec3 v, vec2 uv, vec2 uv2, vec3 sun, float seed, float work, float act, out vec3 from, out vec3 to) {
	from = vec3(0.0); to = from; float since = max(gears.x - c.w, 0.0);
	switch (anim) {
		case 1: return about_y(work * T60 * 57.0);   // a fan
		case 2: return about_z(gears.y * floor(17.0 + seed * 7.0) / 20.0);   // blades in the wind
		case 3: return about_x(0.07 * smoothstep(0.0, 0.07, beat) * exp(-beat * 4.5) * act);   // a horn: rocks back as it sounds
		case 26: { float f = smoothstep(0.0, 1.0, min(beat * 1.25, 1.0)); from = v; to = (v * (0.55 + 2.1 * f) + vec3(0.12, 0.62, -0.62) * 1.9 * f) * act * step(beat, 0.8); break; }   // its rings of light
		case 4: {   // an arm at the bench: one long sweep from side to side that dips at either end, like someone stirring. Nothing stops, nothing snaps
			float a = work * T60 * 6.0, dip = pow(max(0.5 - 0.5 * cos(2.0 * a - 0.5), 0.0), 2.4); return about_y(0.52 * sin(a + 0.22 * sin(2.0 * a))) * about_x(0.09 * cos(2.0 * a) - 0.46 * dip) * about_z(0.09 * cos(a)); }
		case 5: return about_y(look(gears.x, seed, 16.0) * 1.4);
		case 16: return about_y(look(gears.x, seed, 6.4) * 2.2);
		case 11: case 12: {   // a drill: winds its way down and up again like a deep breath
			float a = work * T60 * 5.0, deep = 0.5 - 0.5 * cos(a - 0.35 * sin(a)); to = vec3(sin(work * T60 * 23.0), 0.0, cos(work * T60 * 19.0)) * 0.007 * act; to.y = -deep * (anim == 11 ? 0.24 : 0.55); return about_y(work * T60 * 38.0 + 0.5 * sin(a)); }
		case 13: case 18: {   // a gun: x from where, y to where it turns, w since when, z when it fired
			float t = max(gears.x - c.z, 0.0), kick = anim == 13 ? 0.16 * smoothstep(0.0, 0.025, t) * exp(-t * 7.0) : 0.42 * smoothstep(0.0, 0.04, t) * exp(-t * 1.8); mat3 m = about_y(mix(c.x, c.y, ease5(0.0, 1.3, since))); to = m * vec3(0.0, 0.0, kick); return m * about_x(kick * (anim == 13 ? 0.22 : 0.10)); }
		case 14: { float a = 0.4189; vec2 d = normalize(sun.xz + 1e-5); float q = gears.w, s_ = sin(q), k = 1.0 - cos(q); vec3 x = vec3(d.y, 0.0, -d.x);   // leans to the sun
			mat3 lean = mat3(vec3(1.0 - k * x.z * x.z, x.z * s_, k * x.x * x.z), vec3(-x.z * s_, cos(q), x.x * s_), vec3(k * x.x * x.z, -x.x * s_, 1.0 - k * x.x * x.x)); return lean * about_x(-a); }
		case 15: to = vec3(0.03 * sin(work * T60 * 24.0) * act, 25.0 * fract(work / 6.0), 0.0); break;   // baskets 25 m apart, STEP in eden.py: each goes up to the place of the next one, then it starts over, and nobody sees that
		case 33: return about_y(TIME * 0.006 + seed * 6.28);   // a cloud turns, hardly to be seen
		case 17: { float up = smoothstep(0.0, 0.10, since) - ease5(1.3, 5.5, since); return about_x(1.15 * up + 0.16 * exp(-since * 4.0) * sin(since * 26.0) * smoothstep(0.06, 0.14, since)); }   // the throwing arm: up at once, wound down slowly
		case 19: { float up = mix(c.x, c.y, ease5(0.0, c.y > 0.5 ? 0.42 : 1.1, since)); from = v; to = vec3(v.x, min(v.y + up * 2.62, 2.60 + v.y * 0.04), v.z); break; }   // a shutter: its slats go up behind the lintel
		case 32: return beast(c, v, uv, uv2, from, to);
		case 37: return servant(c, v, uv, uv2, from, to);
		case 38: return about_y(TIME * 3.4);   // the potter's wheel
		case 10: return track(c.x, v, uv, uv2, from, to);
		case 9: return rigged(uv, uv2, work, act, from, to);
		// stations. x eases to 1 while somebody works there
		case 20: from = v; to = vec3(v.x, v.y * (1.0 - 0.93 * c.x), v.z); break;   // slats fold up under the lintel
		case 21: return about_y(TIME * 0.15 + c.x * 5.0 + sin(TIME * 0.9) * 0.4 * c.x);
		case 22: { vec2 u = swell(v.xz); from = v; to = v + vec3(0.0, (0.003 + 0.012 * c.x) * (1.0 - smoothstep(0.62, 0.88, length(v.xz))) * (sin(u.x) + sin(u.y)), 0.0); break; }
		case 23: { float f = fract(TIME * 0.45); to.y = -c.x * 0.24 * (smoothstep(0.0, 0.22, f) - smoothstep(0.26, 1.0, f)); break; }
		case 24: return about_x(TIME * 9.0 * step(0.5, c.x));
		// tracks: c is how much higher each edge lies than the middle, front, right, back, left. The rails bend to meet those of the next tile
		case 27: { vec2 q = smoothstep(vec2(0.45), vec2(1.0), abs(v.xz)); from = v; to = v + vec3(0.0, q.y * (v.z < 0.0 ? c.x : c.z) + q.x * (v.x > 0.0 ? c.y : c.w), 0.0); break; }
		case 28: from = v; to = v + vec3(0.0, mix(c.x, c.y, clamp(atan(v.z + 1.0, 1.0 - v.x) / (PI * 0.5), 0.0, 1.0)), 0.0); break;
		case 31: from = v; to = vec3(0.0, -2.6, 0.0) + (c.x > 0.0 ? v + vec3(0.0, c.x * 2.6, 0.0) : vec3(0.0)); break;   // what lies in a stop rises through its floor. While there is none all of it is one point, which nobody draws
		case 34: { float k = c.z > 0.5 ? c.x : 1.0; from = v; to = vec3(v.x, v.y * k, v.z) * step(0.001, k); break; }   // a crop as high as it has grown, and what lies on a table: at 0 all of it is one point. A single model has all of it
		case 35: {   // bees go round their hives and up and down on the way. At 0 they stay at home
			float a = TIME * 0.45 + seed * 6.28; mat3 m = about_y(a); from = v; to = m * (v + vec3(0.0, 0.09 * sin(TIME * 1.3 + 2.0 * atan(v.z, v.x)), 0.0)) * (c.z > 0.5 ? c.x : 1.0); return m; }
		case 36: {   // a length of cloth that hangs from a rod at 3.9 m: the further down, the further it goes with the wind
			float far = max(3.9 - v.y, 0.0), t = TIME + seed * 6.28; from = v;
			to = v + vec3(0.0, 0.0, far * far * (0.022 + 0.05 * storm) * sin(t * 1.3 + v.x * 0.9) + far * 0.035 * (1.0 + 2.0 * storm) * sin(t * 2.9 - far * 2.1 + v.x * 2.3)); return mat3(1.0); }
		case 25: {   // a windsock hangs, and stands out in a storm
			float far = max(v.x - 0.45, 0.0), d = -0.55 * (1.0 - min(storm * 1.5, 1.0)) + sin(TIME * 0.7) * 0.10; vec3 q = v; q.y += far * d + sin(far * 3.0 - TIME * (4.0 + storm * 6.0)) * 0.05 * far; q.z += sin(far * 2.2 - TIME * 3.1) * 0.05 * far;
			mat3 m = about_y(sin(TIME * 0.31) * 0.5 + sin(TIME * 0.83) * 0.2); from = v; to = m * q; return m; }
	}
	return mat3(1.0);
}
#endif

#ifdef ARMED
#include "res://shaders/imbued.gdshaderinc"
varying float arm_cut;
#endif
void vertex() {
	baked = COLOR; shift = vec3(0.0); lamp = 1.0; harm = 0.0; big = max(pow(abs(determinant(mat3(MODEL_MATRIX))), 0.33333), 0.001); run = vec3(0.0);
#ifdef FIGURE
	who = INSTANCE_CUSTOM; int code = int(who.y + 0.5); int row = int(who.x + 0.5), slot = (code >> 3) & 31, me = code >> 8; tone = dye >= 0 ? look(dye, me).rgb : tint; hemmed = part == 6 ? look(11, me) : vec4(0.0); seam_at = UV2; who.y = float(code & 7); if (light) { lamp += look(10, me).a * 3.0; }   // they speak: it shines
	int k = int(UV.x * 256.0); int j = min(k >> 4, 15) * 3, o = min(k & 15, 15) * 3; float m = UV.y;   // two joints and the share of the second
	if (UV.x < 0.999 && UV.y > 1.5) { m = float(o / 3 != int(texelFetch(joints, ivec2(48, row), 0).x + 0.5)) * 9.0; o = j; }   // a part of a tool: which one
	const vec4 chest = vec4(0.0, 1.28, 0.02, 1.0); bool mine = false, bare = false; bool away = m > 1.5; m = away ? 0.0 : m;
	bool cloth = UV.x >= 0.999; if (cloth) { j = 9; o = 9; m = 0.0; }
	vec4 a = mix(texelFetch(joints, ivec2(j, row), 0), texelFetch(joints, ivec2(o, row), 0), m), b = mix(texelFetch(joints, ivec2(j + 1, row), 0), texelFetch(joints, ivec2(o + 1, row), 0), m), c = mix(texelFetch(joints, ivec2(j + 2, row), 0), texelFetch(joints, ivec2(o + 2, row), 0), m);
	if (!cloth && !away && (j == 27 || o == 27 || j == 15 || o == 15)) {   // from the wrist down the hand turns with what it holds
		float w = smoothstep(0.905, 0.850, VERTEX.y); int h = VERTEX.x > 0.0 ? 49 : 52;
		if (w > 0.0) { a = mix(a, texelFetch(joints, ivec2(h, row), 0), w); b = mix(b, texelFetch(joints, ivec2(h + 1, row), 0), w); c = mix(c, texelFetch(joints, ivec2(h + 2, row), 0), w); }
	}
	op = VERTEX; on = NORMAL; limb = cloth ? 0.0 : (UV.y > 1.5 ? 2.0 : float((j >= 12 && j <= 15) || (j >= 24 && j <= 27) || (o >= 12 && o <= 15) || (o >= 24 && o <= 27)));
	if (limb > 0.5 && distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(dot(texelFetch(joints, ivec2(3, row), 0), vec4(0.0, 1.5, 0.02, 1.0)), dot(texelFetch(joints, ivec2(4, row), 0), vec4(0.0, 1.5, 0.02, 1.0)), dot(texelFetch(joints, ivec2(5, row), 0), vec4(0.0, 1.5, 0.02, 1.0)), 1.0)).xyz) < 0.50) { if (limb < 1.5) { float shows = texelFetch(joints, ivec2(48, row), 0).y; bare = shows > 0.5; if (shows > 1.5) { limb = 0.75; } if (!(bare && (j == 15 || j == 27) && (o == 15 || o == 27 || m < 0.5))) { away = true; mine = true; } } else { limb = 3.0; } }   // your own arms are never in your view, only what they hold, and forearms and hands while a weapon is in them or they climb. That is 3: before your own eyes
	bool skull = (j == 6 ? 1.0 - m : 0.0) + (o == 6 ? m : 0.0) > 0.45; vec4 nape = vec4(0.0, 1.50, 0.02, 1.0);
	if (part > 0 && part < 5 && ((j == 6 && m < 0.999) || o == 6)) VERTEX = mix(VERTEX, likeness(VERTEX, NORMAL, me), 1.0);
	if (skull || cloth) { vec4 na = texelFetch(joints, ivec2(3, row), 0), nb = texelFetch(joints, ivec2(4, row), 0), nc = texelFetch(joints, ivec2(5, row), 0); nape = vec4(dot(na, nape), dot(nb, nape), dot(nc, nape), 1.0); }
	if (cloth) {
		vec3 p, du, dv; cape_surface(vec2(UV.x - 1.0, UV.y), slot, p, du, dv); vec3 n = unit(cross(dv, du)); float side = COLOR.a; op = vec3(UV.x - 1.0, 1.0 - UV.y, 0.0); on = vec3(0.0, 0.0, side > 0.5 ? 1.0 : -1.0);
		p += n * (side - 0.5) * 0.012; n = side > 0.5 ? n : -n; vec3 x = unit(du), y = unit(-dv);
		if (slot > 0) { a = vec4(1, 0, 0, 0); b = vec4(0, 1, 0, 0); c = vec4(0, 0, 1, 0); }
		vec4 v = vec4(p, 1.0); VERTEX = vec3(dot(a, v), dot(b, v), dot(c, v)); NORMAL = unit(vec3(dot(a.xyz, n), dot(b.xyz, n), dot(c.xyz, n)));
		vec3 zz = unit(cross(x, y)); mat3 mm = mat3(MODEL_MATRIX) * mat3(vec3(a.x, b.x, c.x), vec3(a.y, b.y, c.y), vec3(a.z, b.z, c.z)); bx = unit(mm * x); by = unit(mm * y); bz = unit(mm * zz);
	} else {
	if (bare && !away && op.y > 0.895) {   // through your own eyes a wide sleeve would fill the picture: it lies close about the forearm and begins only short of the elbow
		float y = min(op.y, 1.06); vec3 axis = vec3(sign(op.x) * (0.240 - 0.002 * clamp((y - 0.815) / 0.345, 0.0, 1.0)), y, -0.045 * clamp((1.16 - y) / 0.345, 0.0, 1.0)); vec3 out_ = vec3(VERTEX.x - axis.x, 0.0, VERTEX.z - axis.z); float r = length(out_), lim = 0.040;
		VERTEX = axis + out_ * (r > lim ? (lim + (r - lim) * 0.08) / r : 1.0);
	}
	vec4 v = vec4(VERTEX, 1.0); VERTEX = vec3(dot(a, v), dot(b, v), dot(c, v)); NORMAL = unit(vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL)));
	bx = vec3(a.x, b.x, c.x); by = vec3(a.y, b.y, c.y); bz = vec3(a.z, b.z, c.z);
	mat3 mm = mat3(MODEL_MATRIX); bx = unit(mm * bx + 1e-6); by = unit(mm * by + 1e-6); bz = unit(mm * bz + 1e-6);
	if (away) VERTEX = mine ? vec3(dot(texelFetch(joints, ivec2(3, row), 0), chest), dot(texelFetch(joints, ivec2(4, row), 0), chest), dot(texelFetch(joints, ivec2(5, row), 0), chest)) : vec3(0.0, -50.0, 0.0);   // down there the seams of the sleeves reach after them, and who dives sees that
	if (mine && bare) { int h = op.x > 0.0 ? 27 : 15; vec4 elbow = vec4(op.x > 0.0 ? 0.238 : -0.238, 1.16, 0.0, 1.0); VERTEX = vec3(dot(texelFetch(joints, ivec2(h, row), 0), elbow), dot(texelFetch(joints, ivec2(h + 1, row), 0), elbow), dot(texelFetch(joints, ivec2(h + 2, row), 0), elbow)); }   // a sleeve that is shown ends at the elbow
	if (light) {   // a halo has no edge: whoever looks at it sees the whole ring, behind the head
		vec4 h = vec4(0.0, 1.710, 0.0, 1.0); vec3 hw = (MODEL_MATRIX * vec4(dot(a, h), dot(b, h), dot(c, h), 1.0)).xyz, to = unit(CAMERA_POSITION_WORLD - hw), sx = unit(cross(INV_VIEW_MATRIX[1].xyz, to));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(hw - to * 0.15 + sx * op.x + cross(to, sx) * (op.y - 1.710), 1.0)).xyz;
	}
	if (skull && distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * nape).xyz) < 0.50) { VERTEX = nape.xyz; }   // you do not see your own head. Your shadow keeps it
	}
	if ((skull || cloth) && distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * nape).xyz) < 0.50) { VERTEX = nape.xyz; }   // you do not see your own head, nor the cape that swings past it when you stop. Your shadow keeps both
#ifdef WRAITH
	float beat12 = TIME; vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; run = vec3(who.w < -0.5 ? -who.w - 1.0 : 0.0, float(row) * 0.37, beat12);
	vec3 N = normalize(mat3(MODEL_MATRIX) * NORMAL); float n0 = textureLod(noise_t, at.xz * 0.45 + vec2(at.y * 0.35 - beat12 * 0.55, run.y), 1.0).r, high = smoothstep(0.2, 1.8, op.y);
#ifdef SHELL
	at += N * (0.015 + (0.030 + 0.13 * n0) * high) + vec3(0.0, 1.0, 0.0) * max(n0 - 0.40, 0.0) * (0.10 + 1.7 * high) * (0.4 + 0.6 * max(N.y, 0.0)); at += normalize(at - MAIN_CAM_INV_VIEW_MATRIX[3].xyz) * 0.34; shift = N; if (away) { at.y = -50.0; }   // it burns behind the body, never before it
	bool tool = m > 1.5 || (UV.x < 0.999 && UV.y > 1.5); if (tool || cloth) { at.y = -50.0; }
#else
	at += N * (n0 - 0.5) * 0.05 * (1.0 - smoothstep(0.02, 0.10, metallic)); shift = N;
#endif
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
#endif
#ifdef FIRE
	float t12 = TIME, up = -op.z - 0.115, wide = (op.x - 0.24) + (op.y - 0.815); run = vec3(up / 0.80, wide, t12 + float(row) * 0.37);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz * (0.025 + 0.05 * run.x) * (0.4 + textureLod(noise_t, vec2(up * 1.3, t12 * 0.9), 1.0).r); if (fract(INSTANCE_CUSTOM.y) < 0.1) { VERTEX = vec3(0.0, -50.0, 0.0); }
#endif
#else
	vec4 c = INSTANCE_CUSTOM; op = VERTEX; on = NORMAL; float seed = fract(float(INSTANCE_ID) * 0.6180), work = 0.0, act = 0.0; bool gun = anim == 13 || anim == 18, own = gun || anim == 10 || anim == 17 || anim == 19 || anim >= 27 && anim <= 30 || anim == 32; if (anim == 32) { seed = 0.0; }   // 30: what runs on a track
#ifndef ARMED
	if (!own && c.z > 0.5) {
		vec2 at = floor(MODEL_MATRIX[3].xz * 2.0 + 0.5); seed = fract(sin(dot(at, vec2(12.9898, 78.233))) * 437.5453);   // by place: another one's removal must not change it
		float since = max(gears.x - c.w, 0.0), v0 = floor(c.y / 256.0) / 250.0, v1 = mod(c.y, 256.0) / 250.0, lag = c.z >= 4096.0 ? 0.10 : LAG, e = exp(-since / lag); act = mix(v1, v0, e); work = c.x + v1 * since + (v0 - v1) * lag * (1.0 - e);
		if (c.z >= 4096.0) { run.z = c.z - 4096.0; }
		else {
			work += 0.18 * act * sin(work * T60 * 9.0 + seed * 6.28);   // gears ebb and swell like a mill in a stream
			float what = mod(c.z, 8.0); harm = floor(c.z / 8.0) / 15.0;
			if (what > 1.5) {   // at work: lit. Waiting for something: its lamps breathe. No power: dark, one flickers now and then
				float rest = what > 2.5 ? 0.02 + 0.5 * step(0.97, fract(sin(floor(gears.x * 9.0 + seed * 90.0) * 12.9898) * 437.5453)) : 0.05 + 0.60 * pow(max(0.5 + 0.5 * sin(gears.x * 1.9 + seed * 6.28), 0.0), 3.0); lamp = mix(rest, 1.0 + 0.10 * sin(work * 9.0) * sin(work * 5.3), act);
				if (anim == 0 || anim == 9) VERTEX.xz *= 1.0 + 0.0065 * act * sin(work * T60 * 22.0 - op.y * 1.3) * smoothstep(0.0, 1.0, op.y);   // it breathes while it works, from the foot upwards
			}
		}
	}
#endif
	// the lamps on the trim of a higher tier: 34 burns steadily, 35 swells slowly. Both only glimmer without power, see tools/blender/trims.py
	if (anim >= 34) { lamp = mod(c.z, 8.0) > 2.5 ? 0.15 : anim == 35 ? 0.62 + 0.5 * sin(TIME * 0.9 + fract(dot(MODEL_MATRIX[3].xz, vec2(0.131, 0.291))) * 6.28) : 1.0; }
	if (chevrons) { run.xy = MODEL_MATRIX[3].xz; vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 h = ripple(q.xz, gears.x, run.z); VERTEX.y += clamp(h.x + pool(q.xz).r, -0.13, 0.15) * smoothstep(0.75, 0.45, abs(anim >= 7 ? length(op.xz - vec2(anim == 8 ? 1.0 : -1.0, -1.0)) - 1.0 : op.x)); }
	if (anim == 29) {   // a horse's leg swings from the shoulder, what is below its knee trails behind. The same in steed.gdshader
		vec3 e = unit(MODEL_MATRIX[1].xyz), f = unit(cross(vec3(0.0, 1.0, 0.0), MODEL_MATRIX[0].xyz)); float back = dot(e, f); mat3 b = about_x(-(max(back, 0.0) * 1.5 + max(-back, 0.0) * 0.25) * smoothstep(-0.46, -0.58, VERTEX.y)); vec3 k = vec3(0.0, -0.52, 0.0); VERTEX = k + b * (VERTEX - k); NORMAL = b * NORMAL;
	}
	shift = fract(seed * vec3(1.0, 7.549, 15.698)); vec3 from, to; mat3 r = clockwork(c, VERTEX, UV, UV2, (gears.z > 9.0 ? vec3(0.0) : vec3(sin(gears.z), 0.0, cos(gears.z))) * mat3(MODEL_MATRIX), seed, work, act, from, to);
	if (anim == 22) { vec2 u = swell(VERTEX.xz); NORMAL = normalize(NORMAL - vec3(cos(u.x) * 7.0, 0.0, cos(u.y) * 6.0) * (0.003 + 0.012 * c.x) * (1.0 - smoothstep(0.62, 0.88, length(VERTEX.xz)))); }
#ifndef ARMED
	if (COLOR.a < 0.99 && !IN_SHADOW_PASS) {   // a rail or cable, alpha is ten times its radius: never thinner than a pixel, or it breaks into dashes
		float wide = COLOR.a * 0.1, dist = length((VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz), need = 1.25 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); VERTEX += NORMAL * max(0.0, min(need, wide * 6.0) - wide);
	}
#endif
	VERTEX = to + r * (VERTEX - from); NORMAL = r * NORMAL; mat3 mm = mat3(MODEL_MATRIX) * r; bx = unit(mm[0]); by = unit(mm[1]); bz = unit(mm[2]);
#ifdef ARMED
	imb = ivec2(int(mod(c.y, 16.0)), int(c.y / 16.0)); arm_cut = COLOR.a;
	if (c.x < UV2.x - 0.5 || c.x > UV2.y + 0.5) { VERTEX = vec3(0.0); }
#endif
#endif
}

// The pattern of a house on its cloth: 1 level stripes, 2 upright ones, 3 chequers, 4 spots, each so many metres from one to the next. It lies on the cloth as it was
// made, so it waves along. Too far away to be told apart it evens out.
vec3 blazoned(vec3 c, int k, vec3 p, vec3 n, float wide) {
	vec2 q = (abs(n.y) > 0.8 ? p.xz : vec2(abs(n.x) > abs(n.z) ? p.z : p.x, p.y)) / wide, w = fwidth(q) * 6.2832 + 0.001, s = sin(q * 6.2832); float m;
	if (k == 1) { m = s.y / w.y; } else if (k == 2) { m = s.x / w.x; } else if (k == 3) { m = s.x * s.y / max(w.x, w.y); } else { float d = length(fract(q) - 0.5); m = (0.33 - d) / (fwidth(d) + 0.001); }
	m = mix(clamp(m + 0.5, 0.0, 1.0), 0.35, smoothstep(2.0, 4.0, max(w.x, w.y)));
	return mix(c, dot(c, vec3(0.21, 0.72, 0.07)) > 0.1 ? c * 0.12 : vec3(0.80, 0.74, 0.60), m * 0.92);
}
#ifndef FIGURE
// The water of a stream at L metres down its line. -> strokes of light and the arrows, dark strokes, petals, how the bank frays.
// Two layers of strokes at two paces, longer the faster it runs. The arrows are bow waves, each a little different, that ride along: they show the way.
vec4 stream(float L, float side, float lane, float v, float px) {
	float t = gears.x * v, long = 1.0 + v * 0.10, d = L - t; vec4 a = texture(noise_t, vec2(d * 0.15 / long, side * 0.36 + lane)), b = texture(noise_t, vec2((L - t * 0.70) * 0.21 / long, side * 0.55 + lane * 3.1 + 0.4));
	float soft = 0.03 + px * 1.5 + v * 0.004, near = 1.0 - smoothstep(0.03, 0.12, px), cell = 2.1 * long, g = d / cell, id = floor(g); vec3 h = fract(sin(vec3(id, id + 0.37, id + 0.71) * 12.9898 + lane * 78.233) * vec3(437.5453, 951.135, 293.17));
	float off = side - (h.x - 0.5) * 0.34 + (a.g - 0.5) * 0.22, reach = 0.30 + h.y * 0.16, y = (g - id - 0.62) * cell + off * off * (1.5 + h.z) + (b.g - 0.5) * 0.16, thin = 1.0 - smoothstep(0.35, 1.0, abs(off) / reach);
	float arrow = (smoothstep(0.075 + soft, 0.045, abs(y)) + 0.55 * smoothstep(0.050 + soft, 0.030, abs(y + 0.26 + 0.1 * h.z))) * thin * (0.55 + 0.45 * h.y);
	float light = smoothstep(0.55, 0.63, a.r) * 0.55 + smoothstep(0.58, 0.64, b.r) * 0.35, deep = smoothstep(0.48, 0.40, b.b);
	float pc = 3.7 * long, pg = (d + lane * 9.0) / pc, pi_ = floor(pg); vec3 q = fract(sin(vec3(pi_, pi_ + 0.31, pi_ + 0.77) * 78.233 + lane * 12.9898) * vec3(537.5453, 751.135, 393.17)); vec2 e = vec2((pg - pi_ - 0.5) * pc, side - (q.x - 0.5) * 0.9 - 0.05 * sin(gears.x * 0.8 + q.y * 6.0)); float turn = q.y * 6.28 + sin(gears.x * 0.5 + q.z * 6.0) * 0.8; e = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * e;
	float petal = smoothstep(0.12 + px, 0.10, length(e * vec2(1.0, 1.75)) + e.x * 0.25) * step(q.z, 0.45) * near;
	return vec4(clamp(light * (0.5 + 0.5 * near) + arrow * mix(0.35, 0.95, near), 0.0, 1.0), deep, petal, b.r * 0.5 + a.b * 0.5);
}
#endif
#if !defined(WRAITH) && !defined(FIRE) && !defined(GLEAM)
void fragment() {
#ifdef CUT
	if (all(greaterThan(op, cut_lo)) && all(lessThan(op, cut_hi))) { discard; }
#endif
#ifdef FIGURE
	if (limb > 0.5 && limb < 1.5 && !IN_SHADOW_PASS && dot(VERTEX, VERTEX) < (limb < 0.9 ? 0.02 : op.y > 0.92 ? 0.21 : 0.07)) { discard; }   // what of your own arm comes right up to your eye would be a wall across the picture, the sleeve sooner than the hand. Whoever climbs, 0.75, stretches them out: all of them is far enough
#endif
	vec3 n = unit(on); vec3 w = pow(abs(n), vec3(5.0)) + 1e-6; w /= w.x + w.y + w.z; vec3 p = op * uv_scale + shift;
	vec3 dx = dFdx(p), dy = dFdy(p); vec4 d = vec4(0.0); vec3 g = vec3(0.0);
	if (w.x > 0.04) { vec4 q = tap(p.zy, dx.zy, dy.zy); d += q * w.x; g += vec3(0.0, q.b - 0.5, q.g - 0.5) * w.x; }
	if (w.y > 0.04) { vec4 q = tap(p.xz, dx.xz, dy.xz); d += q * w.y; g += vec3(q.g - 0.5, 0.0, q.b - 0.5) * w.y; }
	if (w.z > 0.04) { vec4 q = tap(p.xy, dx.xy, dy.xy); d += q * w.z; g += vec3(q.g - 0.5, q.b - 0.5, 0.0) * w.z; }
	// the same material once more, 5.7 times finer, where the camera is close enough to run out of texels. Side facing us most only
	float wm = max(w.x, max(w.y, w.z)), px = max(length(dFdx(op)), length(dFdy(op))); float fine = (1.0 - smoothstep(0.0002, 0.0007, px * uv_scale)) * smoothstep(0.50, 0.72, wm);
	if (fine > 0.0) {
		bool ax = w.x == wm, ay = !ax && w.y == wm; vec2 u = ax ? p.zy : (ay ? p.xz : p.xy), ux = ax ? dx.zy : (ay ? dx.xz : dx.xy), uy = ax ? dy.zy : (ay ? dy.xz : dy.xy); vec4 q = tap(u * 5.7 + 0.37, ux * 5.7, uy * 5.7); vec2 s = (q.gb - 0.5) * fine * 0.9;
		d.r += (q.r - 0.5) * fine * 0.95; g += ax ? vec3(0.0, s.y, s.x) : (ay ? vec3(s.x, 0.0, s.y) : vec3(s.x, s.y, 0.0));
	}
#ifdef FIGURE
	vec3 c = tone; if (hemmed.a > 0.5) { c = hem(c, seam_at, hemmed); }
#else
	vec3 c = tint;
#endif
	if (blazon > 0 && signs > 0.0) { c = blazoned(c, blazon, op, n, 0.6); }
	float ro = rough;
#ifdef FIGURE
	float spun = 0.0;
	if (flesh && limb > 0.5 && limb < 1.5) {
		vec2 q = vec2(abs(op.x) - 0.232, op.z + 0.030); float a = atan(q.y, q.x) / TAU, e;
		if (op.y > 0.800 && op.y < 1.085 + 0.012 * sin(a * TAU + 1.0)) {   // strips of linen, wound upwards, each lying over the one below
			float b = op.y / 0.030 + a + sin(a * TAU * 2.0 + floor(op.y / 0.030 + a) * 2.4) * 0.10; e = fract(b); c = mix(vec3(0.93, 0.86, 0.74), vec3(0.80, 0.70, 0.62), fract(floor(b) * 0.618)); c *= mix(0.42, 1.0, smoothstep(0.0, 0.30, e)) * mix(1.12, 1.0, smoothstep(1.0, 0.85, e)); ro = 0.9;
		}
	}
#endif
#ifndef FIGURE
	vec2 mu = (op.xz + op.y * vec2(0.61, 0.83)) * 0.052 + shift.xy; vec4 mc = textureGrad(noise_t, mu, dFdx(mu), dFdy(mu)); c *= 1.0 + (mc.r - 0.5) * 0.42 * macro; ro += (mc.g - 0.5) * 0.16 * macro;
#endif
#ifdef FIGURE
	if (house_slot) { int h = int(who.y + 0.5); c = h == 1 ? house1 : h == 2 ? house2 : h == 3 ? house3 : h == 4 ? house4 : HOUSE[h]; if (signs > 0.0 && h >= 1 && h <= 4) { c = blazoned(c, h, op, n, 0.22); } }
#endif
	if (seams > 0.0) {
		// distances are measured along the surface, so a joint keeps its width on round things and vanishes where it would run flat along them
		vec3 q = op / seams, id = floor(q + n * 0.02), f = fract(q) - 0.5, sn = sqrt(max(1.0 - n * n, 0.0)), e = (0.5 - abs(f)) * seams / max(sn, 0.3); float hw = joint == 1 ? 0.009 : 0.005; vec3 on_ = smoothstep(0.62, 0.86, sn);
		vec3 ln = (1.0 - smoothstep(vec3(hw), vec3(hw + px * 1.3), e)) * on_; float seam = max(ln.x, max(ln.y, ln.z)) * clamp(0.075 / px, 0.0, 1.0);
		c *= 0.95 + 0.11 * hash1(id * step(0.5, 1.0 - w)); ro += (hash1(id + 7.0) - 0.5) * 0.10;
		if (px < 0.02) {
			float cl = 1.0 - smoothstep(0.008, 0.02, px); g -= sign(f) * (1.0 - smoothstep(hw, hw * 2.6, e)) * on_ * 0.55 * cl;   // rounded lips
			bool ax = w.x == wm, ay = !ax && w.y == wm;
			if (joint == 1 && !ay && wm > 0.86) {   // four ties a panel, some plugged, each with its streak
				vec2 t = ax ? f.zy : f.xy; vec2 o = (abs(t) - vec2(0.30, 0.27)) * sign(t) * seams; float r = length(o), has = step(0.25, hash1(id + vec3(sign(t), 3.0))); float hole = (1.0 - smoothstep(0.026, 0.026 + px * 1.2, r)) * has * cl; vec2 dir = o / max(r, 0.001);
				vec2 lip = dir * (smoothstep(0.012, 0.024, r) - smoothstep(0.030, 0.042, r)) * has * cl * 0.9; g -= ax ? vec3(0.0, lip.y, lip.x) : vec3(lip, 0.0); c *= 1.0 - hole * 0.62;
				float run_ = step(o.y, 0.0) * exp(o.y * 3.2) * (1.0 - smoothstep(0.006, 0.034, abs(o.x) + (d.r - 0.5) * 0.03)); c *= 1.0 - run_ * 0.26 * has * cl;
			} else if (joint == 2) {   // a row of rivets on both sides of every joint
				vec3 al = (fract(op / 0.15) - 0.5) * 0.15; vec2 o = ax ? (e.z < e.y ? vec2(e.z - 0.042, al.y) : vec2(e.y - 0.042, al.z)) : (ay ? (e.x < e.z ? vec2(e.x - 0.042, al.z) : vec2(e.z - 0.042, al.x)) : (e.x < e.y ? vec2(e.x - 0.042, al.y) : vec2(e.y - 0.042, al.x)));
				float r = length(o), k = cl * smoothstep(0.80, 0.92, wm); float head = 1.0 - smoothstep(0.010, 0.010 + px, r), ring = (1.0 - smoothstep(0.012, 0.019, r)) * (1.0 - head); c *= 1.0 + (head * 0.30 - ring * 0.45) * k;
			}
		}
		c *= 1.0 - seam * 0.58;
	}
	c *= mix(1.0, d.r * 2.0, detail); vec3 slope = vec3(0.0);
#ifndef FIGURE
	if (chevrons) {
		// A stream. What lies on it is worked out in metres down its line, from where the channel stands in the world, so it runs on from one to the next. A bend goes over from the line it comes from to the one it leads to
		vec2 mid = run.xy, fw = -normalize(bz.xz), rt = normalize(bx.xz); float v = max(run.z, 1.0), side = op.x, L1 = dot(mid, fw) - op.z, lane = fract(floor(dot(mid, rt) + 0.5) * 0.3819), k = 0.0, L0 = 0.0, lane0 = 0.0;
		if (anim >= 7) { float s = anim == 8 ? 1.0 : -1.0; vec2 q = op.xz - vec2(s, -1.0); float along = atan(-s * q.x, q.y) * 1.2732; side = (length(q) - 1.0) * s; L1 = dot(mid, fw) - 1.0 + along; L0 = dot(mid, rt * -s) - 1.0 + along; lane0 = fract(floor(dot(mid, fw * s) + 0.5) * 0.3819); k = smoothstep(1.5, 0.5, along); }
		vec2 at = mid + bx.xz * op.x + bz.xz * op.z, hill = vec2(0.0); vec4 w_ = vec4(0.0); if (px < 0.12) { w_ = pool(at); hill = pool_slope(at); L1 -= dot(w_.zw, fw); L0 -= dot(w_.zw, rt * (anim == 7 ? 1.0 : -1.0)); }
		vec4 m = stream(L1, side - dot(w_.zw, rt), lane, v, px); if (k > 0.0) { m = mix(m, stream(L0, side - dot(w_.zw, fw) * (anim == 8 ? 1.0 : -1.0), lane0, v, px), k); }
		float bank = abs(side), foam = smoothstep(0.55, 0.70, bank + (m.w - 0.5) * 0.42 + 0.025 * sin(gears.x * 1.7 + L1 * 2.1));
		c = mix(vec3(0.045, 0.36, 0.58), vec3(0.16, 0.60, 0.66), smoothstep(0.15, 0.72, bank + (m.w - 0.5) * 0.5)); c = mix(c, c * vec3(0.55, 0.70, 0.90), m.y * 0.6);
		c = mix(c, vec3(0.90, 0.99, 1.0), clamp(m.x + foam * 0.70 + stir(w_.g, m.w, hill), 0.0, 0.94)) * (1.0 - 0.35 * smoothstep(0.05, 0.35, dot(hill, vec2(0.6, 0.8)))); c = mix(c, vec3(1.0, 0.50, 0.62), m.z); ro = 0.22;
		vec3 h = ripple(at, gears.x, v); slope = vec3(h.y, 0.0, h.z) * 2.6 + vec3(hill.x, 0.0, hill.y) * 1.8 + vec3(fw.x, 0.0, fw.y) * (m.x - m.y) * 0.10;
	}
#endif
	// shade and wear are baked per corner of the mesh, far apart. The curve pulls the dark back to the joint it
	// comes from, and the texture breaks it into grime and rubbed spots
	float br = d.r - 0.5, open = 1.0 - pow(1.0 - clamp(baked.r, 0.0, 1.0), 1.9), seen = clamp(open + br * 3.2 * open * (1.0 - open), 0.0, 1.0), worn = smoothstep(0.42, 0.95, baked.g + br * 1.5) * 0.9, pit = smoothstep(0.38, 0.95, baked.b + br * 1.2);
	c = mix(c, wear_tint, worn * wear); ro = mix(ro, wear_rough, worn * wear); float me = mix(metallic, wear_metal, worn * wear); float thin = smoothstep(0.006, 0.030, px) * smoothstep(0.05, 0.5, worn) * step(0.5, wear_metal * min(wear * 4.0, 1.0)); ro = mix(ro, max(ro, 0.75), thin); me *= 1.0 - 0.6 * thin;   // a metal edge thinner than a pixel does not glint, or it sparkles as a row of dots
	c *= mix(0.42, 1.0, seen); ro += pit * 0.10;
	if (flake > 0.0) {
		bool ax = w.x == wm, ay = !ax && w.y == wm; vec2 v = ax ? op.zy : (ay ? op.xz : op.xy), u = v + shift.xy, ux = dFdx(u), uy = dFdy(u);
		float broad = textureGrad(noise_t, u * 0.045, ux * 0.045, uy * 0.045).r, mid = textureGrad(noise_t, u * 0.7 + 0.3, ux * 0.7, uy * 0.7).g, small = textureGrad(noise_t, u * 2.9 + 0.7, ux * 2.9, uy * 2.9).r;
		c *= mix(0.93, 1.14, smoothstep(0.30, 0.70, broad)) * (1.0 + (mid - 0.5) * 0.14);   // bleached by the sun, unevenly
		// it lifts along joints and worn edges first, the middle of a sheet stays whole
		vec2 q = 0.5 - abs(fract(v / max(seams, 0.5)) - 0.5); float edge = exp(-min(q.x, q.y) * max(seams, 0.5) * 11.0) + smoothstep(0.35, 0.9, baked.g) * 0.8;
		float k = mid * 0.34 + small * 0.46 + (broad - 0.5) * 0.30 + min(edge, 1.2) * 0.20, soft_ = 0.010 + px * 0.5;
		float primer = smoothstep(0.735 - soft_, 0.735 + soft_, k) * flake, bare = smoothstep(0.765 - soft_, 0.765 + soft_, k) * flake;
		c = mix(c, c * vec3(0.50, 0.36, 0.28), primer * 0.8); c = mix(c, mix(vec3(0.070, 0.036, 0.022), vec3(0.15, 0.135, 0.12), mid), bare); ro = mix(ro, 0.62, bare); me = mix(me, 0.30, bare);
		if (!ay) {   // rust weeps down from the joints
			float run_ = textureGrad(noise_t, vec2(u.x * 1.7, u.y * 0.05), ux * vec2(1.7, 0.05), uy * vec2(1.7, 0.05)).g; float below = fract(-v.y / max(seams, 0.5)); c = mix(c, c * vec3(0.66, 0.46, 0.34), smoothstep(0.66, 0.84, run_) * exp(-below * 2.6) * flake * 0.75);
		}
	}
	if (grime > 0.0) {
		float h = op.x * abs(n.z) + op.z * abs(n.x), steep = 1.0 - smoothstep(0.75, 0.97, abs(n.y)); float run1 = texture(det, vec2(h * 0.33, op.y * 0.022)).r, run2 = texture(det, vec2(h * 0.09 + 0.37, op.y * 0.012)).r, blot = texture(det, op.xz * 0.035 + op.y * 0.02).r;
		float drip = smoothstep(0.50, 0.74, run1 * 0.62 + run2 * 0.45 + pit * 0.22) * steep; c = mix(c, vec3(0.115, 0.042, 0.016), drip * grime * 0.75); c = mix(c, c * vec3(0.62, 0.56, 0.48), smoothstep(0.42, 0.66, blot) * grime * 0.7);
		c *= mix(1.0, mix(0.42, 1.0, smoothstep(1.5, 7.5, op.y + (blot - 0.5) * 4.0)), grime); c = mix(c, vec3(0.03, 0.022, 0.016), pit * grime * 0.55); ro = mix(ro, 0.55, drip * grime * 0.5);
	}
	if (harm > 0.0) {   // soot and bare rust spread over what is badly hit
		vec2 hu = (op.xz + op.y * vec2(0.7, 0.9)) * 0.16 + shift.xz; float hk = textureGrad(noise_t, hu, dFdx(hu), dFdy(hu)).r * 0.75 + d.r * 0.25, hm = smoothstep(0.66, 0.50, hk + (1.0 - harm) * 0.45); c = mix(c, vec3(0.022, 0.018, 0.015) + c * 0.10, hm * 0.88); ro = mix(ro, 0.92, hm); me *= 1.0 - hm;
	}
	vec3 rise = vec3(0.0);
	if (strokes > 0.0 && !chevrons) {
		float dist = length(VERTEX), keen = 1.0;
#ifdef FIGURE
		keen = flesh ? 0.25 : op.y > 1.50 ? 0.35 : 0.60; dist = limb > 2.5 ? 0.0 : dist * 0.5;   // people are small, and a face must stay a face. What you hold out comes nearer and goes with every step and blow: it keeps the finest dabs, or they would change on it all the time
#endif
		c = painted(c, op + shift * 8.0, dx / uv_scale, dy / uv_scale, n, dist / (big * abs(PROJECTION_MATRIX[1][1])), keen, rise); rise *= 1.0 - smoothstep(60.0, 260.0, length(VERTEX));
	}
	vec3 nn = unit(n + g * bump + rise); vec3 wn = unit(bx * nn.x + by * nn.y + bz * nn.z - slope);
	float up = wn.y + (d.r - 0.5) * 0.9; float ds = smoothstep(0.42, 0.98, up) * dust; ds = max(ds, dust * settle * 0.50 * exp(-max(op.y, 0.0) * 1.9) * smoothstep(0.35, 0.65, d.r + 0.12));
	ds = max(ds, dust * pit * 0.55 * smoothstep(0.30, 0.70, d.r + 0.2)); ds *= mix(0.55, 1.0, seen); ds = clamp(ds, 0.0, 0.92); c = mix(c, sand_color.rgb * (0.75 + d.r * 0.5), ds);
	ALBEDO = c; ROUGHNESS = clamp(mix(ro * mix(1.0, d.a * 1.35, detail * 0.8), 0.95, ds), 0.05, 1.0); METALLIC = me * (1.0 - ds); SPECULAR = tint == vec3(0.0) ? 0.0 : 0.4; AO = seen; AO_LIGHT_AFFECT = 0.25;
#ifdef FIGURE
	if (light) ROUGHNESS = 1.0;
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz); if (!FRONT_FACING) { NORMAL = -NORMAL; }
#ifdef FIGURE
	EMISSION = glow * min(tone / max(tint, vec3(0.02)), vec3(2.0)) * glow_power * lamp * (1.0 + dark * 1.8);
#else
	EMISSION = glow * glow_power * lamp * (1.0 + dark * 1.8) + c * vec3(0.66, 0.78, 1.0) * moon * dark * (0.7 + 0.3 * wn.y);
#ifdef ARMED
	if (imb.x > 0) {
		vec3 a = ALBEDO, e = EMISSION, cut; float r = ROUGHNESS, m = METALLIC; imbued(op, n, UV, arm_cut, a, e, r, m, cut);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(mat3(bx, by, bz) * cut, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0)); ALBEDO = a; EMISSION = e; ROUGHNESS = r; METALLIC = m;
	}
#endif
#endif
	 if (through > 0.0) { BACKLIGHT = c * through; }
#ifdef FIGURE
	EMISSION += vec3(1.0, 0.35, 0.15) * who.z * (0.08 + 1.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));   // hit: its edge flares. Lit all over it is a paper cut-out
	if (soft) { BACKLIGHT = c * 0.30; }

#endif
}
#endif
