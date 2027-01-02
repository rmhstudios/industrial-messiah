shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Daniel 5:5: the plaister of a wall over against a candlestick, a smooth sheet of light for the letters to stand on. Its rim is ragged and burns a little.
uniform vec3 tone : source_color = vec3(0.15, 0.07, 0.09); uniform vec3 warm : source_color = vec3(0.60, 0.30, 0.16);
uniform vec2 metres = vec2(10.0, 4.4); uniform vec2 candle = vec2(0.5, 0.5); uniform float show = 1.0; uniform float fade = 1.0; uniform float power = 1.0; uniform float dim = 1.0;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = (UV - 0.5) * metres; vec2 e = metres * 0.5 - abs(p); float n = texture(noise_t, p * 0.13).r * 0.6 + texture(noise_t, p * 0.41).r * 0.4, in_ = min(e.x, e.y) - 0.15 - n * 0.75 - (1.0 - show) * metres.x * 0.5; float rim = smoothstep(0.14, 0.0, abs(in_ - 0.05));
	float l = exp(-dot((UV - candle) * metres, (UV - candle) * metres) * 0.10) * (0.94 + 0.06 * sin(TIME * 7.0) * sin(TIME * 3.1)), paint = 0.86 + 0.28 * (texture(noise_t, p * vec2(0.22, 0.06) + 0.3).r - 0.5);
	ALBEDO = (mix(tone, warm, 0.12 + 0.72 * l) * paint + vec3(1.0, 0.62, 0.28) * rim * 0.8) * power * dim; ALPHA = smoothstep(0.0, 0.10, in_) * 0.95 * fade;
}
