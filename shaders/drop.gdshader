shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Drops of water in the air: round dabs of light, a little blue below. Never smaller than a brush can dot.
global uniform float dark;
varying float age;
void vertex() { age = INSTANCE_CUSTOM.y; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float s = max(length(MODEL_MATRIX[0].xyz), -c.z * 0.007) * smoothstep(1.0, 0.7, age); c.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * c; }
void fragment() { vec2 q = UV * 2.0 - 1.0; if (dot(q, q) > 1.0) { discard; } ALBEDO = mix(vec3(0.93, 1.0, 1.0), vec3(0.36, 0.74, 0.88), smoothstep(0.0, 0.8, q.y)) * mix(1.0, 0.35, dark); }
