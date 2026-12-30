shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert_wrap, specular_disabled, shadows_disabled, cull_back;
// The scarlet cords between posts, see features/cords.gd. One straight tube is bent here into the parabola it hangs in, and far off it is drawn wider than it is, so that it never breaks up into dots.
// The first column of an instance runs from ring to ring, its last one is where it begins. INSTANCE_CUSTOM: metres the middle hangs down, a seed for the wind, 1 for one that is only wished for.
// UV: how far along it, how far round it.
uniform vec4 col : source_color = vec4(0.88, 0.20, 0.12, 1.0);
uniform float thick = 0.030;   // metres from its middle
varying vec3 how;   // metres along it, how much of its strands can be seen, 1: a wish
void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz, d = MODEL_MATRIX[0].xyz; float u = UV.x, l = length(d), sag = INSTANCE_CUSTOM.x, bow = 4.0 * u * (1.0 - u), s = INSTANCE_CUSTOM.y;
	vec3 p = a + d * u - vec3(0.0, sag * bow, 0.0), t = normalize(d - vec3(0.0, 4.0 * sag * (1.0 - 2.0 * u), 0.0)), x = normalize(cross(t, vec3(0.0, 1.0, 0.0001))), y = cross(x, t);
	p += (x * sin(TIME * 1.7 + s * 40.0 + u * 2.0) + y * 0.4 * sin(TIME * 2.3 + s * 17.0)) * bow * min(l * 0.0010, 0.06);
	float far = distance(p, CAMERA_POSITION_WORLD), r = max(thick, far * 0.00085 * (1.0 - smoothstep(420.0, 700.0, far))) * mix(1.0, 1.25, INSTANCE_CUSTOM.z), w = UV.y * 6.283185; NORMAL = x * cos(w) + y * sin(w); VERTEX = p + NORMAL * r;
	how = vec3(u * l, 1.0 - smoothstep(9.0, 26.0, far), INSTANCE_CUSTOM.z);
}
void fragment() {
	if (how.z > 0.5 && fract(how.x * 0.8 - TIME * 1.6) > 0.55) { discard; }   // a wish is drawn in strokes that run to where it would be tied
	float strand = fract(how.x * 5.5 + UV.y * 2.0), k = smoothstep(0.0, 0.22, strand) * smoothstep(1.0, 0.78, strand);
	ALBEDO = col.rgb * mix(0.92, 0.55 + 0.50 * k, how.y); EMISSION = col.rgb * 0.45 * how.z; ROUGHNESS = 0.96; BACKLIGHT = col.rgb * 0.25;
}
