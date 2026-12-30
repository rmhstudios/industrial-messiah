shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Rain. Every streak has its place in a box round the eye and falls out of the bottom into the top, so nothing is reckoned for it but this. It hangs in the world,
// not on the camera: whoever walks goes through it. None falls through the water, see Depths.
global uniform float dark; global uniform vec4 sunk;
uniform float amount = 0.0;   // so many of the streaks fall, 0 to 1
uniform float dry = 0.0;      // metres round the eye in which none falls: under a roof
const vec3 BOX = vec3(30.0, 18.0, 30.0); const vec3 FALL = vec3(2.6, -15.0, 1.5);
varying float shown;
vec3 dice(float n) { vec3 p = fract(vec3(n) * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.xxy + p.yzz) * p.zyx); }
void vertex() {
	float id = float(INSTANCE_ID); vec3 h = dice(id + 3.0), k = dice(id * 1.7 + 71.0), eye = CAMERA_POSITION_WORLD, v = FALL * (0.88 + 0.24 * k.y), at = mod(h * BOX + v * mod(TIME, 1800.0) - eye, BOX) - BOX * 0.5;
	float d = length(at), wide = max(0.013, d * 0.0031), tall = 0.6 + 0.8 * k.z; vec3 a = normalize(v), side = normalize(cross(a, at / max(d, 0.01)));
	shown = (1.0 - step(0.001, sunk.x)) * step(k.x, amount) * step(dry, d) * smoothstep(0.7, 2.0, d) * smoothstep(15.0, 11.0, length(at.xz)); vec3 w = eye + at + (a * VERTEX.y * tall + side * VERTEX.x * wide) * step(0.001, shown); POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}
void fragment() { ALBEDO = mix(vec3(0.90, 0.94, 1.0), vec3(0.42, 0.46, 0.66), dark); ALPHA = shown * 0.70 * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.9, UV.y); }
