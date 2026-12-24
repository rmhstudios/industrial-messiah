shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert, specular_disabled;
// What the eye keeps of a blade that beats too fast to follow: thin copies of it along the last part of the stroke, and the
// air between them. The fan is dense where the blade turns round, because it is slow there.
instance uniform vec4 stroke = vec4(0.0);   // phase, half angle, middle angle, strength
instance uniform vec2 blade = vec2(1.0);    // side, length
uniform vec3 tint : source_color = vec3(0.13, 0.11, 0.095);
uniform float reach = 2.8;                  // how much of the stroke stays in the eye, in radians
varying float slow;
void vertex() {
	float w = stroke.x - UV2.x * reach - UV.x * 0.25; float a = (stroke.z + stroke.y * sin(w)) * blade.x; vec3 p = vec3(VERTEX.x * blade.y * blade.x, 0.02, VERTEX.z); slow = 1.0 / (0.35 + abs(cos(w)));
	VERTEX = vec3(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), p.z); NORMAL = UV2.y > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(-sin(a), cos(a), 0.0);
}
void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW)); float a = UV2.y > 0.5 ? 0.075 * slow * smoothstep(0.05, 0.7, face) : (0.85 + 0.15 * sin(UV.y * 34.0)) * mix(0.20, 0.07, UV2.x) * smoothstep(0.08, 0.45, face);
	ALBEDO = tint; BACKLIGHT = tint * 0.8; ALPHA = stroke.w * a * smoothstep(0.0, 0.14, UV.x) * (UV2.y > 0.5 ? smoothstep(1.0, 0.70, UV.x) : 1.0) * mix(1.0, 0.45, UV2.x);
}
