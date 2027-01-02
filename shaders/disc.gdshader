shader_type canvas_item;
// The land painted on a round sheet that turns under you: meadow, lilac rock. ring: a paper rim with a mark for north.
uniform sampler2D high : repeat_disable, filter_linear_mipmap;   // heights in metres
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap;
uniform float r = 86.0; uniform float rim = 12.0; uniform vec2 at = vec2(0.5); uniform float yaw = 0.0; uniform float span = 0.2;   // span: how much of the land the disc is wide
uniform float level = -99.0;   // of the water
uniform vec2 size = vec2(200.0); uniform bool whole = false; uniform bool deep = false; uniform bool aloft = false;   // whole: the big map, square, `at` in its middle
float fill_(float d, float px) { return 1.0 - smoothstep(-0.5 * px, 0.5 * px, d); }
void fragment() {
	vec2 p = (UV - 0.5) * size; float d = length(p); float px = max(fwidth(p.y), 0.4); float s = sin(yaw); float c = cos(yaw); mat2 m = mat2(vec2(c, -s), vec2(s, c)); vec2 q = m * p; float k = span / (whole ? size.x : 2.0 * r); vec2 u = at + q * k;
	vec2 e = vec2(1.6 / (deep ? 1025.0 : 2049.0)); float h = texture(high, u).r; vec2 fall = vec2(texture(high, u + vec2(e.x, 0.0)).r - texture(high, u - vec2(e.x, 0.0)).r, texture(high, u + vec2(0.0, e.y)).r - texture(high, u - vec2(0.0, e.y)).r) / 6.4;
	float lit_ = clamp(dot(fall, m * vec2(0.42, 0.90)) * 0.85, -0.42, 0.42);   // light from above the disc, wherever you look
	float g = texture(grain_t, u * (whole ? 3.0 : 9.0) * (deep || aloft ? 1.0 : 2.0)).g; vec3 st = mix(vec3(0.735, 0.885, 0.600), vec3(0.800, 0.720, 0.900), smoothstep(12.0, 22.0, h)) * (0.94 + 0.12 * g) * (1.0 + lit_ * 0.55); if (deep) st = mix(vec3(0.985, 0.835, 0.640), vec3(0.545, 0.455, 0.690), smoothstep(1.0, 9.0, h)) * (0.94 + 0.12 * g); if (aloft) st = mix(vec3(1.0, 0.985, 0.950), vec3(0.640, 0.800, 0.950), smoothstep(1.0, 14.0, h)) * (0.96 + 0.08 * g);
	float lv = deep || aloft ? 0.5 : h / 6.0; float line = abs(fract(lv + 0.5) - 0.5) / max(fwidth(lv), 0.002); st *= 1.0 - 0.13 * (1.0 - smoothstep(0.5, 1.4, line)) * smoothstep(1.1, 0.35, fwidth(lv)); if (!deep && !aloft) st = mix(st, mix(vec3(0.62, 0.86, 0.90), vec3(0.42, 0.66, 0.84), smoothstep(1.0, 14.0, level - h)), smoothstep(0.15, -0.35, h - level)); if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) st = deep ? vec3(0.545, 0.455, 0.690) : aloft ? vec3(0.640, 0.800, 0.950) : vec3(0.93, 0.90, 0.96);
	if (whole) { COLOR = vec4(st, 1.0); }
	else {
		st *= 1.0 - 0.10 * smoothstep(r - 12.0, r, d); float R = r + rim; float t = (d - r) / rim; vec2 nn = p / max(d, 0.01); float lit = dot(nn, vec2(-0.42, -0.90)); float cg = texture(grain_t, q / 260.0).r; vec3 cu = mix(vec3(1.0, 0.965, 0.90), vec3(1.0, 0.895, 0.78), smoothstep(0.35, 0.8, texture(grain_t, q / 400.0).b)) * (0.97 + 0.05 * cg);
		cu *= 1.0 + 0.05 * lit * (smoothstep(0.75, 1.0, t) - smoothstep(0.25, 0.0, t)); float a = atan(q.y, q.x) / TAU; float n = 72.0; float big = step(0.5, mod(floor(a * n + 0.5) + 72.0, 6.0)); float tick = abs(fract(a * n + 0.5) - 0.5) * TAU * d / n; cu *= 1.0 - 0.45 * fill_(tick - 0.7, px) * step(big > 0.5 ? 0.52 : 0.26, t) * step(t, 0.82);
		cu = mix(cu, vec3(1.0, 0.45, 0.38), fill_(max(max(abs(q.x) - (-q.y - r + 1.0) * 0.62, -q.y - R + 2.5), q.y), px)); 
		vec3 o2 = mix(st, cu, smoothstep(r - 0.5 * px, r + 0.5 * px, d)); o2 = mix(o2, vec3(0.228, 0.137, 0.286), 1.0 - smoothstep(0.7, 1.5, abs(d - r))); o2 = mix(o2, vec3(0.228, 0.137, 0.286), smoothstep(R - 1.6, R - 0.8, d)); float in_ = 1.0 - smoothstep(R - 0.5 * px, R + 0.5 * px, d); float sh = 0.26 * pow(1.0 - smoothstep(-4.0, 9.0, length(p - vec2(0.0, 3.0)) - R), 1.6);
		COLOR = vec4(mix(vec3(0.36, 0.26, 0.52), o2, in_), mix(sh, 1.0, in_) * COLOR.a);
	}
}
