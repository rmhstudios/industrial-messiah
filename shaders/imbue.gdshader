shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Everything the imbuements show, one batch for everybody, see ImbueFx. Each has a shape of its own with a plum rim, so it is told apart without its colour.
// Instance: the origin is where it began, the first column its speed, or the blade from guard to tip. The second: birth, life, size.
// Custom: kind (1 to 12 the imbuements, 13 venom, 14 a halo broken, 15 the soft light along a blade), a seed, how it moves (0 loose, 1 on the blade,
// 2 stretched along the blade, 3 a fork of lightning), strength.
uniform float now;
varying flat float kind; varying flat float seed; varying flat float way; varying float fade; varying flat vec2 half_;

void vertex() {
	kind = floor(INSTANCE_CUSTOM.x + 0.5); seed = INSTANCE_CUSTOM.y; way = floor(INSTANCE_CUSTOM.z + 0.5); float power = INSTANCE_CUSTOM.w;
	vec3 o = MODEL_MATRIX[3].xyz; vec3 v = MODEL_MATRIX[0].xyz; float size = MODEL_MATRIX[1].z; fade = power; int k = int(kind);
	vec3 p = o; float t = now + seed * 17.0;
	if (way < 0.5) {   // loose: falls, rises or hangs, each as its own weight says
		float age = now - MODEL_MATRIX[1].x; float life = max(MODEL_MATRIX[1].y, 0.01); float a = age / life; if (a < 0.0 || a > 1.0) { size = 0.0; }
		float g = k == 1 ? 0.7 : k == 2 ? -0.5 : k == 4 ? -4.5 : k == 6 ? -0.45 : k == 7 ? -0.7 : k == 9 ? -3.5 : k == 10 ? -0.25 : k == 12 ? 1.6 : k == 13 ? -2.0 : 0.0;
		p += v * age * (1.0 - 0.35 * a) + vec3(0.0, 0.5 * g * age * age, 0.0) + vec3(0.86, 0.0, 0.51) * age * age * 0.12;
		if (k == 6 || k == 5 || k == 2) { p += vec3(sin(t * 5.0), k == 5 ? sin(t * 8.0) * 0.6 : 0.0, cos(t * 4.3)) * (k == 5 ? 0.09 : 0.05) * min(age * 2.0, 1.0); }
		fade *= smoothstep(0.0, 0.1, a) * smoothstep(1.0, 0.65, a);
	} else if (way < 1.5) {   // on the blade, each in its own manner
		float l = max(length(v), 0.001); vec3 along = v / l; vec3 side = normalize(cross(along, vec3(0.13, 1.0, 0.07))); vec3 up = cross(side, along);
		float ph = fract(seed * 7.31); float f = fract(t * 0.8 + ph); float s = ph; vec3 off = vec3(0.0);
		if (k == 1) { f = fract(t * 1.1 + ph); s = fract(ph * 3.7 + floor(t * 1.1 + ph) * 0.37); off = vec3(sin(t * 6.0) * 0.025, f * 0.30, 0.0); size *= 1.0 - 0.6 * f; }
		else if (k == 2) { s = 0.12 + 0.88 * ph; off = side * sin(seed * 90.0) * 0.045 + up * cos(seed * 50.0) * 0.045; size *= 0.8 + 0.3 * sin(t * 2.0); }
		else if (k == 4) { f = fract(t * 0.55 + ph); s = f; off = vec3(0.0, -0.035 - 0.22 * smoothstep(0.82, 1.0, f), 0.0); }
		else if (k == 5) { float an = t * 6.0 + ph * 6.28; s = 0.5 + 0.45 * sin(t * 1.7 + ph * 20.0); off = (side * cos(an) + up * sin(an)) * (0.11 + 0.05 * sin(t * 3.0)); }
		else if (k == 6) { s = 0.02 + 0.3 * ph; off = side * sin(seed * 70.0) * 0.06 + up * cos(seed * 40.0) * 0.06; }
		else if (k == 7) { f = fract(t * 0.45 + ph); s = 0.15 + 0.8 * ph; off = vec3(0.0, -0.04 - 0.26 * f * f * f, 0.0); size *= 0.6 + 0.6 * smoothstep(0.0, 0.6, f); }
		else if (k == 8) { s = 0.1 + 0.9 * ph; off = side * sin(seed * 90.0) * 0.07 + up * cos(seed * 50.0) * 0.07; size *= 0.55 + 0.6 * pow(abs(sin(t * 2.3)), 3.0); }
		else if (k == 9) { float an = t * 1.4 + ph * 6.28; s = 0.2 + 0.7 * ph; off = (side * cos(an) + up * sin(an)) * 0.10; }
		else if (k == 10) { s = fract(t * 1.2 + ph); fade *= smoothstep(0.0, 0.15, s) * smoothstep(1.0, 0.8, s); }
		else if (k == 11) { s = 1.0; off = vec3(0.0, 0.13, 0.0); }
		else if (k == 12) { f = fract(t * 1.6 + ph); s = 0.1 + 0.9 * ph; off = vec3(0.0, 0.03 + f * 0.13, 0.0); size *= 1.2 - 0.7 * f; }
		p += v * s + off;
	}
	float d = length(p - CAMERA_POSITION_WORLD); size *= clamp(d / 2.4, 0.35, 1.0) * (way < 1.5 ? clamp(d / 6.0, 1.0, 1.7) : 1.0);   // small before your own eyes, never lost at ten paces
	vec4 c = VIEW_MATRIX * vec4(p, 1.0);
	c.z += way < 2.5 && way > 1.5 ? 0.04 : 0.08;   // a little towards the eye, or the steel they sit on hides half
	if (way < 1.5) {
		c.xy += VERTEX.xy * size; half_ = vec2(size);
		if (size <= 0.0) { c.xyz = vec3(0.0); }
	} else {   // a band from end to end, turned to the eye
		float age = way < 2.5 ? 0.0 : (now - MODEL_MATRIX[1].x) / max(MODEL_MATRIX[1].y, 0.01);
		if (age > 1.0 || age < 0.0) { size = 0.0; }
		fade *= way < 2.5 ? 1.0 : 1.0 - age * age;
		vec3 b = (VIEW_MATRIX * vec4(p + v, 1.0)).xyz; vec3 ax = b - c.xyz; float l = max(length(ax), 0.001); vec3 n = normalize(cross(ax / l, -c.xyz));
		float u = VERTEX.x + 0.5; float w = size * (way > 2.5 ? clamp(d / 8.0, 1.0, 3.0) : 1.0);
		c.xyz += ax * mix(-0.06, 1.06, u) + n * VERTEX.y * w; half_ = vec2(l, w);
		if (size <= 0.0) { c.xyz = vec3(0.0); }
	}
	POSITION = PROJECTION_MATRIX * c;
}

float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }
mat2 turn(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }
// the shape of each, less than 0 inside
float shape(int k, vec2 p, out float core) {
	float r = length(p); float a = atan(p.y, p.x); core = 0.0; float d = r - 0.6;
	if (k == 1) { d = (abs(p.x) + abs(p.y) * 0.75) - 0.55; core = 1.0 - r * 2.2; }                                       // ember: a lozenge with a hot heart
	else if (k == 2) { float s = abs(mod(a + 0.5236, 1.0472) - 0.5236); vec2 q = r * vec2(cos(s), sin(s)); d = min(seg(q, vec2(0.0), vec2(0.8, 0.0)) - 0.09, seg(q, vec2(0.42, 0.0), vec2(0.62, 0.22)) - 0.07); core = 1.0 - r * 2.0; }   // six arms
	else if (k == 3) { d = min(seg(p, vec2(0.25, 0.8), vec2(-0.2, 0.05)), min(seg(p, vec2(-0.2, 0.05), vec2(0.2, -0.02)), seg(p, vec2(0.2, -0.02), vec2(-0.25, -0.8)))) - 0.12; core = 1.0; }   // a small fork
	else if (k == 4 || k == 7) { vec2 q = vec2(p.x, -p.y) * (k == 7 ? vec2(1.1, 1.0) : vec2(1.0)); float ball = length(q - vec2(0.0, 0.2)) - 0.42; float neck = max(abs(q.x) - (q.y + 0.75) * 0.40, max(q.y - 0.2, -q.y - 0.75)); d = min(ball, neck); if (k == 7) { d = min(d, length(p - vec2(0.5, 0.45)) - 0.17); } core = k == 4 ? 1.0 - length(p - vec2(-0.14, -0.3)) * 4.5 : 0.0; }   // a drop. The gall's has a bubble beside it
	else if (k == 5) { float body = length(p * vec2(1.0, 1.6)) - 0.55; float wing = min(length((p - vec2(-0.12, 0.45)) * vec2(1.7, 1.0)) - 0.34, length((p - vec2(0.3, 0.42)) * vec2(1.8, 1.1)) - 0.3); d = min(body, wing); }   // a bee
	else if (k == 6) { d = r - (0.50 + 0.30 * abs(cos(a * 2.5 + seed * 6.0))); core = 1.0 - r * 3.2; }                  // five petals
	else if (k == 8) { d = pow(abs(p.x), 0.55) + pow(abs(p.y), 0.55) - 0.95; core = 1.0 - r * 2.5; }                    // a star of four
	else if (k == 9) { vec2 q = abs(turn(seed * 6.0 + now * 1.5) * p); d = abs(max(q.x, q.y) - 0.48) - 0.15; }            // a square of iron
	else if (k == 10) { d = min(seg(vec2(p.x, abs(p.y)), vec2(0.35, 0.0), vec2(-0.15, 0.55)), seg(vec2(p.x + 0.55, abs(p.y)), vec2(0.35, 0.0), vec2(-0.05, 0.42))) - 0.11; }   // two chevrons
	else if (k == 11) { d = max(length(p - vec2(0.0, 0.55)) - 0.95, length(p + vec2(0.0, 0.55)) - 0.95); core = 1.0 - length(p) * 3.0; }   // an eye
	else if (k == 12) { vec2 q = p; q.x += sin(q.y * 4.0 + now * 9.0 + seed * 9.0) * 0.14 * (q.y + 0.5); d = min(length(q - vec2(0.0, -0.3)) - 0.42, max(abs(q.x) - (0.85 - q.y) * 0.34, max(-q.y - 0.3, q.y - 0.85))); core = 1.0 - length((p - vec2(0.0, -0.3)) * vec2(1.6, 1.0)) * 2.0; }   // a tongue of flame
	else if (k == 13) { d = min(seg(p, vec2(-0.55, -0.5), vec2(0.55, 0.5)), seg(p, vec2(-0.55, 0.5), vec2(0.55, -0.5))) - 0.14; }   // venom: a cross
	else if (k == 14) { d = max(abs(r - 0.6) - 0.14, -(abs(p.x - p.y * 0.3) - 0.16)); }                                   // a ring that is broken
	return d;
}
const vec3 TINT[16] = vec3[16](vec3(1.0), vec3(1.0, 0.36, 0.05), vec3(0.45, 0.85, 0.95), vec3(1.0, 0.85, 0.30), vec3(0.04, 0.62, 0.66), vec3(1.0, 0.62, 0.02), vec3(1.0, 0.56, 0.62), vec3(0.50, 0.18, 0.80), vec3(1.0, 0.93, 0.62), vec3(0.26, 0.27, 0.55), vec3(1.0, 0.30, 0.34), vec3(1.0, 0.76, 0.10), vec3(1.0, 0.16, 0.04), vec3(0.45, 0.66, 0.05), vec3(1.0, 0.80, 0.25), vec3(1.0));
const vec3 PLUM = vec3(0.10, 0.02, 0.11);

void fragment() {
	int k = int(kind); vec3 col = vec3(0.0); float a = 0.0; float add = 0.0;
	if (way < 1.5) {
		vec2 p = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0; float core; float d = shape(k, p, core); float aa = fwidth(d) + 0.001;
		float fill = smoothstep(aa, -aa, d), rim = smoothstep(aa, -aa, d - 0.17);
		if (rim < 0.01) { discard; }
		vec3 c = TINT[k] * 1.25;
		if (k == 1 || k == 12) { c = mix(TINT[k] * 1.6, vec3(3.0, 2.0, 0.6), clamp(core, 0.0, 1.0)); }
		else if (k == 6) { c = mix(TINT[k] * 1.2, vec3(1.3, 0.9, 0.2), step(0.05, core)); }
		else if (k == 11) { c = mix(TINT[k] * 1.6, PLUM, step(0.02, core)); }
		else if (k == 5) { c = p.y > 0.22 ? vec3(1.15, 1.2, 1.3) : mix(TINT[k] * 1.3, PLUM, step(0.45, fract(p.x * 2.6 + 0.2))); }
		else { c = mix(c, vec3(1.8), clamp(core, 0.0, 1.0)); }
		col = mix(PLUM, c, fill); a = rim * min(fade, 1.0);
	} else if (way < 2.5) {   // the light of it along the steel
		float x = (UV.x - 0.5) * 2.0; float y = (UV.y - 0.5) * 2.0;
		float g = max(0.0, 1.0 - y * y) * smoothstep(1.0, 0.7, abs(x)); g *= g;
		int k2 = int(seed + 0.5); vec3 c = TINT[k2];
		float wave = k2 == 1 || k2 == 12 ? 0.75 + 0.25 * sin(x * 14.0 - now * 9.0) : k2 == 4 ? 0.7 + 0.3 * sin(x * 9.0 + now * 5.0) : k2 == 8 ? 0.7 + 0.3 * step(0.8, fract(sin(floor(x * 12.0)) * 43.7)) : 1.0;
		a = g * wave * fade * 0.85; col = c * 1.3; add = 0.15;
	} else {   // lightning, in jags that jump
		float tick = floor(now * 18.0 + seed * 31.0); float n = max(3.0, half_.x * 7.0); float u = UV.x * n; float i = floor(u);
		float a0 = fract(sin((i + tick * 13.0) * 12.9898) * 43758.5) - 0.5, a1 = fract(sin((i + 1.0 + tick * 13.0) * 12.9898) * 43758.5) - 0.5;
		float off = mix(a0, a1, fract(u)) * 1.3 * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
		float y = abs((UV.y - 0.5) * 2.0 - off);
		float fill = smoothstep(0.16, 0.08, y), rim = smoothstep(0.42, 0.26, y);
		col = mix(mix(PLUM, TINT[3], smoothstep(0.34, 0.22, y)), vec3(2.6, 2.5, 1.9), fill); a = rim * fade;
	}
	if (a < 0.01) { discard; }
	ALBEDO = col * a; ALPHA = a * (1.0 - add);
}
