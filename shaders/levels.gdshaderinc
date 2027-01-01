// Levels of detail for what is made of many small pieces, see native/src/levels.rs and scripts/client/levels.gd. The further off a plant is, the fewer
// pieces it has, and those that stay are larger for it: as many of them on a spot of the picture at any distance. Nothing is swapped for anything.
global uniform float reach;   // how much further than usual things are drawn finely: setting, lens and size of the picture, Levels.reach
instance uniform vec2 whole = vec2(0.0);   // metres up to which every piece is drawn, 0 for what has no levels, and the least share of them that is ever left
const float FADE = 0.25;   // the share of those in sight that are on their way out
// How many of its pieces a plant shows at `d` metres. Over 1 / (1 - FADE) all of them are full size. Levels.share says the same
float share_at(float d) { return clamp(1.3334 * pow(whole.x * reach / max(d, 0.1), 2.0), whole.y, 1.3334); }
// `piece`: its middle and rank. `more`: how much larger the rest become, 0.5 keeps the whole area and less than that lets go what hid behind others.
// `tuck`: how far the rest move in towards the trunk for it, below zero for what stands by itself: that gets wider and no taller.
vec3 thinned(vec3 v, vec4 piece, float d, float more, float tuck) {
	if (whole.x <= 0.0 || piece.w <= 0.0) { return v; }   // bark and bodies have no rank
	float f = share_at(d), t = max(f - 1.0, 0.0) / (FADE * f), area = (1.0 - FADE) * f + FADE * f / 3.0 * (1.0 - t * t * t), grow = pow(area, -more), size = clamp((f - piece.w) / (FADE * f), 0.0, 1.0);
	vec3 c = piece.xyz; float out_ = length(c.xz); c.xz *= 1.0 - min(max(tuck, 0.0) * (grow - 1.0) / max(out_, 0.01), 0.5);   // larger leaves reach out further, so they sit further in
	return c + (v - piece.xyz) * size * vec3(grow, tuck < 0.0 ? 1.0 : grow, grow);
}
// Whether a plant is there at all, 0 to 1, at `far` metres: from a distance between span.x and span.y until one between span.z and span.w, `dice` says which. So they never
// come or go all together, like a wave round whoever walks. Where both are the same another layer takes over on the spot.
float shown(vec4 s, float far, float dice) {
	float a = s.y - s.x, b = s.w - s.z, from = s.x + a * 0.75 * dice, to = s.z + b * 0.75 * dice;
	return (s.y <= 0.0 ? 1.0 : a > 0.0 ? smoothstep(from, from + a * 0.25, far) : step(s.y, far)) * (b > 0.0 ? 1.0 - smoothstep(to, to + b * 0.25, far) : 1.0 - step(s.w, far));
}
