shader_type spatial;
render_mode cull_back, specular_disabled;
// Islands of cloud, the heaps round their flanks (`heap`) and the flakes of manna that lie on them (`flake`). The islands keep the shape of their mesh to the
// centimetre, so that feet and buildings stand right: there the billows are only in the light. A heap is a ball, drawn out into lumps.
#include "res://shaders/loft.gdshaderinc"
uniform int kind = 0;   // 0 island, 1 heap, 2 manna
uniform vec3 manna : source_color = vec3(1.0, 0.8, 0.55);
varying vec3 at; varying vec3 up; varying flat float mine;
varying float in_;   // island: 0 at the rim to 1 from 6 m inside. Manna: 0 in the middle to 1 at the heap's edge
void vertex() {
	mine = 0.0; in_ = COLOR.r;
	if (kind == 1) { vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float k = lump(p * 0.075) - 0.5, l = lump(p * 0.19 + 0.3) - 0.5; VERTEX *= 1.0 + clamp(k * 1.1 + l * 0.5, -0.25, 0.2); }
	if (kind == 2) { mine = INSTANCE_CUSTOM.r; }
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(up), c;
	if (kind == 2) {
		// pale flakes, some warmer and some nearly white. A few catch the light, and that comes and goes slowly
		c = mine > 0.0 ? mix(manna, vec3(1.0, 0.94, 0.80), 0.3 + 0.7 * mine) : mix(manna, vec3(0.99, 0.86, 0.64), textureLod(noise_t, at.xz * 0.19, 0.0).g) * 0.9;
		// the heap thins out into the cloud, ragged, with no line round it: at its edge it is painted and lit just as the island there
		float out_ = mine > 0.0 ? 0.0 : smoothstep(0.55, 0.95, in_ + (textureLod(noise_t, at.xz * 0.16, 0.0).r - 0.5) * 0.8);
		if (mine == 0.0) { n = billow(at, billow(at, n, 9.0, 0.28), 0.9, 0.45 * (1.0 - out_)); }
		float glint = step(0.86, fract(mine * 7.13)) * (0.5 + 0.5 * sin(TIME * 0.9 + mine * 60.0));
		c = mix(c * mix(vec3(1.0), vec3(0.42, 0.45, 0.62), dark), nightly(hollows(tone(at, n), at, 1.0)), out_);
		ALBEDO = c * mix(0.72, 0.64, out_); EMISSION = c * (mix(0.06, mix(0.10, 0.03, dark), out_) + glint * step(0.001, mine) * 0.5 * (1.0 - 0.7 * dark));
	} else {
		float under = floor_y - at.y, flat_ = kind == 0 ? smoothstep(0.75, 0.97, n.y) * step(under, 2.0) : 0.0;
		n = billow(at, n, mix(5.0, 9.0, flat_), mix(kind == 1 ? 0.3 : 0.8, 0.28, flat_)); if (kind == 0) { n = billow(at, n, 3.2, mix(0.3, 0.0, flat_)); }
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), smoothstep(20.0, 34.0, under)));
		c = tone(at, n);
		// a bright lip along the rim and a lilac hollow behind it: the edge one leaps from must be seen
		if (kind == 0 && under < 3.0) { c = mix(c, vec3(0.74, 0.68, 0.87), smoothstep(0.20, 0.40, in_) * smoothstep(0.80, 0.45, in_) * 0.6); c = mix(c, vec3(1.0, 0.95, 0.86), smoothstep(0.24, 0.06, in_)); }
		// soft light shining through at the rim of a heap: no ball, but a billow
		if (kind == 1) { float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW)); c = mix(c, vec3(0.88, 0.85, 0.93), rim * rim * 0.55 * smoothstep(34.0, 12.0, under)); }
		c = hollows(c, at, flat_);
		c = nightly(c); ALBEDO = c * (0.72 - 0.08 * flat_); EMISSION = c * mix(0.10, 0.03, dark);
	}
	ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
// Light goes a long way round a cloud: no hard line between its day side and its night side.
void light() {
	float k = clamp((dot(NORMAL, LIGHT) + 0.55) / 1.55, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(1.0, ATTENUATION, 0.75) * k * k * 0.17;
}
