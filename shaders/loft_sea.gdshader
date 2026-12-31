shader_type spatial;
render_mode cull_back, specular_disabled;
// The sea of cloud under the islands, out to where it goes over into the sky: nobody sees that there is no land down there. Slow mounds drift over it.
// Far out it lets the sky through more and more, so there is no line between them.
#include "res://shaders/loft.gdshaderinc"
uniform sampler2D depth_t : hint_depth_texture, filter_nearest;
varying vec3 at;
float swell(vec2 p) {
	p += TIME * vec2(1.1, 0.5);
	return smoothstep(0.34, 0.72, textureLod(noise_t, p * 0.0031, 0.0).r) * 7.0 + smoothstep(0.30, 0.75, textureLod(noise_t, p * 0.011 + 0.31, 0.0).g) * 3.2;
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float h = swell(at.xz); VERTEX.y += h; at.y += h; }
void fragment() {
	const float e = 2.5; float h = swell(at.xz);
	vec3 n = normalize(vec3(h - swell(at.xz + vec2(e, 0.0)), e, h - swell(at.xz + vec2(0.0, e))));
	float far = distance(at.xz, CAMERA_POSITION_WORLD.xz);
	n = billow(at, n, 13.0, 0.4 * smoothstep(600.0, 100.0, far));
	vec3 c = mix(vec3(0.60, 0.60, 0.84), vec3(0.89, 0.855, 0.875), smoothstep(1.5, 8.5, h));
	c = mix(c, vec3(0.92, 0.80, 0.70), smoothstep(0.55, 0.74, textureLod(noise_t, (at.xz + TIME * 2.0) * 0.0019 + 0.7, 0.0).r) * 0.5);
	c = nightly(c); ALBEDO = c * 0.74; EMISSION = c * mix(0.10, 0.03, dark) + haze.rgb * 0.12 * smoothstep(200.0, 900.0, far); ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); // where something of the far garden stands behind, the sea stays whole: else it would show against the sky
	ALPHA = textureLod(depth_t, SCREEN_UV, 0.0).r > 0.0 ? 1.0 : 1.0 - smoothstep(420.0, 1500.0, far);
}
void light() {
	float k = clamp((dot(NORMAL, LIGHT) + 0.55) / 1.55, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(1.0, ATTENUATION, 0.75) * k * k * 0.17;
}
