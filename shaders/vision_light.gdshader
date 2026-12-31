shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light that stands in the air: a shaft (`disc` off, a tube with UV.y down its length) or a round glow that faces the eye.
uniform vec3 tone : source_color = vec3(1.0, 0.80, 0.42);
uniform float power = 0.5;
uniform float dim = 1.0; uniform float fore = 0.0;   // as in vision.gdshaderinc
uniform bool disc = false;
uniform float foot = 0.0;   // how much stays at the lower end of a shaft
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
void vertex() { if (disc) MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); vec4 c = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), q = PROJECTION_MATRIX * vec4(0.0, 0.0, -9.0, 1.0); c.z += c.w * q.z / q.w * fore; POSITION = c; }
void fragment() {
	float k;
	if (disc) { vec2 q = UV * 2.0 - 1.0; float r = length(q), a = atan(q.y, q.x); float ray = texture(noise_t, vec2(a * 0.95 / 6.2832 * 3.0, TIME * 0.012)).r; k = pow(max(1.0 - r, 0.0), 2.4) * (0.72 + 0.75 * smoothstep(0.35, 0.8, ray)) + 0.9 * pow(max(1.0 - r * 2.6, 0.0), 2.0); }
	else { float f = abs(dot(normalize(NORMAL), VIEW)); k = f * f * mix(foot, 1.0, 1.0 - UV.y) * smoothstep(0.0, 0.12, UV.y) * (0.75 + 0.5 * texture(noise_t, vec2(UV.x * 5.0, UV.y * 0.3 - TIME * 0.03)).r); }
	ALBEDO = tone * k * power * dim;
}
