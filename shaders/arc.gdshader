shader_type spatial;
#include "res://shaders/tints.gdshaderinc"
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
// One stroke of a loaded brush, left in the air by a blade. x: how old, y: from the guard to the tip.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
varying flat vec3 whose;
void vertex() { whose = COLOR.rgb; }
void fragment() {
	float hair = texture(noise_t, vec2(UV.x * 0.35, UV.y * 1.9 + 0.17)).r * 0.55 + texture(noise_t, vec2(UV.x * 0.8 + 0.4, UV.y * 5.3)).b * 0.45, age = UV.x;
	float dry = smoothstep(age * 1.10 - 0.16, age * 1.10 + 0.02, hair + 0.10), root = smoothstep(0.25, 0.85, UV.y + (hair - 0.5) * 0.4), tip = smoothstep(1.0, 0.96, UV.y), lead = smoothstep(0.16, 0.0, age);
	vec3 light = mix(vec3(1.0, 0.83, 0.42), vec3(1.0, 0.98, 0.90), lead + 0.55 * smoothstep(0.7, 1.0, UV.y)) * 1.25, night = mix(vec3(0.035, 0.004, 0.014), vec3(0.95, 0.03, 0.04), smoothstep(0.62, 0.98, UV.y + (hair - 0.5) * 0.3) + lead * 0.5);
	int k = int(whose.z * 15.0 + 0.5); float own = smoothstep(0.80, 0.965, UV.y) * tip, hide = mix(0.80, 0.95, max(whose.x, whose.y));
	if (k > 0) {   // what is in the steel is in its stroke: a thin veil of its light, bright along the way of the tip
		light = mix(TINT[k] * 1.25, vec3(1.35), clamp(lead * 0.7 + own * 0.45, 0.0, 1.0)); dry = mix(dry, 1.0, 0.5); hide = mix(0.34, 0.85, max(own, lead * 0.6));
	} else { light = mix(light, vec3(0.62, 0.30, 0.42), smoothstep(0.93, 0.97, UV.y) * 0.8); }   // drawn round on the outside, or it would be lost before a pale sky
	ALBEDO = mix(light, night, whose.x); ALPHA = clamp(dry * root * tip * (1.0 - age * age) * hide, 0.0, 1.0);
}
