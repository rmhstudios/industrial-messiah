shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// Petals and torn grass thrown into the air. Each tumbles in its own way and turns to the light and away from it. Cut out, never blended, so a thousand cost little. None is drawn right before the eye.
uniform float torn = 0.3;   // share that is grass
uniform float flake = 0.0;   // 1: a flake of snow, white and round
varying float seed; varying float age;
void vertex() {
	seed = INSTANCE_CUSTOM.w; age = INSTANCE_CUSTOM.y; float s = length(MODEL_MATRIX[0].xyz) * smoothstep(0.8, 3.5, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD)), k = TIME, a = INSTANCE_CUSTOM.x + k * (3.0 + seed * 4.0), b = seed * 40.0 + k * (2.0 + fract(seed * 7.0) * 5.0);
	vec3 x = vec3(cos(a), 0.0, sin(a)), y = vec3(-sin(a) * sin(b), cos(b), cos(a) * sin(b)); vec2 p = VERTEX.xy; p.x *= mix(0.62, 0.22, step(seed, torn)); vec3 v = x * p.x + y * p.y + cross(x, y) * (p.y * p.y) * 0.6;
	NORMAL = normalize(cross(x, y)); VERTEX = v * s; MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]); MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float w = sqrt(max(0.0, 1.0 - q.y * q.y)) * (0.75 - 0.25 * q.y); if (flake > 0.0 ? dot(q, q) > 0.8 || age > 0.97 : abs(q.x) > w || age > 0.97) { discard; }
	float k = fract(seed * 13.7); vec3 c = seed < torn ? mix(vec3(0.16, 0.42, 0.16), vec3(0.42, 0.62, 0.14), k) : (k < 0.34 ? vec3(0.92, 0.22, 0.36) : (k < 0.58 ? vec3(0.95, 0.90, 0.84) : (k < 0.80 ? vec3(0.95, 0.62, 0.10) : vec3(0.50, 0.38, 0.88))));
	c = mix(c, vec3(0.92, 0.94, 1.0), flake);
	ALBEDO = c * (0.86 + 0.14 * q.y); BACKLIGHT = c * mix(0.5, 1.0, flake); ROUGHNESS = 1.0;
}
