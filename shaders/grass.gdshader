shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Grass the graphics card plants by itself. The processor only lays out squares with one tuft per cell, the same square everywhere. Where a tuft
// stands within its cell, how tall it is, which way it faces and whether it grows at all is decided here, from the land, what is left of the garden
// and what stands on it. Looks like the grass of leaf.gdshader, which is still used for everything else that is green.
uniform vec4 tint : source_color = vec4(0.1, 0.2, 0.08, 1.0); uniform vec4 tint2 : source_color = vec4(0.2, 0.3, 0.1, 1.0); uniform float through = 0.35;
uniform highp sampler2D tall_t : filter_nearest, repeat_disable;   // metres, every 2 m
uniform sampler2D room_t : filter_nearest, repeat_disable, hint_default_black;   // for every tile of 2 m: 0 nothing may grow, less where many have walked. NativeGarden.room
uniform sampler2D life_t : filter_linear, repeat_disable, hint_default_white; uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float level = -999.0;   // of the water
uniform float thin = 1.0;       // share of the tufts that are there
global uniform float storm; global uniform vec3 middle;   // of the thick grass: your eyes, or you when you are seen from behind
instance uniform vec4 span = vec4(0.0, 0.0, 9000.0, 9999.0);   // metres: grows in between the first two, shrinks away between the last two
instance uniform vec2 cell = vec2(1.0, 0.62);                  // side of a cell, size of a tuft
uniform vec4 push[12]; uniform int push_n = 0;   // who wades through: x, y, z, reach
varying float high; varying float pale;
#include "res://shaders/season.gdshaderinc"
varying flat float dusted;
uvec3 dice(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
float tall(vec2 p) {
	vec2 q = clamp((p + 1024.0) * 0.5, vec2(0.0), vec2(1023.99)); ivec2 i = ivec2(q); vec2 f = q - vec2(i);
	return mix(mix(texelFetch(tall_t, i, 0).r, texelFetch(tall_t, i + ivec2(1, 0), 0).r, f.x), mix(texelFetch(tall_t, i + ivec2(0, 1), 0).r, texelFetch(tall_t, i + ivec2(1, 1), 0).r, f.x), f.y);
}
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz, v = VERTEX - mid; uvec3 key = uvec3(ivec3(ivec2(round(mid.xz * 16.0)) + 65536, int(cell.x * 100.0))); vec3 a = vec3(dice(key) >> 8u) / 16777215.0, b = vec3(dice(key + 7919u) >> 8u) / 16777215.0;
	vec2 at = mid.xz + (a.xy - 0.5) * cell.x; float far = distance(at, middle.xz), size = (span.y > 0.0 ? smoothstep(span.x, span.y, far) : 1.0) * (1.0 - smoothstep(span.z, span.w, far));
	float winter = year_at(at.x).w; dusted = step(0.5, fract(b.x * 11.0));
	float room = a.z < thin * (1.0 - 0.45 * winter) && max(abs(at.x), abs(at.y)) < 960.0 ? textureLod(room_t, at / 2048.0 + 0.5, 0.0).r : 0.0, grown = room * smoothstep(0.0, 0.22, textureLod(life_t, at / 2048.0 + 0.5, 0.0).r - 0.30 - 0.45 * b.x);
	high = v.y; pale = 0.0; vec3 root = vec3(at.x, mid.y, at.y);
	if (grown * step(0.001, size) < 0.12) { VERTEX = root; } else {
		root.y = tall(at) - 0.03; vec2 q = at * vec2(1.7) + vec2(40.0, 0.0); float bed = clamp(0.75 + 0.35 * (sin(q.x * 0.11) * sin(q.y * 0.13 + 1.0) + sin(q.x * 0.031 + q.y * 0.027)), 0.55, 1.15), s = (0.62 + 0.42 * b.y) * grown * bed * cell.y * (1.0 - 0.35 * winter);
		if (root.y < level + 0.15) { s = 0.0; }
		float t = b.z * 6.2832, h = max(v.y, 0.0), g = textureLod(noise_t, at * 0.006 - TIME * vec2(0.030, 0.012), 0.0).r; pale = (textureLod(noise_t, at * 0.02, 0.0).g - 0.5) * 0.8;
		v = vec3(v.x * cos(t) + v.z * sin(t), v.y * (0.8 + 0.4 * fract(a.x * 7.0 + b.x * 5.0)), v.z * cos(t) - v.x * sin(t));
		v.xz += (vec2(sin(TIME * 1.3 + at.x * 0.3 + h), cos(TIME * 1.1 + at.y * 0.3)) * 0.5 + (g - 0.3) * 1.6) * (0.4 + storm * 2.0) * min(h * h * 0.10, 0.30);
		for (int i = 0; i < push_n; i++) { vec3 d = root - push[i].xyz; float k = smoothstep(push[i].w, push[i].w * 0.35, length(d.xz)) * smoothstep(2.5, 0.8, abs(d.y)); v.xz += normalize(d.xz + 1e-3) * k * h * 0.9; v.y *= 1.0 - 0.6 * k; }   // it bends away from whoever walks here
		VERTEX = root + v * s * size;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec3 c = mix(tint.rgb, tint2.rgb, clamp(high * 1.1 + pale, 0.0, 1.0)) * mix(vec3(0.50, 0.66, 0.80), vec3(1.0), smoothstep(0.0, 0.45, high));
	vec4 year = year_at(0.0); if (seasonal(year)) { c = green_year(c, year, high, pale + 0.5); c = mix(c, SNOW, year.w * dusted * smoothstep(0.2, 0.5, high)); }   // the grass grows nowhere near the caverns
	ALBEDO = c * mix(1.0, COLOR.r, 0.2); SPECULAR = 0.2; ROUGHNESS = 1.0; BACKLIGHT = c * through;   // rough 1.0 tells the ink what this is
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);   // lit as the ground it stands on
}
