shader_type sky;
render_mode use_quarter_res_pass;
uniform vec3 zenith : source_color = vec3(0.36, 0.42, 0.48);
uniform vec3 horizon : source_color = vec3(0.80, 0.66, 0.50);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform float glare = 0.0;    // how white hot the sky looks. Only to the eye: the light it gives stays the same
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
global uniform float storm;
float h3(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
vec3 moon(vec3 d, vec3 c, float r, vec3 col, float s) {
	float a = dot(d, c); if (a < cos(r * 1.4)) { return vec3(0.0); } vec3 x = normalize(cross(c, vec3(0.0, 1.0, 0.0))), y = cross(x, c); vec2 q = vec2(dot(d, x), dot(d, y)) / sin(r); float l = dot(q, q); if (l > 1.0) { return vec3(0.0); }
	vec3 n = vec3(q, sqrt(1.0 - l)); float lit = smoothstep(-0.1, 0.7, dot(n, normalize(vec3(-0.6, 0.35, 0.55)))); float cr = texture(noise_t, q * 0.18 + s).r * 0.5 + texture(noise_t, q * 0.6 + s).b * 0.5; return col * (0.06 + lit * (0.55 + cr * 0.6)) * smoothstep(1.0, 0.94, l);
}
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0); float s = max(dot(d, sun_dir), 0.0);
	float haze = exp(-y * mix(5.0, 2.2, dusk)); vec3 c = mix(zenith, horizon, haze);
	c += sun_tint * (pow(s, 6.0) * 0.16 + pow(s, 48.0) * 0.30) * (1.0 - night) * (0.6 + haze * 0.6); c = mix(c, horizon * vec3(1.05, 0.72, 0.50), dusk * exp(-y * 7.0) * 0.6 * (0.4 + 0.6 * pow(s, 2.0)));
	vec2 u = d.xz / (0.18 + y); float cl = texture(noise_t, u * vec2(0.035, 0.10) + TIME * 0.0006).r * 0.65 + texture(noise_t, u * vec2(0.09, 0.30)).g * 0.35; c = mix(c, c * 1.16 + sun_tint * 0.05, smoothstep(0.48, 0.85, cl) * (1.0 - haze) * 0.55 * (1.0 - night));
	if (!AT_CUBEMAP_PASS) {
		c += sun_tint * smoothstep(0.99972, 0.99982, s) * 18.0 * (1.0 - storm) * (1.0 - night) + sun_tint * pow(s, 900.0) * 1.6;
		if (night > 0.01) { vec3 q = d * 640.0; vec3 id = floor(q); float r = h3(id); float st = smoothstep(0.9975, 1.0, r) * 1.6 * (0.35 + 0.65 * fract(r * 7919.0)) * smoothstep(0.75, 0.05, length(fract(q) - 0.5)) * (0.6 + 0.4 * sin(TIME * 2.0 + r * 900.0)); float band = exp(-pow(dot(d, normalize(vec3(0.55, 0.35, -0.75))) * 3.2, 2.0)); c += (vec3(0.85, 0.92, 1.0) * st * 3.0 + vec3(0.10, 0.11, 0.16) * band * texture(noise_t, d.xz * 0.7).r * 0.35) * night * (1.0 - haze) * (1.0 - storm); }
		float mv = mix(0.30, 1.0, night) * (1.0 - storm); c += (moon(d, normalize(vec3(-0.55, 0.42, -0.72)), 0.075, vec3(0.95, 0.90, 0.82), 0.1) + moon(d, normalize(vec3(-0.30, 0.56, -0.77)), 0.030, vec3(0.80, 0.84, 0.95), 0.6)) * mv;
	}
	if (!AT_CUBEMAP_PASS) { float l = dot(c, vec3(0.25, 0.65, 0.10)); c = mix(c, l * vec3(1.04, 1.0, 0.95), glare * 0.55); c = mix(c, horizon * vec3(0.92, 0.95, 1.0), glare * 0.42) * (1.0 + glare * 1.35 * (1.0 - storm)); }
	float wall = smoothstep(0.0, 0.65, storm); if (wall > 0.0) { vec2 a = vec2(atan(d.z, d.x) * 0.95493, d.y); float roll = texture(noise_t, vec2(a.x - TIME * 0.006, a.y * 0.9 + TIME * 0.002)).r * 0.6 + texture(noise_t, vec2(a.x * 3.0 - TIME * 0.02, a.y * 2.4)).g * 0.4; c = mix(c, horizon * (AT_CUBEMAP_PASS ? 0.85 : (1.0 + glare * 1.35 * (1.0 - storm)) * mix(1.0, 0.62 + roll * 0.62, smoothstep(0.02, 0.30, d.y))), wall * 0.96); } if (d.y < 0.0) { c = mix(c, horizon * (AT_CUBEMAP_PASS ? 0.8 : 1.0 + glare * 1.35 * (1.0 - storm)), min(-d.y * 5.0, 1.0)); }
	COLOR = c;
}
