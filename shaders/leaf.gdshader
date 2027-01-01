shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Leaves, grass and petals. Flat tones, light that shines through, wind in slow waves. A crown is lit as one soft ball and grass
// as the ground it stands on, so a thousand leaves read as one shape.
uniform vec4 tint : source_color = vec4(0.1, 0.2, 0.08, 1.0); uniform vec4 tint2 : source_color = vec4(0.2, 0.3, 0.1, 1.0); uniform float through = 0.6; uniform float sway = 1.0; uniform float rough = 0.7;
uniform float glow_power = 0.0; uniform vec4 glow : source_color = vec4(0.0); uniform float metallic = 0.0;
uniform int form = 0;          // 0 as it is, 1 grass, 2 crown, 3 flower: every plant picks its own colour, 4 bark
uniform float heart = 3.0;     // height of the middle of a crown
uniform float swell = 0.37;    // see thinned
instance uniform vec4 span = vec4(0.0, 0.0, 9000.0, 9999.0);   // metres: grows in between the first two, shrinks away between the last two. Two that are the same: there and gone at once, for trees that another layer draws from there on
uniform vec4 push[12]; uniform int push_n = 0;   // who wades through: x, y, z, reach
uniform vec4 bow[6]; uniform vec4 bow_d[6]; uniform int bow_n = 0;   // who trees make way for: x, z, half its width, half its length. bow_d: the way it faces
uniform vec4 shook[8]; uniform int shook_n = 0;   // trees that tremble: x, z, how far, seconds since
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; global uniform float storm; global uniform float rays; global uniform vec3 middle;
#include "res://shaders/strokes.gdshaderinc"
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/levels.gdshaderinc"
varying vec3 wp; varying float pick; varying float own; varying float high; varying vec3 soft;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz; float far = distance(root, middle), size = (span.y <= 0.0 ? 1.0 : span.x < span.y ? smoothstep(span.x, span.y, far) : step(span.y, far)) * (span.z < span.w ? 1.0 - smoothstep(span.z, span.w, far) : 1.0 - step(span.w, far));
	pick = fract(sin(dot(floor(VERTEX * 3.0) + MODEL_MATRIX[3].xyz, vec3(12.99, 78.23, 37.7))) * 43758.5); VERTEX = thinned(VERTEX, CUSTOM0, distance(root, CAMERA_POSITION_WORLD), swell, form == 2 ? 0.14 : 0.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; own = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 43758.5); float h = max(VERTEX.y, 0.0), g = texture(noise_t, wp.xz * 0.006 - TIME * vec2(0.030, 0.012)).r; high = h;
	soft = mat3(VIEW_MATRIX) * normalize(form == 1 ? vec3(0.0, 1.0, 0.0) : mat3(MODEL_MATRIX) * (vec3(VERTEX.x, (VERTEX.y - heart) * 0.8 + 0.6, VERTEX.z)));
	if (form == 2 || form == 4) {   // a tree: gusts roll over the land and bend it, every bough swings in its own time, leaves flutter
		float gust = texture(noise_t, root.xz * 0.0031 - TIME * vec2(0.021, 0.008)).r, wind = (0.35 + 1.5 * gust * gust) * (1.0 + storm * 2.2), up = min(h * 0.16, 1.6); vec3 o = vec3(0.86, 0.0, 0.34) * wind * up * up * (0.55 + 0.35 * sin(TIME * 0.9 + own * 6.28)) * 0.30;
		if (form == 2) {
			// smooth in space, or a leaf that lies across a border would be torn
			vec3 q = VERTEX * 1.15 + own * 40.0; float out_ = min(length(VERTEX.xz) * 0.35, 1.0) + 0.25, s = TIME * (1.1 + 0.25 * own); o += vec3(sin(s + q.x + 1.7 * sin(q.z)), 0.75 * sin(s * 1.27 + q.z + 1.7 * sin(q.x)), cos(s * 0.91 + q.y + q.x)) * 0.120 * out_ * wind;
			float tw = TIME; o += vec3(sin(tw * 6.1 + q.y * 5.0), sin(tw * 7.3 + q.x * 5.0), cos(tw * 5.7 + q.z * 5.0)) * 0.018 * (0.4 + wind);
		}
		for (int i = 0; i < shook_n; i++) { vec2 d = root.xz - shook[i].xy; if (dot(d, d) < 0.25) { float k = shook[i].z * exp(-shook[i].w * 1.6), a = shook[i].w * 21.0; o += vec3(sin(a), form == 2 ? 0.6 * sin(a * 1.3 + VERTEX.x * 2.0) : 0.0, cos(a * 0.83)) * k * 0.20 * up; } }
		VERTEX += transpose(mat3(MODEL_MATRIX)) * o / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 0.01);
		for (int i = 0; i < bow_n; i++) {   // it bows to the side it stands on and folds up small before the giant arrives, and opens again behind it
			vec2 d = root.xz - bow[i].xy, f = bow_d[i].xy, side = vec2(-f.y, f.x); float along = dot(d, f), across = dot(d, side);
			float k = smoothstep(bow[i].z + 7.5, bow[i].z + 2.5, abs(across)) * smoothstep(bow[i].w + 13.0, bow[i].w + 3.0, along) * smoothstep(-bow[i].w - 16.0, -bow[i].w - 1.0, along); if (k <= 0.0) { continue; }
			vec3 r = mat3(MODEL_MATRIX) * VERTEX * (1.0 - 0.95 * smoothstep(0.30, 1.0, k)), to = vec3(side.x, 0.0, side.y) * (across < 0.0 ? -1.0 : 1.0); float a = 1.15 * smoothstep(0.0, 0.6, k) * smoothstep(-0.2, 1.8, r.y), out_ = dot(r, to), s = sin(a), c = cos(a);
			r += to * (out_ * c + r.y * s - out_) + vec3(0.0, r.y * c - out_ * s - r.y, 0.0); VERTEX = inverse(mat3(MODEL_MATRIX)) * r;
		}
	} else { VERTEX.xz += (vec2(sin(TIME * 1.3 + wp.x * 0.3 + h), cos(TIME * 1.1 + wp.z * 0.3)) * 0.5 + (g - 0.3) * 1.6) * sway * (0.4 + storm * 2.0) * min(h * h * 0.10, 0.30); }
	if (form == 1 || form == 3) { for (int i = 0; i < push_n; i++) { vec3 d = root - push[i].xyz; float k = smoothstep(push[i].w, push[i].w * 0.35, length(d.xz)) * smoothstep(2.5, 0.8, abs(d.y)); if (k > 0.0) { vec3 o = transpose(mat3(MODEL_MATRIX)) * vec3(normalize(d.xz + 0.001), 0.0).xzy; VERTEX.xz += normalize(o.xz + 1e-4) * k * h * 0.9; VERTEX.y *= 1.0 - 0.6 * k; } } }   // it bends away from whoever walks here
	vec4 year = year_at(root.x); if (year.w > 0.0) { if (form == 1) { VERTEX.y *= 1.0 - 0.35 * year.w; } else if (form == 3 && span.w < 9000.0) { size *= 1.0 - 0.7 * year.w; } }   // under the snow grass is short and wild flowers hide. Those on machines stay
	VERTEX *= size;
}
void fragment() {
	float n = texture(noise_t, wp.xz * 0.02).g; vec3 c = mix(tint.rgb, tint2.rgb, clamp(form == 1 ? high * 1.1 + (n - 0.5) * 0.8 : pick * 0.45 + n * 0.6, 0.0, 1.0));
	if (form == 3) { c = own < 0.42 ? tint.rgb : own < 0.62 ? vec3(1.0, 0.76, 0.24) : own < 0.80 ? vec3(0.62, 0.42, 1.0) : vec3(0.34, 0.62, 1.0); c = mix(c, tint2.rgb, pick * 0.25); }
	vec4 s = year_at(wp.x); float snow = 0.0;
	if (seasonal(s)) {
		if (form == 1) { c = green_year(c, s, high, n); }
		else if (form == 2 && heart < 20.0) {   // a crown. Heart 50 is the golden one, which knows no time
			if (heart > 4.5) { c = mix(c, c * vec3(0.75, 0.85, 0.80), s.z + s.w); }   // heart 5 is a cypress: evergreen
			else {
				c = mix(c, c * vec3(1.20, 1.18, 0.80), s.x); c = mix(c, own < 0.5 ? vec3(0.95, 0.80, 0.78) : vec3(0.95, 0.30, 0.46), s.x * step(0.54, pick));   // blossom in clumps, each tree white or rose
				c = mix(c, c * vec3(0.72, 0.90, 0.70), s.y);
				vec3 fall = own < 0.14 ? c * vec3(1.15, 1.0, 0.65) : own < 0.44 ? vec3(0.95, 0.50, 0.025) : own < 0.72 ? vec3(0.80, 0.20, 0.012) : vec3(0.36, 0.022, 0.045);   // every tree its own, a few still green
				c = mix(c, fall * (0.70 + 0.65 * pick + (own < 0.44 ? 0.0 : 0.2 * step(0.75, pick))), s.z);
				c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.55, 0.78, 0.72), s.w * 0.7);
			}
			snow = s.w * smoothstep(0.10, 0.34, (high - heart) / (heart * 0.75) + (pick - 0.5) * 0.8 + (n - 0.5) * 0.7);   // on the upper side
		} else if (form != 2 && rough > 0.9) {   // fronds and flowers. Feathers are not of the field
			c = mix(c, green_year(c, s, 0.5, n), smoothstep(0.0, 0.08, c.g - c.r));
			c = mix(c, SNOW, s.w * (0.25 + 0.35 * step(0.6, pick)));
		}
	}
	if (form == 2) { float up = smoothstep(-0.55, 0.60, (high - heart) / (heart * 0.75)); c *= mix(vec3(0.42, 0.50, 0.86), vec3(1.10, 1.05, 0.92), up); c *= mix(vec3(1.0), mix(vec3(0.78, 0.90, 0.84), vec3(0.74, 1.12, 1.30), smoothstep(0.0, 0.18, c.r - c.g * 0.55)), rays); }   // cool below, warm on top. Traced light is sun alone here and misses the blue of the sky
	if (form == 1) { c *= mix(vec3(0.50, 0.66, 0.80), vec3(1.0), smoothstep(0.0, 0.45, high)); }
	if (form == 4) { float a = texture(noise_t, vec2(wp.x + wp.z, wp.y * 0.22) * 0.55).g; c = mix(tint.rgb, tint2.rgb, smoothstep(0.35, 0.62, a + own * 0.1));
		if (strokes > 0.0) { vec3 rise; float dist = length(VERTEX); c = painted(c, wp, dFdx(wp), dFdy(wp), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, dist / abs(PROJECTION_MATRIX[1][1]), 1.0, rise); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rise, 0.0)).xyz * (1.0 - smoothstep(60.0, 260.0, dist))); }
	}
	if (snow > 0.0) { c = mix(c, mix(SNOW_SHADE, SNOW, smoothstep(-0.3, 0.7, (high - heart) / (heart * 0.75) + pick * 0.3)), snow); }
	ALBEDO = c * mix(1.0, COLOR.r, form == 1 ? 0.2 : 0.55 - 0.40 * snow); SPECULAR = 0.2; METALLIC = metallic; BACKLIGHT = c * through * (1.0 - 0.8 * snow); EMISSION = glow.rgb * glow_power;
	ROUGHNESS = rough;   // 0.97 and 1.0 tell the ink what this is
	if (form == 1 || form == 2) { NORMAL = soft / max(length(soft), 1e-4); }   // the engine itself turns it round on the back of a leaf
}
