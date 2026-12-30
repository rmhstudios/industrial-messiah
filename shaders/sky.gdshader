shader_type sky;
render_mode use_quarter_res_pass;
uniform vec3 zenith : source_color = vec3(0.36, 0.42, 0.48);
uniform vec3 horizon : source_color = vec3(0.80, 0.66, 0.50);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform float wrath = 0.0;    // the sky bleeds while a raid is on
uniform vec4 omen : source_color = vec4(0.0);   // a plague announces itself and stays in the sky: its colour, and how much of it
uniform float glare = 0.0;    // how white hot the sky looks. Only to the eye: the light it gives stays the same
uniform float rain = 0.0;     // heavy cloud from side to side, no sun and no stars
uniform float lens = 0.70;    // tangent of half the angle the eye sees at rest, for the size of the dabs
uniform float flash = 0.0;    // far lightning behind it
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
global uniform float storm;
#include "res://shaders/strokes.gdshaderinc"
float h3(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
vec3 moon(vec3 d, vec3 c, float r, vec3 col, float s) {
	float a = dot(d, c); if (a < cos(r * 1.4)) { return vec3(0.0); } vec3 x = normalize(cross(c, vec3(0.0, 1.0, 0.0))), y = cross(x, c); vec2 q = vec2(dot(d, x), dot(d, y)) / sin(r); float l = dot(q, q); if (l > 1.0) { return vec3(0.0); }
	vec3 n = vec3(q, sqrt(1.0 - l)); float lit = smoothstep(-0.1, 0.7, dot(n, normalize(vec3(-0.6, 0.35, 0.55)))); float cr = texture(noise_t, q * 0.18 + s).r * 0.5 + texture(noise_t, q * 0.6 + s).b * 0.5; return col * (0.06 + lit * (0.55 + cr * 0.6)) * smoothstep(1.0, 0.94, l);
}
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0); float s = max(dot(d, sun_dir), 0.0);
	float haze = exp(-y * mix(5.0, 2.2, dusk)); vec3 c = mix(zenith, horizon, haze);
	c += sun_tint * (pow(s, 6.0) * 0.16 + pow(s, 48.0) * 0.30) * (1.0 - night) * (0.6 + haze * 0.6); c = mix(c, horizon * vec3(1.05, 0.84, 0.76), dusk * exp(-y * 7.0) * 0.6 * (0.4 + 0.6 * pow(s, 2.0)));
	vec2 u = d.xz / (0.18 + y); float cl = texture(noise_t, u * vec2(0.035, 0.10) + TIME * 0.0006).r * 0.65 + texture(noise_t, u * vec2(0.09, 0.30)).g * 0.35; c = mix(c, c * 1.16 + sun_tint * 0.05, smoothstep(0.48, 0.85, cl) * (1.0 - haze) * 0.55 * (1.0 - night));
	if (!AT_CUBEMAP_PASS) {
		// clouds from a picture book: round heaps in three flat tones, with a line drawn round them
		vec2 w = vec2(atan(d.z, d.x) * 0.3183, d.y); vec2 q0 = vec2(w.x + TIME * 0.0005, w.y * 1.9); float big = texture(noise_t, q0).r, heap = texture(noise_t, q0 * 3.0 + 0.2).r, lace = texture(noise_t, q0 * 8.0).g; float cv = big * 0.62 + heap * 0.28 + lace * 0.10 - 0.03 - smoothstep(0.35, 0.80, d.y) * 0.20 - smoothstep(0.10, 0.0, d.y) * 0.12;
		float under = texture(noise_t, q0 + vec2(0.010, -0.035)).r * 0.62 + heap * 0.28 + lace * 0.10, body = smoothstep(0.500, 0.512, cv), line = smoothstep(0.484, 0.490, cv) * (1.0 - body); vec3 top = mix(vec3(1.0, 0.985, 0.97), vec3(1.0, 0.86, 0.74), dusk) * 1.25, low = mix(vec3(0.80, 0.76, 0.96), vec3(0.90, 0.58, 0.68), dusk); vec3 cc = mix(low, top, smoothstep(-0.02, 0.03, cv - under + 0.02)); float cw = (1.0 - night * 0.8) * (1.0 - storm) * (1.0 - rain) * (1.0 - wrath);
		c = mix(c, cc, body * cw * 0.85); c = mix(c, mix(vec3(0.62, 0.66, 0.92), vec3(0.80, 0.52, 0.66), dusk), line * cw * 0.55);
		// the sun as a child draws it: a round face of gold and fat rays that turn slowly
		vec3 X = normalize(cross(sun_dir, vec3(0.0, 1.0, 0.0))), Y = cross(X, sun_dir); vec2 k = vec2(dot(d, X), dot(d, Y)); float r = length(k) / 0.095, a = fract(atan(k.y, k.x) * 0.159155 + 0.5 + TIME * 0.002); float up = step(0.0, dot(d, sun_dir)) * (1.0 - storm) * (1.0 - rain) * (1.0 - night) * (1.0 - wrath);
		r += (texture(noise_t, k * 2.0).r - 0.5) * 0.10; float ra = abs(fract(a * 14.0) - 0.5), odd = step(0.5, fract(floor(a * 14.0) * 0.5)), len = 1.10 + 0.55 * odd + 0.15, tip = clamp((r - 0.80) / (len - 0.80), 0.0, 1.0); float ray = step(0.80, r) * step(r, len) * smoothstep(0.02, 0.0, ra * r - 0.27 * (1.0 - tip) * r - 0.02);
		c = mix(c, vec3(1.0, 0.70, 0.34) * 1.35, ray * up); c = mix(c, vec3(1.0, 0.56, 0.34), smoothstep(0.70, 0.67, r) * up); c = mix(c, vec3(1.0, 0.86, 0.42) * 1.9, smoothstep(0.60, 0.57, r) * up);
		if (night > 0.01) { vec3 q = d * 640.0; vec3 id = floor(q); float r = h3(id); float st = smoothstep(0.9975, 1.0, r) * 1.6 * (0.35 + 0.65 * fract(r * 7919.0)) * smoothstep(0.75, 0.05, length(fract(q) - 0.5)) * (0.6 + 0.4 * sin(TIME * 2.0 + r * 900.0)); float band = exp(-pow(dot(d, normalize(vec3(0.55, 0.35, -0.75))) * 3.2, 2.0)); c += (vec3(0.85, 0.92, 1.0) * st * 3.0 + vec3(0.10, 0.11, 0.16) * band * texture(noise_t, d.xz * 0.7).r * 0.35) * night * (1.0 - haze) * (1.0 - storm) * (1.0 - rain); }
		float mv = mix(0.30, 1.0, night) * (1.0 - storm) * (1.0 - rain); c += (moon(d, normalize(vec3(-0.55, 0.42, -0.72)), 0.075, vec3(0.95, 0.90, 0.82), 0.1) + moon(d, normalize(vec3(-0.30, 0.56, -0.77)), 0.030, vec3(0.80, 0.84, 0.95), 0.6)) * mv;
	}
	if (!AT_CUBEMAP_PASS) { float l = dot(c, vec3(0.25, 0.65, 0.10)); c = mix(c, l * vec3(1.04, 1.0, 0.95), glare * 0.05); c *= 1.0 + glare * 0.35 * (1.0 - storm); }
	float wall = max(smoothstep(0.0, 0.65, storm) * (1.0 - rain), rain); if (wall > 0.0) { vec2 a = vec2(atan(d.z, d.x) * 0.95493, d.y); float roll = texture(noise_t, vec2(a.x - TIME * 0.006, a.y * 0.9 + TIME * 0.002)).r * 0.6 + texture(noise_t, vec2(a.x * 3.0 - TIME * 0.02, a.y * 2.4)).g * 0.4; c = mix(c, horizon * (AT_CUBEMAP_PASS ? 0.85 : (1.0 + glare * 0.35 * (1.0 - storm)) * mix(1.0, 0.62 + roll * 0.62, smoothstep(0.02, 0.30, d.y))), wall * 0.96); } if (d.y < 0.0) { c = mix(c, horizon * (AT_CUBEMAP_PASS ? 0.8 : 1.0 + glare * 0.35 * (1.0 - storm)), min(-d.y * 5.0, 1.0)); }
	if (omen.a > 0.0) {   // broad strokes of one colour, the same to whichever side. As bright as the sky it covers, but for the last darkness
		float br = texture(noise_t, vec2(atan(d.z, d.x) * 0.95493, d.y * 2.6)).r * 0.65 + texture(noise_t, vec2(atan(d.z, d.x) * 2.8648, d.y * 9.0)).g * 0.35, whole = smoothstep(0.85, 1.0, omen.a);
		c = mix(c, omen.rgb * mix((0.78 + 0.44 * smoothstep(0.38, 0.62, br)) * mix(1.15, 0.22, night), 1.0, whole), omen.a * (AT_CUBEMAP_PASS ? mix(0.5, 1.0, whole) : 1.0));
	}
	if (wrath > 0.0) { vec2 a = vec2(atan(d.z, d.x) * 0.95493, d.y); float br = texture(noise_t, a * vec2(1.4, 3.2)).r * 0.6 + texture(noise_t, a * vec2(6.0, 14.0)).g * 0.4; c = mix(c, vec3(0.50, 0.004, 0.012) * (0.55 + 0.75 * smoothstep(0.36, 0.62, br)), wrath * (AT_CUBEMAP_PASS ? 0.5 : 0.97)); }
	if (flash > 0.0) { c += vec3(0.86, 0.84, 1.0) * flash * (0.25 + 0.55 * texture(noise_t, vec2(atan(d.z, d.x) * 0.95493, d.y * 1.6)).r) * (AT_CUBEMAP_PASS ? 0.0 : 1.0); }
	if (strokes > 0.0 && !AT_CUBEMAP_PASS && !AT_QUARTER_RES_PASS) { vec3 rise; c = painted(c, d, dFdx(d), dFdy(d), d, 0.97 * lens / strokes_lens, 0.6, rise); c *= 1.0 + dot(rise, vec3(-0.45, 0.80, 0.25)) * 0.7; }   // on a ball round the viewer, seen from three sides. So it has no seam and no pole
	COLOR = c;
}
