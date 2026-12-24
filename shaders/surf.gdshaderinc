// Shared surface model for every building, vehicle, worm and person.
// Object space triplanar detail from one packed texture (R brightness, GB normal, A roughness), desert dust on
// anything that faces up, and all machine animation done here so it costs no CPU.
uniform sampler2D det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.5);
uniform float uv_scale = 0.35;
uniform float detail = 1.0;
uniform float bump = 1.0;
uniform float metallic = 0.0;
uniform float rough = 0.8;
uniform float dust = 0.8;
uniform float seams = 0.0;      // panel spacing in metres, 0 = none
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;
uniform float flutter = 0.0;
uniform int anim = 0;           // 1 spin Y, 2 spin Z, 3 piston Y, 4 swing X, 5 slow sweep Y
uniform float hurt = 0.0;
global uniform vec4 sand_color;
global uniform float storm;
varying vec3 op; varying vec3 on; varying float act;
varying flat vec3 bx; varying flat vec3 by; varying flat vec3 bz;
#ifdef FIGURE
uniform sampler2D joints : filter_nearest, repeat_disable;
uniform bool house_slot = false;
varying flat vec4 who;
const int ABOVE[16] = int[](0, 0, 1, 1, 1, 4, 0, 6, 1, 8, 0, 10, 9, 9, 7, 11); const int BELOW[16] = int[](0, 1, 2, 3, 5, 5, 7, 14, 9, 9, 11, 15, 12, 13, 14, 15);
const vec3 HOUSE[6] = vec3[](vec3(.60,.24,.05), vec3(.20,.012,.012), vec3(.02,.07,.24), vec3(.42,.27,.03), vec3(.03,.12,.03), vec3(.40,.36,.30));
#endif

mat2 rot2(float a) { float s = sin(a), c = cos(a); return mat2(vec2(c, s), vec2(-s, c)); }
float hash1(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

void vertex() {
	act = INSTANCE_CUSTOM.x;
#ifdef FIGURE
	who = INSTANCE_CUSTOM; int k = int(UV.x * 16.0); int j = k * 3; int row = int(who.x + 0.5);
	vec4 a = texelFetch(joints, ivec2(j, row), 0), b = texelFetch(joints, ivec2(j + 1, row), 0), c = texelFetch(joints, ivec2(j + 2, row), 0);
	float two = (fract(UV.x * 16.0) - 0.5) / 0.9;   // near a bend: shared with the joint above (negative) or below
	if (abs(two) > 0.01) {
		int o = (two < 0.0 ? ABOVE[k] : BELOW[k]) * 3; float m = abs(two);
		a = mix(a, texelFetch(joints, ivec2(o, row), 0), m); b = mix(b, texelFetch(joints, ivec2(o + 1, row), 0), m); c = mix(c, texelFetch(joints, ivec2(o + 2, row), 0), m);
	}
	op = VERTEX; on = NORMAL;
	if (flutter > 0.0 && j == 9) { float h = clamp(1.45 - VERTEX.y, 0.0, 1.2); float f = TIME * (5.0 + who.w) + VERTEX.x * 9.0 + VERTEX.y * 5.0; VERTEX.z += sin(f) * h * flutter * (0.4 + who.w * 0.12 + storm * 1.5); VERTEX.x += cos(f * 0.8) * h * flutter * 0.4; }
	vec4 v = vec4(VERTEX, 1.0); VERTEX = vec3(dot(a, v), dot(b, v), dot(c, v)); NORMAL = normalize(vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL)));
	bx = vec3(a.x, b.x, c.x); by = vec3(a.y, b.y, c.y); bz = vec3(a.z, b.z, c.z);
	mat3 mm = mat3(MODEL_MATRIX); bx = normalize(mm * bx + 1e-6); by = normalize(mm * by + 1e-6); bz = normalize(mm * bz + 1e-6);
#else
	op = VERTEX; on = NORMAL; mat3 r = mat3(1.0); float t = TIME * act + float(INSTANCE_ID) * 1.7;
	if (anim == 1) { r = mat3(vec3(cos(t * 4.0), 0, -sin(t * 4.0)), vec3(0, 1, 0), vec3(sin(t * 4.0), 0, cos(t * 4.0))); }
	else if (anim == 2) { float w = TIME * (1.1 + storm * 2.5) + float(INSTANCE_ID) * 1.7; r = mat3(vec3(cos(w), sin(w), 0), vec3(-sin(w), cos(w), 0), vec3(0, 0, 1)); }
	else if (anim == 3) { VERTEX.y += (abs(sin(TIME * 3.1)) - 0.5) * 0.5 * act; }
	else if (anim == 4) { float w = sin(t * 2.6) * 0.5 * act; r = mat3(vec3(1, 0, 0), vec3(0, cos(w), sin(w)), vec3(0, -sin(w), cos(w))); }
	else if (anim == 5) { float w = sin(TIME * 0.35 + float(INSTANCE_ID)) * 1.4; r = mat3(vec3(cos(w), 0, -sin(w)), vec3(0, 1, 0), vec3(sin(w), 0, cos(w))); }
	VERTEX = r * VERTEX; NORMAL = r * NORMAL; mat3 mm = mat3(MODEL_MATRIX) * r; bx = normalize(mm[0]); by = normalize(mm[1]); bz = normalize(mm[2]);
#endif
}

void fragment() {
	vec3 n = normalize(on); vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; vec3 p = op * uv_scale;
	vec3 dx = dFdx(p), dy = dFdy(p); vec4 d = vec4(0.0); vec3 g = vec3(0.0);
	if (w.x > 0.04) { vec4 q = textureGrad(det, p.zy, dx.zy, dy.zy); d += q * w.x; g += vec3(0.0, q.b - 0.5, q.g - 0.5) * w.x; }
	if (w.y > 0.04) { vec4 q = textureGrad(det, p.xz, dx.xz, dy.xz); d += q * w.y; g += vec3(q.g - 0.5, 0.0, q.b - 0.5) * w.y; }
	if (w.z > 0.04) { vec4 q = textureGrad(det, p.xy, dx.xy, dy.xy); d += q * w.z; g += vec3(q.g - 0.5, q.b - 0.5, 0.0) * w.z; }
	vec3 c = tint; float ro = rough;
#ifdef FIGURE
	if (house_slot) { c = HOUSE[int(who.y + 0.5)]; }
#endif
	if (seams > 0.0) {
		vec3 q = op / seams; vec3 id = floor(q + n * 0.02); vec3 f = abs(fract(q) - 0.5); vec3 k = 1.0 - w; vec3 fw = fwidth(q) + 0.004;
		vec3 ln = smoothstep(vec3(0.5) - fw * 1.5 - 0.004, vec3(0.5) - fw * 0.5, f) * step(0.5, k); float seam = max(ln.x, max(ln.y, ln.z)) * clamp(1.0 - max(fw.x, max(fw.y, fw.z)) * 6.0, 0.0, 1.0);
		c *= 0.90 + 0.18 * hash1(id); c *= 1.0 - seam * 0.55; ro += (hash1(id + 7.0) - 0.5) * 0.10;
	}
	c *= mix(1.0, d.r * 2.0, detail);
	vec3 nn = normalize(n + g * bump); vec3 wn = normalize(bx * nn.x + by * nn.y + bz * nn.z);
	float up = wn.y + (d.r - 0.5) * 0.9; float ds = smoothstep(0.42, 0.98, up) * dust; ds = max(ds, dust * 0.65 * exp(-max(op.y, 0.0) * 1.1) * smoothstep(0.35, 0.65, d.r + 0.12));
	ds = clamp(ds, 0.0, 0.92); c = mix(c, sand_color.rgb * (0.75 + d.r * 0.5), ds);
	ALBEDO = c; ROUGHNESS = clamp(mix(ro * mix(1.0, d.a * 1.35, detail * 0.8), 0.95, ds), 0.05, 1.0); METALLIC = metallic * (1.0 - ds); SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz); if (!FRONT_FACING) { NORMAL = -NORMAL; }
	EMISSION = glow * glow_power;
#ifdef FIGURE
	EMISSION += vec3(1.0, 0.35, 0.15) * who.z * 1.6;
	if (flutter > 0.0) { BACKLIGHT = c * 0.35; }
#endif
}
