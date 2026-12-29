shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Drops of water in the air: round dabs of light, a little blue below. Never smaller than a brush can dot.
global uniform float dark;
uniform float blood = 0.0; uniform vec4 healed[3]; uniform float level = 0.0;   // as in river.gdshader: what flies up out of the red river is red
varying float age; varying float red;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz; red = blood * step(at.y, level + 2.2); for (int i = 0; i < 3; i++) { red *= step(healed[i].z, distance(at.xz, healed[i].xy)); }
	age = INSTANCE_CUSTOM.y; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float s = max(length(MODEL_MATRIX[0].xyz), -c.z * 0.007) * smoothstep(1.0, 0.7, age); c.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * c;
}
void fragment() { vec2 q = UV * 2.0 - 1.0; if (dot(q, q) > 1.0) { discard; } ALBEDO = mix(mix(vec3(0.93, 1.0, 1.0), vec3(1.0, 0.62, 0.60), red), mix(vec3(0.36, 0.74, 0.88), vec3(0.62, 0.05, 0.10), red), smoothstep(0.0, 0.8, q.y)) * mix(1.0, 0.35, dark); }
