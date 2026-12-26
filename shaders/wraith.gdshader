shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, fog_disabled;
// A knight of the houses is not a man in armour: a shape of black smoke with a red fire behind it, and nothing inside. Its skeleton
// is the one everybody has, see surf.gdshaderinc. The pen treats it like leaves (roughness 0.97): one line round the whole of it.
#define FIGURE
#define WRAITH
#include "res://shaders/surf.gdshaderinc"
uniform bool steel = false;   // its sword is real
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = run.z, a = texture(noise_t, vec2(op.x + op.z, op.y * 0.55) * 1.1 + vec2(run.y, -t * 0.42)).r, b = texture(noise_t, vec2(op.x * 1.3 - op.z, op.y * 0.8) * 2.7 + vec2(-t * 0.13, -t * 0.75)).b;
	float n = a * 0.65 + b * 0.35, gone = smoothstep(0.0, 1.15, run.x);
	if (steel) { float f = pow(max(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0), 1.5); ALBEDO = vec3(0.03, 0.01, 0.015); EMISSION = mix(vec3(0.16, 0.004, 0.008), vec3(1.0, 0.16, 0.09), f * 0.8 + 0.2 * b) * (1.0 - gone); ROUGHNESS = 0.6; if (n < gone * 1.1 - 0.1) { discard; } }
	else {
		float feet = smoothstep(0.62, 0.04, op.y);   // from the knees down it frays
		if (n < mix(0.0, 0.60, feet * feet) + gone * 1.05 - 0.05 * step(gone, 0.001)) { discard; }
		float rim = pow(max(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0), 2.2), crack = smoothstep(0.030, 0.0, abs(n - 0.47)) * smoothstep(0.35, 0.7, a + 0.15), edge = smoothstep(0.10, 0.0, n - gone * 1.05 - 0.6 * feet * feet);
		ALBEDO = vec3(0.0); EMISSION = vec3(0.85, 0.018, 0.028) * (rim * smoothstep(0.35, 0.75, b) * 0.55 + crack * 0.38 + edge * (feet * 0.5 + gone) * 0.8) + who.z * vec3(3.2, 0.9, 0.5) * (rim + crack * 0.8 + edge * 0.4);
		ROUGHNESS = 0.97;
	}
}
