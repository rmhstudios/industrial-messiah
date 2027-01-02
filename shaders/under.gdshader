shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The surface as who dives sees it. Straight above stands a round window with the whole sky in it, bent together as water bends light. Outside of that the surface
// is a mirror, and all there is to mirror is the dusk of the lake. The strokes that drift along it are those of river.gdshader. Only drawn while the eye is below, see Depths.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform sampler2D flow_t : filter_linear, repeat_disable; global uniform float storm;
uniform vec3 zenith; uniform vec3 horizon; uniform vec3 sun; uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); uniform vec3 dusk;   // light as the picture has it, not as a colour is written. dusk: of the haze down here
uniform float rain = 0.0;
#include "res://shaders/pool.gdshaderinc"
#include "res://shaders/land.gdshaderinc"
#include "res://shaders/current.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz, hill = vec2(0.0); vec3 v = wp - CAMERA_POSITION_WORLD; float dist = length(v); v /= max(dist, 1e-3); vec4 w = vec4(0.0); if (dist < 24.0) { w = pool(p); hill = pool_slope(p); p -= w.zw; }
	vec2 f = textureLod(flow_t, on_land(p), 0.0).rg * 2.0 - 1.0; float n = texture(noise_t, p * 0.006).r, run = length(f), speed = 0.5 + 1.6 * run; vec2 d = run > 0.02 ? f / run : vec2(0.83, 0.56); float w16 = atan(d.y, d.x) / 0.3926991, w0 = floor(w16), turn = smoothstep(0.25, 0.75, w16 - w0); float odd = mod(w0, 2.0); vec2 dir = vec2(w0 + odd, w0 + 1.0 - odd); turn = mix(turn, 1.0 - turn, odd);
	float t = TIME * 0.22 + n * 0.7, a = fract(t), b = fract(t + 0.5), k = abs(a * 2.0 - 1.0); vec4 s = mix(strokes(p, dir, turn, a / 0.22 * speed, floor(t) * 0.53, 3.1), strokes(p, dir, turn, b / 0.22 * speed, floor(t + 0.5) * 0.53 + 0.4, 3.1), k);
	float drops = rain > 0.0 && dist < 20.0 ? (ring(p, 0.55, TIME * 1.7) + ring(p + 7.3, 0.83, TIME * 1.4 + 0.4)) * rain * smoothstep(20.0, 8.0, dist) : 0.0;
	// it rises and falls in slow broad waves, and the strokes ruffle it: so the rim of the window is never a circle
	vec2 lean = (s.rg - 0.5) * 0.55 * (1.0 + storm) + (texture(noise_t, p * 0.045 + TIME * vec2(0.010, 0.007)).rg - 0.5) * 0.65 - hill * 2.0; vec3 up = normalize(vec3(lean.x, 1.0, lean.y));
	float c = max(dot(v, up), 0.0), out2 = 1.0 - 1.769 * (1.0 - c * c); vec3 r = normalize(v * 1.33 + up * (sqrt(max(out2, 0.0)) - 1.33 * c) + vec3(0.0, 1e-4, 0.0)); float open = smoothstep(0.0, 0.16, out2);
	float s_ = max(dot(r, sun_dir), 0.0); vec3 sky = mix(horizon, zenith, smoothstep(0.05, 0.85, r.y)) + sun * (smoothstep(0.985, 0.992, s_) * 2.2 + pow(s_, 24.0) * 0.5);
	float light = smoothstep(0.55, 0.62, s.r), dark = smoothstep(0.50, 0.42, s.b); sky *= 1.0 - 0.16 * dark + 0.16 * light; float steep = smoothstep(0.02, 0.30, v.y); vec3 mirror = dusk * mix(1.0, 0.62 - 0.16 * dark, steep) + horizon * light * 0.10 * steep;   // far off it mirrors nothing but the haze and goes over into it
	float rim = smoothstep(0.0, 0.05, out2) * smoothstep(0.26, 0.08, out2); vec3 col = mix(mirror, sky, open) + horizon * (rim * 0.14 + drops * 0.25 + stir(w.g, s.g, hill) * 0.30);
	ALBEDO = col; ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // upwards: so the rays take it for a lit, level thing. Rough 1.0 keeps the pen off, as on grass
}
