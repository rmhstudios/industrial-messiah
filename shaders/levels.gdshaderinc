// Levels of detail for what is made of many small pieces, see native/src/levels.rs and scripts/client/levels.gd. The further off a plant is, the fewer
// pieces it has, and those that stay are larger for it: as many of them on a spot of the picture at any distance. Nothing is swapped for anything.
global uniform float reach;   // how much further than usual things are drawn finely: setting, lens and size of the picture, Levels.reach
instance uniform vec2 whole = vec2(0.0);   // metres up to which every piece is drawn, 0 for what has no levels, and the least share of them that is ever left
const float FADE = 0.25;   // the share of those in sight that are on their way out
// How many of its pieces a plant shows at `d` metres. Over 1 / (1 - FADE) all of them are full size. Levels.share says the same
float share_at(float d) { return clamp(1.3334 * pow(whole.x * reach / max(d, 0.1), 2.0), whole.y, 1.3334); }
// `piece`: its middle and rank. `more`: how much larger the rest become, 0.5 keeps the whole area and less than that lets go what hid behind others.
vec3 thinned(vec3 v, vec4 piece, float d, float more, float tuck) {
	if (whole.x <= 0.0 || piece.w <= 0.0) { return v; }   // bark and bodies have no rank
	float f = share_at(d), t = max(f - 1.0, 0.0) / (FADE * f), area = (1.0 - FADE) * f + FADE * f / 3.0 * (1.0 - t * t * t), grow = pow(area, -more), size = clamp((f - piece.w) / (FADE * f), 0.0, 1.0);
	vec3 c = piece.xyz; float out_ = length(c.xz); c.xz *= 1.0 - min(tuck * (grow - 1.0) / max(out_, 0.01), 0.5);   // larger leaves reach out further, so they sit further in
	return c + (v - piece.xyz) * size * grow;
}
