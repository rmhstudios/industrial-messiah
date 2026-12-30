// The strokes that drift along with water that runs, and the rings of rain on it: the same from above, river.gdshader, and from below, under.gdshader. Wants noise_t.
// dir: always the even direction first and then the odd one. If they changed places where the next pair begins, the texture would be read across a leap there, and a dotted line shows.
// long along the stream, narrow across it. The pattern lies in one of sixteen fixed directions and the nearest two blend: turned by the stream itself it would shear, more so the further from the middle of the map
vec4 lay(vec2 p, float dir, float slide, float seed, float fine) { float a = dir * 0.3926991; vec2 d = vec2(cos(a), sin(a)); return texture(noise_t, vec2((dot(p, d) - slide) * 0.058, dot(p, vec2(-d.y, d.x)) * 0.33) * fine + seed + mod(dir, 16.0) * 0.137); }
vec4 strokes(vec2 p, vec2 dir, float turn, float slide, float seed, float fine) { return mix(lay(p, dir.x, slide, seed, fine), lay(p, dir.y, slide, seed, fine), turn); }
// Rings of drops: every square has one at its own moment and in a place that is new each time.
float ring(vec2 p, float side, float t) {
	vec2 q = floor(p / side); vec3 h = fract(vec3(q.xyx) * vec3(0.1031, 0.1030, 0.0973)); h += dot(h, h.yzx + 33.33); float at = fract((h.x + h.y) * h.z) + t, n = floor(at); at -= n; vec3 g = fract((h + n * 0.37).xxy * (h + n * 0.71).yzz * 3.7);
	float d = length(p / side - q - 0.25 - 0.5 * g.xy), r = 0.24 * at; return smoothstep(0.030, 0.012, abs(d - r)) * (1.0 - at) * step(g.z, 0.75);
}
