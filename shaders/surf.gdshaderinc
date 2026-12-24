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
uniform int anim = 0;           // 1 spin Y, 2 spin Z, 3 piston Y, 4 swing X, 5 slow sweep Y, 9 to 14 stations
uniform bool chevrons = false;   // a running belt. anim 6 straight, 7 and 8 bends; INSTANCE_CUSTOM.y is its speed
uniform float hurt = 0.0;
global uniform vec4 sand_color;
global uniform float storm;
global uniform float beat;       // of every drumstake, 1 is the blow
varying vec4 baked;   // sky seen, worn edge, hollow
varying vec3 op; varying vec3 on; varying float act; varying flat float run;
varying flat vec3 shift;   // no two machines wear the same stains
varying flat vec3 bx; varying flat vec3 by; varying flat vec3 bz;
#ifdef FIGURE
uniform sampler2D joints : filter_nearest, repeat_disable;
uniform sampler2D capes : filter_nearest, repeat_disable;   // points of the simulated cloth, native/src/cloth.rs
uniform bool house_slot = false;
uniform bool soft = false;          // cloth: light shines through
varying flat vec4 who;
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
const vec3 HOUSE[6] = vec3[](vec3(.60,.24,.05), vec3(.20,.012,.012), vec3(.02,.07,.24), vec3(.42,.27,.03), vec3(.03,.12,.03), vec3(.40,.36,.30));
#endif

mat2 rot2(float a) { float s = sin(a), c = cos(a); return mat2(vec2(c, s), vec2(-s, c)); }
float hash1(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

void vertex() {
	act = INSTANCE_CUSTOM.x; run = INSTANCE_CUSTOM.y * 10.0; baked = COLOR; shift = vec3(0.0);
#ifdef FIGURE
	who = INSTANCE_CUSTOM; int code = int(who.y + 0.5); int row = int(who.x + 0.5), slot = code >> 3; who.y = float(code & 7);
	int k = int(UV.x * 256.0); int j = min(k >> 4, 15) * 3, o = min(k & 15, 15) * 3; float m = UV.y;   // two joints and the share of the second
	if (UV.x < 0.999 && UV.y > 1.5) { m = float(o / 3 != int(texelFetch(joints, ivec2(48, row), 0).x + 0.5)) * 9.0; o = j; }   // a part of a tool: which one
	bool away = m > 1.5; m = away ? 0.0 : m;
	bool cloth = UV.x >= 0.999; if (cloth) { j = 9; o = 9; m = 0.0; }
	vec4 a = mix(texelFetch(joints, ivec2(j, row), 0), texelFetch(joints, ivec2(o, row), 0), m), b = mix(texelFetch(joints, ivec2(j + 1, row), 0), texelFetch(joints, ivec2(o + 1, row), 0), m), c = mix(texelFetch(joints, ivec2(j + 2, row), 0), texelFetch(joints, ivec2(o + 2, row), 0), m);
	op = VERTEX; on = NORMAL;
	bool skull = (j == 6 ? 1.0 - m : 0.0) + (o == 6 ? m : 0.0) > 0.45; vec4 nape = vec4(0.0, 1.50, 0.02, 1.0);
	if (skull) { vec4 na = texelFetch(joints, ivec2(3, row), 0), nb = texelFetch(joints, ivec2(4, row), 0), nc = texelFetch(joints, ivec2(5, row), 0); nape = vec4(dot(na, nape), dot(nb, nape), dot(nc, nape), 1.0); }
	if (cloth) {
		vec3 p, du, dv; cape_surface(vec2(UV.x - 1.0, UV.y), slot, p, du, dv); vec3 n = normalize(cross(dv, du)); float side = COLOR.a; op = vec3(UV.x - 1.0, 1.0 - UV.y, 0.0); on = vec3(0.0, 0.0, side > 0.5 ? 1.0 : -1.0);
		p += n * (side - 0.5) * 0.012; n = side > 0.5 ? n : -n; vec3 x = normalize(du), y = normalize(-dv);
		if (slot > 0) { a = vec4(1, 0, 0, 0); b = vec4(0, 1, 0, 0); c = vec4(0, 0, 1, 0); }
		vec4 v = vec4(p, 1.0); VERTEX = vec3(dot(a, v), dot(b, v), dot(c, v)); NORMAL = normalize(vec3(dot(a.xyz, n), dot(b.xyz, n), dot(c.xyz, n)));
		vec3 zz = normalize(cross(x, y)); mat3 mm = mat3(MODEL_MATRIX) * mat3(vec3(a.x, b.x, c.x), vec3(a.y, b.y, c.y), vec3(a.z, b.z, c.z)); bx = normalize(mm * x); by = normalize(mm * y); bz = normalize(mm * zz);
	} else {
	vec4 v = vec4(VERTEX, 1.0); VERTEX = vec3(dot(a, v), dot(b, v), dot(c, v)); NORMAL = normalize(vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL)));
	bx = vec3(a.x, b.x, c.x); by = vec3(a.y, b.y, c.y); bz = vec3(a.z, b.z, c.z);
	mat3 mm = mat3(MODEL_MATRIX); bx = normalize(mm * bx + 1e-6); by = normalize(mm * by + 1e-6); bz = normalize(mm * bz + 1e-6);
	if (away) VERTEX = vec3(0.0, -50.0, 0.0);
	if (skull && distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * nape).xyz) < 0.50) { VERTEX = nape.xyz; }   // you do not see your own head. Your shadow keeps it
	}
#else
	op = VERTEX; on = NORMAL; shift = fract(float(INSTANCE_ID) * vec3(0.6180, 0.7549, 0.5698)); mat3 r = mat3(1.0); float t = TIME * act + float(INSTANCE_ID) * 1.7;
	if (anim == 1) { r = mat3(vec3(cos(t * 4.0), 0, -sin(t * 4.0)), vec3(0, 1, 0), vec3(sin(t * 4.0), 0, cos(t * 4.0))); }
	else if (anim == 2) { float w = TIME * (1.1 + storm * 2.5) + float(INSTANCE_ID) * 1.7; r = mat3(vec3(cos(w), sin(w), 0), vec3(-sin(w), cos(w), 0), vec3(0, 0, 1)); }
	else if (anim == 3) { VERTEX.y += (beat < 0.86 ? smoothstep(0.02, 0.80, beat) : 1.0 - pow((beat - 0.86) / 0.14, 2.0)) * 0.92 * act; }
	else if (anim == 4) { float w = sin(t * 2.6) * 0.5 * act; r = mat3(vec3(1, 0, 0), vec3(0, cos(w), sin(w)), vec3(0, -sin(w), cos(w))); }
	else if (anim == 5) { float w = sin(TIME * 0.35 + float(INSTANCE_ID)) * 1.4; r = mat3(vec3(cos(w), 0, -sin(w)), vec3(0, 1, 0), vec3(sin(w), 0, cos(w))); }
	else if (anim >= 9) {   // stations. INSTANCE_CUSTOM.z eases to 1 while somebody works there
		float k = INSTANCE_CUSTOM.z;
		if (anim == 9) VERTEX.y *= 1.0 - 0.93 * k;   // slats fold up under the lintel
		else if (anim == 10) { float w = TIME * 0.15 + k * 5.0 + sin(TIME * 0.9) * 0.4 * k; r = mat3(vec3(cos(w), 0, -sin(w)), vec3(0, 1, 0), vec3(sin(w), 0, cos(w))); }
		else if (anim == 11) { vec2 q = VERTEX.xz; float a = 0.004 + 0.026 * k, rim = 1.0 - smoothstep(0.62, 0.88, length(q)); vec2 u = vec2(q.x * 7.0 + TIME * 1.1, q.y * 6.0 - TIME * 0.8 + sin(q.x * 4.0 + TIME * 0.5) * 1.5); VERTEX.y += a * rim * (sin(u.x) + sin(u.y)); NORMAL = normalize(NORMAL - vec3(cos(u.x) * 7.0, 0.0, cos(u.y) * 6.0) * a * rim); }
		else if (anim == 12) { float c = fract(TIME * 0.45); VERTEX.y -= k * 0.24 * (c < 0.12 ? c / 0.12 : 1.0 - smoothstep(0.30, 0.95, c)); }
		else if (anim == 13) { float w = TIME * 9.0 * step(0.5, k); r = mat3(vec3(1, 0, 0), vec3(0, cos(w), sin(w)), vec3(0, -sin(w), cos(w))); }
		else { float far = max(VERTEX.x - 0.45, 0.0), w = sin(TIME * 0.31) * 0.5 + sin(TIME * 0.83) * 0.2, d = -0.55 * (1.0 - min(storm * 1.5, 1.0)) + sin(TIME * 0.7) * 0.10; VERTEX.y += far * d + sin(far * 3.0 - TIME * (4.0 + storm * 6.0)) * 0.05 * far; VERTEX.z += sin(far * 2.2 - TIME * 3.1) * 0.05 * far; r = mat3(vec3(cos(w), 0, -sin(w)), vec3(0, 1, 0), vec3(sin(w), 0, cos(w))); }   // a windsock hangs, and stands out in a storm
	}
	if (COLOR.a < 0.99 && !IN_SHADOW_PASS) {   // a rail or cable, alpha is ten times its radius: never thinner than a pixel, or it breaks into dashes
		float wide = COLOR.a * 0.1, dist = length((VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz), need = 1.25 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); VERTEX += NORMAL * max(0.0, min(need, wide * 6.0) - wide);
	}
	VERTEX = r * VERTEX; NORMAL = r * NORMAL; mat3 mm = mat3(MODEL_MATRIX) * r; bx = normalize(mm[0]); by = normalize(mm[1]); bz = normalize(mm[2]);
#endif
}

void fragment() {
	vec3 n = normalize(on); vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; vec3 p = op * uv_scale + shift;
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
	vec3 c = tint; float ro = rough;
#ifndef FIGURE
	vec2 mu = (op.xz + op.y * vec2(0.61, 0.83)) * 0.052 + shift.xy; vec4 mc = textureGrad(noise_t, mu, dFdx(mu), dFdy(mu)); c *= 1.0 + (mc.r - 0.5) * 0.42 * macro; ro += (mc.g - 0.5) * 0.16 * macro;
#endif
#ifdef FIGURE
	if (house_slot) { c = HOUSE[int(who.y + 0.5)]; }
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
	c *= mix(1.0, d.r * 2.0, detail);
	if (chevrons) {
		float side = op.x, along = -op.z; if (anim >= 7) { float s = anim == 8 ? 1.0 : -1.0; vec2 q = op.xz - vec2(s, -1.0); along = atan(-s * q.x, q.y) * 1.2732; side = length(q) - 1.0; }
		float f = along - TIME * run, k = fract(f + abs(side) * 0.62), aa = fwidth(along) + 0.01; float mark = (smoothstep(0.0, aa, k) - smoothstep(0.24, 0.24 + aa, k)) * (1.0 - smoothstep(0.50, 0.53, abs(side)));
		float rib = abs(fract(f * 8.0) - 0.5) * 2.0; c *= 0.8 + 0.35 * rib * clamp(1.0 - aa * 6.0, 0.0, 1.0); c = mix(c, vec3(0.62, 0.40, 0.12), mark * (0.62 + 0.5 * (d.r - 0.5)) * w.y);
	}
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
	vec3 nn = normalize(n + g * bump); vec3 wn = normalize(bx * nn.x + by * nn.y + bz * nn.z);
	float up = wn.y + (d.r - 0.5) * 0.9; float ds = smoothstep(0.42, 0.98, up) * dust; ds = max(ds, dust * settle * 0.50 * exp(-max(op.y, 0.0) * 1.9) * smoothstep(0.35, 0.65, d.r + 0.12));
	ds = max(ds, dust * pit * 0.55 * smoothstep(0.30, 0.70, d.r + 0.2)); ds *= mix(0.55, 1.0, seen); ds = clamp(ds, 0.0, 0.92); c = mix(c, sand_color.rgb * (0.75 + d.r * 0.5), ds);
	ALBEDO = c; ROUGHNESS = clamp(mix(ro * mix(1.0, d.a * 1.35, detail * 0.8), 0.95, ds), 0.05, 1.0); METALLIC = me * (1.0 - ds); SPECULAR = 0.4; AO = seen; AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz); if (!FRONT_FACING) { NORMAL = -NORMAL; }
	EMISSION = glow * glow_power * (1.0 + dark * 1.8); if (through > 0.0) { BACKLIGHT = c * through; }
#ifdef FIGURE
	EMISSION += vec3(1.0, 0.35, 0.15) * who.z * 1.6;
	if (soft) { BACKLIGHT = c * 0.30; }
#endif
}
