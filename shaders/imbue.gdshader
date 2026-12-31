shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/tints.gdshaderinc"
// What the imbuements give off, one batch for everybody, see ImbueFx. What is in the steel itself is shaders/imbued.gdshaderinc.
// Instance: the origin is where it began, the first column its speed, or the blade from guard to tip. The second: birth, life, size. The third, of a glow: half the width of the blade, and its seed says how far the middle is bowed out.
// Custom: kind (1 to 12 the imbuements, 13 venom, 14 a halo broken), a seed, what it is (0 a mote, 2 the glow round a blade, 3 a fork of lightning, 4 a wisp), strength.
uniform float now;
varying flat float kind; varying flat float seed; varying flat float way; varying float fade; varying flat vec4 box; varying flat float old;

void vertex() {
	kind = floor(INSTANCE_CUSTOM.x + 0.5); seed = INSTANCE_CUSTOM.y; way = floor(INSTANCE_CUSTOM.z + 0.5); fade = INSTANCE_CUSTOM.w; int k = int(kind);
	vec3 o = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz; float size = MODEL_MATRIX[1].z, age = now - MODEL_MATRIX[1].x, a = way == 2.0 ? 0.5 : age / max(MODEL_MATRIX[1].y, 0.01); old = a; vec4 c;
	if (way < 0.5 || way > 3.5) {   // it floats: soon slowed by the air, then it rises or sinks as its weight says, and wavers
		float g = k == 1 || k == 12 ? 0.75 : k == 2 ? -0.22 : k == 4 || k == 7 || k == 13 ? -0.45 : k == 6 ? -0.12 : k == 11 || k == 14 ? 0.0 : 0.22, still = 1.0 - exp(-3.2 * age);
		vec3 go = v / 3.2 * still + vec3(0.0, 0.5 * g * age * age, 0.0), sway = vec3(sin(age * 5.0 + seed * 40.0), 0.0, cos(age * 4.3 + seed * 70.0)) * 0.045 * min(age * 2.0, 1.0) * (k == 11 || k == 14 ? 0.0 : 1.0), p = o + go + sway;
		vec3 speed = v * exp(-3.2 * age) + vec3(0.0, g * age, 0.0) + vec3(cos(age * 5.0 + seed * 40.0), 0.0, -sin(age * 4.3 + seed * 70.0)) * 0.16;
		float d = length(p - CAMERA_POSITION_WORLD); size *= clamp(d / 2.0, 0.4, 1.0) * clamp(d / 7.0, 1.0, 1.8);   // small before your own eyes, not lost at ten paces
		fade *= smoothstep(0.0, 0.12, a) * smoothstep(1.0, 0.5, a) * step(a, 1.0) * step(0.0, a); c = VIEW_MATRIX * vec4(p, 1.0);
		if (way > 3.5) {   // drawn out along its way
			vec2 dir = (VIEW_MATRIX * vec4(speed, 0.0)).xy; float l = length(dir); dir = l > 0.01 ? dir / l : vec2(0.0, 1.0); float grow = 0.55 + 0.65 * sqrt(clamp(a, 0.0, 1.0)); vec2 half_ = size * vec2((1.9 + min(l, 2.0) * 0.5) * grow, 1.0);
			c.xy += dir * VERTEX.x * 2.0 * half_.x + vec2(-dir.y, dir.x) * VERTEX.y * 2.0 * half_.y; box = vec4(half_, 0.0, 0.0);
		} else { c.xy += VERTEX.xy * size; box = vec4(size); }
		if (fade <= 0.0) { c.xyz = vec3(0.0); }
	} else {   // from end to end, turned to the eye
		vec3 p0 = (VIEW_MATRIX * vec4(o, 1.0)).xyz, ax = (VIEW_MATRIX * vec4(v, 0.0)).xyz; float l = max(length(ax), 0.001); ax /= l; vec3 n = normalize(cross(ax, -p0)); float d = length(p0);
		if (way < 2.5) {
			vec3 side = (VIEW_MATRIX * vec4(MODEL_MATRIX[2].xyz, 0.0)).xyz; float bow = seed * dot(side, n) / max(length(side), 1e-4), w = max(abs(dot(side, n)), 0.007), m = size * clamp(d / 5.0, 0.6, 2.2);   // as wide as the blade is seen from here, and the light around it
			box = vec4(l, w, m, bow); c = vec4(p0 + ax * (VERTEX.x * (l + 2.0 * m) + 0.5 * l) + n * VERTEX.y * 2.0 * (w + m + abs(bow)), 1.0); c.xyz *= 1.0 + 0.012 / max(d, 0.1);   // behind the steel, so that the steel stays clean
		} else {
			float w = size * clamp(d / 8.0, 1.0, 3.0); fade *= 1.0 - a * a; if (a > 1.0 || a < 0.0) { w = 0.0; }
			box = vec4(l, w, 0.0, 0.0); c = vec4(p0 + ax * (VERTEX.x + 0.5) * l + n * VERTEX.y * w, 1.0); c.z += 0.08; if (w <= 0.0) { c.xyz = vec3(0.0); }
		}
	}
	POSITION = PROJECTION_MATRIX * c;
}


void fragment() {
	int k = int(kind); vec3 tint = TINT[k], col = tint; float a = 0.0, over = 0.75;   // over: how much it hides, the rest is light added
	if (way > 3.5) {   // a wisp: a small ghost of light with a round head and a tail that curls away
		float u = UV.x, y = (UV.y - 0.5) * 2.0, tail = 1.0 - u; y += sin(tail * 4.0 + seed * 40.0 + now * 3.0) * 0.45 * tail * tail;
		float w = 0.85 * pow(clamp(u * 1.02, 0.0, 1.0), 1.3) * sqrt(clamp((1.0 - u) * 5.0, 0.0, 1.0)), d = abs(y) / max(w, 0.02); float body = smoothstep(1.0, 0.35, d) * smoothstep(0.0, 0.25, u), core = smoothstep(0.55, 0.0, d) * smoothstep(0.45, 0.85, u);
		a = (0.75 * body + 0.25 * core) * min(fade, 1.0); col = mix(tint * 1.05, vec3(1.25), core * 0.55); over = 0.85;
	} else if (way < 0.5) {
		vec2 p = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0; float r = length(p);
		if (k == 6) { float t = seed * 6.28 + now * 1.4; p = vec2(cos(t) * p.x + sin(t) * p.y, cos(t) * p.y - sin(t) * p.x) * vec2(1.0, 1.5 + 0.7 * sin(now * 3.0 + seed * 20.0)); float d = length(p) - 0.62 + 0.22 * smoothstep(0.25, 0.0, abs(p.y)) * step(0.0, p.x); a = smoothstep(fwidth(d), -fwidth(d), d); col = mix(vec3(1.2, 0.95, 0.98), tint * 1.25, smoothstep(0.4, -0.6, p.x)); over = 0.95; }   // a petal
		else if (k == 11) { float d = max(length(p - vec2(0.0, 0.55)), length(p + vec2(0.0, 0.55))) - 0.98, px = fwidth(d); float line = smoothstep(0.085 + px, 0.085, abs(d + 0.085)), iris = smoothstep(0.24 + px, 0.24, r); a = max(max(line, iris), 0.25 * smoothstep(0.35, 0.0, d)); col = tint * 1.35; over = 0.85; }   // an eye
		else if (k == 14) { float an = atan(p.y, p.x), gap = smoothstep(0.30, 0.36, abs(abs(an - 0.9) - 0.0)) , ring = abs(r - 0.68), px = fwidth(r); a = max(smoothstep(0.055 + px, 0.055, ring), 0.3 * smoothstep(0.26, 0.0, ring)) * gap; col = tint * 1.3; over = 0.85; }   // a ring that is broken
		else { float core = smoothstep(0.40, 0.18, r); a = max(core, 0.35 * smoothstep(1.0, 0.2, r)); col = mix(tint * 1.3, vec3(2.0), core * 0.6); over = 0.5; }   // a spark
		a *= min(fade, 1.0);
	} else if (way < 2.5) {   // the glow: it keeps to the outline of the blade, brightest where it touches
		float l = box.x, w = box.y, m = box.z, x = (UV.x - 0.5) * (l + 2.0 * m) + 0.5 * l, s = x / l, y = abs((UV.y - 0.5) * -2.0 * (w + m + abs(box.w)) - box.w * 4.0 * s * (1.0 - s)); float here = w * sqrt(clamp((1.0 - s) * 4.5, 0.0, 1.0));
		float d = length(max(vec2(x - l, y - here), vec2(0.0))) / m, breath = 0.88 + 0.12 * sin(now * 2.1 + x * 5.0); float near = exp(-d * 9.0), wide = pow(max(1.0 - d, 0.0), 2.5);
		a = (0.50 * near + 0.30 * wide) * smoothstep(0.0, 0.14, s) * fade * breath; col = mix(tint * 1.25, tint * 0.6 + 0.9, near * 0.45); over = 0.7;
	} else {   // lightning, in jags that jump: a white thread with its light around it
		float tick = floor(now * 18.0 + seed * 31.0), n = max(4.0, box.x * 6.0), u = UV.x * n, i = floor(u), a0 = fract(sin((i + tick * 13.0) * 12.9898) * 43758.5) - 0.5, a1 = fract(sin((i + 1.0 + tick * 13.0) * 12.9898) * 43758.5) - 0.5;
		float y = abs((UV.y - 0.5) * 2.0 - mix(a0, a1, fract(u)) * 1.1 * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x)), thread = smoothstep(0.085, 0.045, y), light_ = pow(max(1.0 - y / 0.45, 0.0), 2.2);
		a = max(thread, light_ * 0.6) * fade; col = mix(tint * 1.3, vec3(2.4, 2.3, 1.9), thread); over = 0.7;
	}
	if (a < 0.004) { discard; }
	ALBEDO = col * a; ALPHA = a * over;
}
