// The clouds Jacob's ladder leads to, as a picture book paints them: what the islands, their heaps and the sea below share, so that where one goes over into
// another nothing shows. All of it goes by the place in the world, so a heap has no seam against the island it stands on. See features/clouds.gd.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; global uniform float dark; global uniform vec4 haze : source_color;
uniform float floor_y = 160.0;
// Two looks at the noise, both askew through the height: on a level as on a wall neither runs into stripes.
float lump(vec3 p) { return (textureLod(noise_t, p.xz + p.y * vec2(0.71, 0.43), 0.0).r + textureLod(noise_t, p.zx * 0.83 + p.y * vec2(-0.37, 0.79) + 0.37, 0.0).r) * 0.5; }
// A normal pushed about by round billows about `size` metres across: they are only in the light, the thing keeps its shape.
vec3 billow(vec3 p, vec3 n, float size, float much) {
	float f = 0.16 / size; const float e = 0.012; float a = lump(p * f);
	vec3 g = vec3(lump(p * f + vec3(e, 0.0, 0.0)), lump(p * f + vec3(0.0, e, 0.0)), lump(p * f + vec3(0.0, 0.0, e))) - a;
	return normalize(n - (g - n * dot(g, n)) * (much / e * 0.22));
}
// By night it all goes blue and quiet: a cloud has no light of its own, and this much white would outshine the sky.
vec3 nightly(vec3 c) { return c * mix(vec3(1.0), vec3(0.34, 0.41, 0.68), dark); }
// Warm white on top with cream and lilac lying in it, blue-lilac down the flanks, and at last the white of the sea below.
vec3 tone(vec3 p, vec3 n) {
	float under = floor_y - p.y, a = textureLod(noise_t, p.xz * 0.011, 0.0).r, b = textureLod(noise_t, p.xz * 0.027 + 0.43, 0.0).g;
	vec3 c = mix(vec3(0.60, 0.56, 0.80), vec3(0.90, 0.875, 0.85), smoothstep(-0.25, 0.85, n.y));
	c = mix(c, vec3(0.92, 0.77, 0.62), smoothstep(0.48, 0.74, a) * 0.45); c = mix(c, vec3(0.66, 0.60, 0.86), smoothstep(0.54, 0.30, b) * 0.3);
	c = mix(c, vec3(0.42, 0.45, 0.74), smoothstep(3.0, 20.0, under) * (0.75 - 0.35 * max(n.y, 0.0)));
	return mix(c, mix(vec3(0.60, 0.60, 0.84), vec3(0.86, 0.83, 0.87), smoothstep(38.0, 29.0, under)), smoothstep(21.0, 33.0, under));
}
// On top, soft hollows and warm patches: what tells one how far things are on so much white. `flat_`: how level it is there, 0 to 1.
vec3 hollows(vec3 c, vec3 p, float flat_) {
	c = mix(c, vec3(0.70, 0.64, 0.84), flat_ * smoothstep(0.55, 0.40, lump(p * 0.014)) * 0.65);
	return mix(c, vec3(0.95, 0.84, 0.70), flat_ * smoothstep(0.50, 0.70, lump(p * 0.02 + 0.3)) * 0.4);
}
