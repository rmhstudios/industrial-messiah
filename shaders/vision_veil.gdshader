shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The world draws back while a vision is seen: one quad before the camera that paints what is far off with the vision's own sky and lays its dusk over what is near.
// Drawn after everything that is there and before everything that is seen.
uniform sampler2D depth_t : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform vec3 low : source_color = vec3(0.6, 0.4, 0.5); uniform vec3 high : source_color = vec3(0.1, 0.05, 0.2); uniform vec3 cloud : source_color = vec3(0.8, 0.5, 0.6);
uniform vec3 dusk : source_color = vec3(0.1, 0.06, 0.15); uniform float shade = 0.35;   // laid over what is near, and how much of it
uniform vec3 heart = vec3(0.0); uniform vec2 reach = vec2(26.0, 52.0);   // where it is seen from, and from how near to how far off the world fades
uniform vec4 bare = vec4(0.0); uniform float bared = 0.0;   // a place where the ground is darker still: x, z, metres, how much
uniform float amount = 0.0; uniform float power = 1.0; uniform float stars = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = textureLod(depth_t, SCREEN_UV, 0.0).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(d, 1e-6), 1.0); v.xyz /= v.w; vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz, dir = normalize((INV_VIEW_MATRIX * vec4(normalize(v.xyz), 0.0)).xyz);
	float n = texture(noise_t, p.xz * 0.06).r, far = d < 1e-6 ? 1.0 : smoothstep(reach.x, reach.y, length(p.xz - heart.xz) + (n - 0.5) * 9.0 + 0.6 * max(0.0, p.y - heart.y - 6.0)), away = length(p.xz - heart.xz), h = dir.y;
	far = max(far, smoothstep(1.3, 2.1, p.y - heart.y - 0.06 * away + (texture(noise_t, vec2(p.x + p.z, p.y) * 0.21).r - 0.5) * 1.2) * smoothstep(5.0, 8.0, away));   // trees and houses go, whoever kneels beside stays
	vec2 c = dir.xz / (0.22 + max(h, 0.0)); float a = texture(noise_t, c * vec2(0.10, 0.034) + TIME * 0.0022).r * 0.62 + texture(noise_t, c * vec2(0.27, 0.11) - TIME * 0.003).r * 0.38, streak = smoothstep(0.50, 0.66, a) * smoothstep(0.02, 0.22, h) * smoothstep(1.0, 0.45, h);
	vec3 sky = mix(low, high, smoothstep(-0.02, 0.62, h + (a - 0.5) * 0.16)); sky = mix(sky, cloud, streak * 0.75) * mix(0.62, 1.0, smoothstep(-0.30, 0.02, h)); vec2 g = c * 26.0; vec2 o = fract(g) - 0.5; float pick = fract(sin(dot(floor(g), vec2(127.1, 311.7))) * 43758.5); sky += cloud * stars * step(0.982, pick) * smoothstep(0.16, 0.0, length(o)) * smoothstep(0.08, 0.3, h) * (1.0 - streak);
	float ground = bare.z > 0.0 ? bared * (1.0 - smoothstep(0.62, 1.0, length(p.xz - bare.xy) / bare.z + (n - 0.5) * 0.35)) : 0.0, near = clamp(shade + ground, 0.0, 0.94);
	ALBEDO = mix(dusk * (0.75 + 0.5 * n), sky, far) * power; ALPHA = mix(near, 1.0, far) * amount;
}
