// How large the land is, here and in native/src/terrain.rs (HALF, INNER) and scripts/data.gd (WORLD, SQUARE).
const float LAND = 4096.0;     // metres from rim to rim
const float SQUARE = 2048.0;   // the settled square in its middle, where land lives and withers and manna lies
// Where that is on the pictures that cover all of it, and on those of the settled square.
vec2 on_land(vec2 p) { return p / LAND + 0.5; }
vec2 on_square(vec2 p) { return p / SQUARE + 0.5; }
// What is left of the garden: beyond the settled square all of it, 64 m further on. The same as `sample` in native/src/garden.rs.
float alive(sampler2D life, vec2 p) { return mix(textureLod(life, on_square(p), 0.0).r, 1.0, clamp((max(abs(p.x), abs(p.y)) - SQUARE * 0.5) / 64.0, 0.0, 1.0)); }
// The height of the land from its samples every 2 m, as exact as the mesh.
float height_of(sampler2D tops_, vec2 p) {
	vec2 q = clamp((p + LAND * 0.5) * 0.5, vec2(0.0), vec2(LAND * 0.5 - 0.01)); ivec2 i = ivec2(q); vec2 f = q - vec2(i);
	return mix(mix(texelFetch(tops_, i, 0).r, texelFetch(tops_, i + ivec2(1, 0), 0).r, f.x), mix(texelFetch(tops_, i + ivec2(0, 1), 0).r, texelFetch(tops_, i + ivec2(1, 1), 0).r, f.x), f.y);
}
