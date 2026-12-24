shader_type canvas_item;
// Every plate of the interface: cast iron with cut corners and sloped sides like the bunkers, a course of sandstone along
// one edge, rivets, wear on the ridges and sand on whatever faces up. Nothing moves, nothing reads the screen.
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap;   // r iron, g stone, b blotches. tools/art/ui_cast.py
uniform vec2 size = vec2(200.0);          // of the plate, without the margin for its shadow
uniform vec4 cut = vec4(14.0);            // corner cuts: top left, top right, bottom right, bottom left
uniform vec2 slope = vec2(0.0);           // how far the sides lean in at the top and at the bottom
uniform float bevel = 4.0; uniform float lip = 0.0; uniform float foot = 0.0;   // stone along the top, along the bottom
uniform float stud = 0.0;                 // rivets, this far in from the corners
uniform float pit = 0.0;                  // a sunk screen this far in from the sides, below the lip
uniform float lamp = 0.0;                 // a small amber light in the stone at the left: the machine is on
uniform vec4 bar : source_color = vec4(0.0); uniform float bar_w = 0.0;   // coloured inlay down the left side
const float M = 12.0;                     // margin for the shadow, see UI.Plate
const vec3 SUN = vec3(-0.42, -0.90, 0.0);

void edge(inout float d, inout vec2 n, vec2 p, vec2 a, vec2 m) { float k = dot(p - a, m); if (k > d) { d = k; n = m; } }
/// Distance to the outline (negative inside) and which way the nearest side faces.
float shape(vec2 p, vec2 s, vec4 c, vec2 l, out vec2 n) {
	float d = -1e5; n = vec2(0.0, -1.0); float q = 0.70711; vec2 side = normalize(vec2(s.y, l.y - l.x));
	edge(d, n, p, vec2(0.0), vec2(0.0, -1.0)); edge(d, n, p, s, vec2(0.0, 1.0));
	edge(d, n, p, vec2(l.x, 0.0), vec2(-side.x, side.y)); edge(d, n, p, vec2(s.x - l.x, 0.0), side);
	if (c.x > 0.0) edge(d, n, p, vec2(l.x + c.x, 0.0), vec2(-q, -q)); if (c.y > 0.0) edge(d, n, p, vec2(s.x - l.x - c.y, 0.0), vec2(q, -q));
	if (c.z > 0.0) edge(d, n, p, vec2(s.x - l.y - c.z, s.y), vec2(q, q)); if (c.w > 0.0) edge(d, n, p, vec2(l.y + c.w, s.y), vec2(-q, q));
	return d;
}
vec3 iron(vec2 p, float w) { float g = texture(grain_t, p / 420.0).r; float s = texture(grain_t, p / 900.0 + 0.37).b; vec3 c = vec3(0.178, 0.150, 0.122) * (0.55 + 0.90 * g); c = mix(c, vec3(0.265, 0.155, 0.088) * (0.55 + 0.9 * g), smoothstep(0.62, 0.95, s) * 0.6); return c * (0.92 + 0.16 * w); }
vec3 stone(vec2 p, float w) { float g = texture(grain_t, p / 380.0 + 0.2).g; float beds = texture(grain_t, vec2(p.x / 2600.0, p.y / 90.0) + 0.6).b; vec3 c = mix(vec3(0.60, 0.475, 0.335), vec3(0.735, 0.62, 0.46), beds); return c * (0.80 + 0.40 * g) * (0.95 + 0.1 * w); }
void fragment() {
	vec2 p = UV * (size + 2.0 * M) - M; vec2 n; float d = shape(p, size, cut, slope, n); float px = max(fwidth(p.y), 0.4); float w = texture(grain_t, p / 210.0 + 0.71).b;
	bool cap = lip > 0.0 && p.y < lip; bool base = foot > 0.0 && p.y > size.y - foot; bool rock = cap || base;
	vec3 c = rock ? stone(p, w) : iron(p, w); if (!rock) c *= 1.16 - 0.36 * p.y / max(size.y, 1.0);
	// the slanted rim catches the light on its upper sides, and the ridge behind it is worn bare
	float lit = dot(vec3(n, 0.0), SUN); float rim = smoothstep(-bevel - px, -bevel + px, d); c *= 1.0 + rim * lit * (rock ? 0.42 : 0.9);
	float ridge = 1.0 - smoothstep(0.0, 1.1, abs(d + bevel)); c += (rock ? vec3(0.16, 0.14, 0.11) : vec3(0.36, 0.28, 0.19)) * ridge * (0.25 + 0.75 * max(lit, 0.0)) * smoothstep(0.25, 0.8, w);
	// a groove runs round the iron, as if a second plate lay on the first
	if (!rock && bevel > 3.5) { float e = d + bevel + 5.5; c *= 1.0 - 0.55 * (1.0 - smoothstep(0.3, 1.3, abs(e))); c += vec3(0.13, 0.105, 0.08) * (1.0 - smoothstep(0.2, 1.1, abs(e + 1.5))) * max(-lit, 0.0) + vec3(0.09, 0.07, 0.05) * (1.0 - smoothstep(0.2, 1.1, abs(e - 1.5))) * max(lit, 0.0); }
	// joints between stone and iron
	if (lip > 0.0) { float j = p.y - lip; c *= 1.0 - 0.85 * (1.0 - smoothstep(0.0, 1.6, abs(j))); c *= 1.0 - 0.45 * smoothstep(9.0, 0.0, j) * step(0.0, j); }
	if (foot > 0.0) { float j = size.y - foot - p.y; c *= 1.0 - 0.85 * (1.0 - smoothstep(0.0, 1.6, abs(j))); c += vec3(0.10, 0.08, 0.055) * (1.0 - smoothstep(0.0, 1.2, abs(j + 2.2))); }
	if (pit > 0.0) {   // sunk screen: dark glass over sand, darkest under its upper edge
		vec2 a = vec2(pit + max(slope.x, slope.y), lip + 10.0); vec2 b = size - vec2(a.x, pit); vec2 m; float e = shape(p - a, b - a, vec4(9.0), vec2(0.0), m); float down = -dot(vec3(m, 0.0), SUN);
		vec2 u = (p - a) / (b - a); vec3 g = mix(vec3(0.052, 0.039, 0.029), vec3(0.092, 0.064, 0.042), smoothstep(0.1, 1.0, u.y)); g *= 0.88 + 0.24 * texture(grain_t, vec2(p.x / 900.0, p.y / 260.0)).b; g *= 1.0 - 0.55 * smoothstep(-16.0, 0.0, e) * step(0.0, down);
		c = mix(c, g, 1.0 - smoothstep(-0.7 * px, 0.7 * px, e)); float s = 1.0 - smoothstep(0.0, 2.4, abs(e - 1.2)); c = mix(c, down > 0.0 ? vec3(0.02, 0.014, 0.01) : vec3(0.36, 0.28, 0.20), s * (down > 0.0 ? 0.9 : 0.55));
	}
	if (stud > 0.0) {
		vec2 q = vec2(min(p.x - slope.x, size.x - slope.x - p.x), min(p.y - lip, size.y - foot - p.y)) - stud; float r = length(q); vec2 o = q; if (p.x > size.x * 0.5) o.x = -o.x; if (p.y > size.y * 0.5) o.y = -o.y;
		c *= 1.0 - 0.6 * (1.0 - smoothstep(3.6, 5.6, r)); vec3 h = vec3(0.30, 0.245, 0.185) * (0.75 - 0.22 * (o.x * 0.42 + o.y * 0.9)); c = mix(c, h, 1.0 - smoothstep(3.3 - px, 3.3 + px, r));
	}
	if (lamp > 0.0) { float r = length(p - vec2(slope.x + 34.0, lip * 0.5)); c = mix(c, vec3(0.05, 0.035, 0.025), 1.0 - smoothstep(7.4 - px, 7.4 + px, r)); c = mix(c, mix(vec3(1.0, 0.84, 0.56), vec3(0.88, 0.42, 0.12), smoothstep(0.0, 5.0, r)), 1.0 - smoothstep(5.0 - px, 5.0 + px, r)); c += vec3(0.55, 0.26, 0.07) * exp(-max(r - 5.0, 0.0) * 0.16) * 0.40; }
	if (bar_w > 0.0) { float x = p.x - bar_w; c = mix(c, bar.rgb * (0.78 + 0.44 * texture(grain_t, p / 300.0).r) * (1.0 + 0.5 * rim * lit), bar.a * (1.0 - smoothstep(-px, px, x))); c *= 1.0 - 0.8 * bar.a * (1.0 - smoothstep(0.0, 1.5, abs(x))); }
	// sand lies on the upper rim
	float dust = max(-n.y, 0.0) * smoothstep(-bevel - 3.0 - 5.0 * w, -bevel + 1.0, d) * smoothstep(0.42, 0.85, texture(grain_t, vec2(p.x / 340.0, 0.13)).b); c = mix(c, vec3(0.76, 0.60, 0.42), dust * (rock ? 0.35 : 0.62));
	c = mix(c, vec3(0.028, 0.02, 0.014), smoothstep(-1.7, -0.7, d));   // dark outline, so that it holds against sand and sky alike
	float in_ = 1.0 - smoothstep(-0.5 * px, 0.5 * px, d); vec2 k; float far = shape(p - vec2(0.0, 3.0), size, cut, slope, k); float shade = 0.42 * pow(1.0 - smoothstep(-4.0, 9.0, far), 1.6);
	COLOR = vec4(mix(vec3(0.03, 0.02, 0.012), c, in_), COLOR.a * mix(shade, 1.0, in_));
}
