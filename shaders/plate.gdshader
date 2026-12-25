shader_type canvas_item;
// Every sheet of the interface: cream paper with round corners, washed with a little watercolour, a plum line drawn round it by
// hand and a soft lilac shadow. Nothing moves, nothing reads the screen.
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap;   // r fine grain, g coarse, b blotches. tools/art/ui_cast.py
uniform vec2 size = vec2(200.0);          // of the sheet, without the margin for its shadow
uniform vec4 cut = vec4(14.0);            // how round the corners are: top left, top right, bottom right, bottom left
uniform float lip = 0.0; uniform float foot = 0.0;   // a pastel band along the top, along the bottom
uniform float pit = 0.0;                  // a whiter field this far in from the sides, below the band
uniform float lamp = 0.0;                 // a small sun at the left of the band
uniform vec4 bar : source_color = vec4(0.0); uniform float bar_w = 0.0;   // coloured ribbon down the left side
const float M = 12.0;                     // margin for the shadow, see UI.Plate
const vec3 PLUM = vec3(0.228, 0.137, 0.286);

float shape(vec2 p, vec2 s, vec4 c) { vec2 q = p - s * 0.5; float r = q.x < 0.0 ? (q.y < 0.0 ? c.x : c.w) : (q.y < 0.0 ? c.y : c.z); r = min(r, min(s.x, s.y) * 0.5); vec2 d = abs(q) - s * 0.5 + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
float fill_(float d, float px) { return 1.0 - smoothstep(-0.6 * px, 0.6 * px, d); }
void fragment() {
	vec2 p = UV * (size + 2.0 * M) - M; float px = max(fwidth(p.y), 0.4); float g = texture(grain_t, p / 420.0).r; float w = texture(grain_t, p / 760.0 + 0.37).b; float w2 = texture(grain_t, p / 540.0 + 0.71).b;
	vec2 wob = (vec2(texture(grain_t, p / 260.0 + 0.11).b, texture(grain_t, p / 260.0 + 0.57).b) - 0.5) * 1.6; float d = shape(p + wob, size, cut);   // the line is drawn by a hand
	vec3 c = mix(vec3(1.0, 0.984, 0.945), vec3(1.0, 0.952, 0.894), smoothstep(0.35, 0.75, w)); c = mix(c, vec3(0.975, 0.940, 0.985), smoothstep(0.55, 0.9, w2) * 0.7); c *= 0.975 + 0.04 * g;
	if (lip > 0.0 || foot > 0.0) {
		float j = lip > 0.0 ? p.y - lip : size.y - foot - p.y; vec3 band = mix(vec3(1.0, 0.872, 0.690), vec3(1.0, 0.768, 0.716), smoothstep(0.0, 1.0, p.x / max(size.x, 1.0) + (w - 0.5) * 0.5)); band = mix(band, vec3(0.850, 0.800, 0.985), smoothstep(0.55, 1.05, p.x / max(size.x, 1.0) + (w2 - 0.5) * 0.4)); band *= 0.97 + 0.05 * g;
		j += (w - 0.5) * 2.0; c = mix(c, band, fill_(j, px * 1.4)); c = mix(c, PLUM, (1.0 - smoothstep(0.35, 1.25, abs(j))) * 0.55);
	}
	if (pit > 0.0) { vec2 a = vec2(pit, lip + 12.0); vec2 b = size - vec2(pit); float e = shape(p - a + wob * 0.6, b - a, vec4(15.0)); c = mix(c, vec3(1.0, 0.995, 0.978) * (0.985 + 0.02 * g), fill_(e, px)); c = mix(c, PLUM, (1.0 - smoothstep(0.2, 1.0, abs(e))) * 0.22); }
	if (lamp > 0.0) {   // a sun as a child draws it
		vec2 q = p - vec2(34.0, lip * 0.5); float r = length(q); float a = atan(q.y, q.x); float ray = abs(fract(a / TAU * 10.0 + 0.02 * sin(TIME * 0.6)) - 0.5) * TAU / 10.0 * r; c = mix(c, vec3(1.0, 0.985, 0.90), exp(-max(r - 8.0, 0.0) * 0.18) * 0.7);
		c = mix(c, vec3(0.945, 0.585, 0.30), fill_(max(ray - 1.0, abs(r - 13.2) - 2.6), px)); c = mix(c, vec3(0.945, 0.585, 0.30), fill_(r - 8.4, px)); c = mix(c, mix(vec3(1.0, 0.90, 0.52), vec3(1.0, 0.80, 0.34), smoothstep(-6.0, 6.0, q.y)), fill_(r - 7.0, px));
	}
	if (bar_w > 0.0) { float x = p.x - bar_w * 0.62 + (w - 0.5) * 1.5; c = mix(c, bar.rgb * (0.95 + 0.10 * g) + 0.05, bar.a * fill_(x, px)); }
	c = mix(c, PLUM, smoothstep(-2.0, -1.0, d) * 0.92);
	float in_ = fill_(d, px); float far = shape(p - vec2(0.0, 3.5), size, cut); float shade = 0.26 * pow(1.0 - smoothstep(-4.0, 9.0, far), 1.5);
	COLOR = vec4(mix(vec3(0.36, 0.26, 0.52), c, in_), COLOR.a * mix(shade, 1.0, in_));
}
