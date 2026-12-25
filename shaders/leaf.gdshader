shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Leaves, grass and petals. Flat tones, light that shines through, wind in slow waves. A crown is lit as one soft ball and grass
// as the ground it stands on, so a thousand leaves read as one shape.
uniform vec4 tint : source_color = vec4(0.1, 0.2, 0.08, 1.0); uniform vec4 tint2 : source_color = vec4(0.2, 0.3, 0.1, 1.0); uniform float through = 0.6; uniform float sway = 1.0; uniform float rough = 0.7;
uniform float glow_power = 0.0; uniform vec4 glow : source_color = vec4(0.0); uniform float metallic = 0.0;
uniform int form = 0;          // 0 as it is, 1 grass, 2 crown, 3 flower: every plant picks its own colour
uniform float heart = 3.0;     // height of the middle of a crown
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; global uniform float storm; global uniform float rays;
varying vec3 wp; varying float pick; varying float own; varying float high; varying vec3 soft;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; pick = fract(sin(dot(floor(VERTEX * 3.0) + MODEL_MATRIX[3].xyz, vec3(12.99, 78.23, 37.7))) * 43758.5); own = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 43758.5); float h = max(VERTEX.y, 0.0), g = texture(noise_t, wp.xz * 0.006 - TIME * vec2(0.030, 0.012)).r; high = h;
	soft = mat3(VIEW_MATRIX) * normalize(form == 1 ? vec3(0.0, 1.0, 0.0) : mat3(MODEL_MATRIX) * (vec3(VERTEX.x, (VERTEX.y - heart) * 0.8 + 0.6, VERTEX.z)));
	VERTEX.xz += (vec2(sin(TIME * 1.3 + wp.x * 0.3 + h), cos(TIME * 1.1 + wp.z * 0.3)) * 0.5 + (g - 0.3) * 1.6) * sway * (0.4 + storm * 2.0) * min(h * h * 0.10, 0.30);
}
void fragment() {
	float n = texture(noise_t, wp.xz * 0.02).g; vec3 c = mix(tint.rgb, tint2.rgb, clamp(form == 1 ? high * 1.1 + (n - 0.5) * 0.8 : pick * 0.45 + n * 0.6, 0.0, 1.0));
	if (form == 3) { c = own < 0.42 ? tint.rgb : own < 0.62 ? vec3(1.0, 0.76, 0.24) : own < 0.80 ? vec3(0.62, 0.42, 1.0) : vec3(0.34, 0.62, 1.0); c = mix(c, tint2.rgb, pick * 0.25); }
	if (form == 2) { float up = smoothstep(-0.55, 0.60, (high - heart) / (heart * 0.75)); c *= mix(vec3(0.42, 0.50, 0.86), vec3(1.10, 1.05, 0.92), up); c *= mix(vec3(1.0), mix(vec3(0.78, 0.90, 0.84), vec3(0.74, 1.12, 1.30), smoothstep(0.0, 0.18, c.r - c.g * 0.55)), rays); }   // cool below, warm on top. Traced light is sun alone here and misses the blue of the sky
	if (form == 1) { c *= mix(vec3(0.50, 0.66, 0.80), vec3(1.0), smoothstep(0.0, 0.45, high)); }
	ALBEDO = c * mix(1.0, COLOR.r, form == 1 ? 0.2 : 0.55); SPECULAR = 0.2; METALLIC = metallic; BACKLIGHT = c * through; EMISSION = glow.rgb * glow_power;
	ROUGHNESS = rough;   // 0.97 and 1.0 tell the ink what this is
	if (form == 1 || form == 2) { NORMAL = normalize(soft); } else if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
