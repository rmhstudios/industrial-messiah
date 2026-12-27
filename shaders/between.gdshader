shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A picture between two drawn ones: the last painting, moved to where the eye is now. See scripts/client/between.gd.
uniform sampler2D pic : filter_linear, repeat_disable;
uniform sampler2D flow : filter_nearest, repeat_disable;   // x: metres away, w: 1 for what moves by itself, yz: where it was on the screen a painting before. See between.glsl
uniform float ahead = 0.0;     // time since the last painting, in steps between two paintings. 0: show it as it is
uniform mat4 turn;             // from the eye that saw the painting to the eye now
uniform mat4 guess;            // to where the eye would be had it gone on as before
uniform vec4 lens;             // half the width and height of the view one metre away: then, now
uniform float part = 1.0;      // how much of the painting's width the window shows
const vec2 TAPS[5] = vec2[5](vec2(0.0), vec2(-1.0, -0.6), vec2(1.0, 0.6), vec2(-0.6, 1.0), vec2(0.6, -1.0));

// Where something seen at q in the painting is now.
vec2 moved(vec2 q, out float far) {
	vec4 f = textureLod(flow, clamp(q, vec2(0.001), vec2(0.999)), 0.0); far = f.x;
	vec2 n = vec2(q.x * 2.0 - 1.0, 1.0 - q.y * 2.0) * lens.xy; vec4 at = vec4(n * f.x, -f.x, 1.0); vec3 p = (turn * at).xyz;
	if (p.z > -0.01) { return q; }
	n = p.xy / (-p.z * lens.zw); if (f.w < 0.5) { return vec2(n.x * 0.5 + 0.5, 0.5 - n.y * 0.5); }
	// It goes on as it did, and only what the mouse did meanwhile is added. Not the whole way of the eye: the cab you sit in goes the same way.
	vec3 g = (guess * at).xyz; n = g.z > -0.01 ? vec2(0.0) : n - g.xy / (-g.z * lens.zw); return q - f.yz * ahead + vec2(n.x, -n.y) * 0.5;
}
void fragment() {
	vec2 at = vec2(0.5 + (UV.x - 0.5) * part, UV.y), best = at; if (ahead > 0.0) {
		// Something near may have come in from the side, so the neighbours are asked as well. Of all that ends up here the nearest is in front.
		vec2 size = vec2(textureSize(pic, 0)), reach = 0.016 * vec2(size.y / size.x, 1.0); float front = 1e9, back = -1.0; vec2 behind = at; float d;
		for (int i = 0; i < 5; i++) {
			vec2 o = at + TAPS[i] * reach; vec2 q = at - (moved(o, d) - o); q -= moved(q, d) - at; vec2 miss = (moved(q, d) - at) * size;
			if (dot(miss, miss) < 2.0 && d < front) { front = d; best = q; }
			if (d > back) { back = d; behind = q; }
		}
		if (front > 1e8) { best = behind; }   // it was hidden: what lies behind it reaches in
	}
	best = 1.0 - abs(1.0 - abs(best));   // beyond the edge: as in a mirror
	COLOR = vec4(textureLod(pic, best, 0.0).rgb, 1.0);
}
