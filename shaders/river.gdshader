shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Still, dark water that carries the sky. Where the land is used up it runs red.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform vec4 waste[8]; uniform int waste_n = 0; global uniform vec4 haze : source_color; global uniform float storm;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz; float dist = length(CAMERA_POSITION_WORLD - wp), n = texture(noise_t, p * 0.006).r, red = 0.0; for (int i = 0; i < waste_n; i++) { red = max(red, smoothstep(1.4, -0.6, (distance(p, waste[i].xy) - waste[i].z) / waste[i].w + (n - 0.5) * 4.0)); }
	vec2 a = texture(noise_t, p * 0.045 + TIME * vec2(0.006, 0.010)).rg - 0.5, b = texture(noise_t, p * 0.19 - TIME * vec2(0.013, 0.004)).gb - 0.5; vec2 s = (a * 0.10 + b * 0.05) * (1.0 + storm * 3.0) / (1.0 + dist * 0.012);
	float foam = smoothstep(0.60, 0.66, texture(noise_t, p * vec2(0.10, 0.045) + TIME * vec2(0.004, 0.010)).r); vec3 wc = mix(mix(vec3(0.16, 0.62, 0.70), vec3(0.42, 0.86, 0.82), n), vec3(0.95, 1.0, 0.98), foam * 0.55); ALBEDO = mix(wc, vec3(0.86, 0.22, 0.30), red); ROUGHNESS = 0.12; SPECULAR = 0.6; METALLIC = 0.0; EMISSION = haze.rgb * (1.0 - exp(-max(dist - 60.0, 0.0) * 0.0012)) * 0.6 + vec3(0.05, 0.0, 0.0) * red; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(s.x, 1.0, s.y)), 0.0)).xyz);
}
