shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The multitude, all of them in one draw call. Their movements are baked, see `bake` in native/src/figures.rs: a row for each drawing, three texels for each joint.
// UV: two joints and the share of the second, as for all people. UV2: which part it is (PARTS in tools/blender/people.py), and how much of the sky it sees.
// COLOR, one for each of them: robe / 12, its shade, (1 a basket + 2 a lantern) / 4, how tall. INSTANCE_CUSTOM: the drawing before, the one now, how far from the one to the other, and see `odd`.
uniform sampler2D clips : filter_nearest, repeat_disable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
#include "res://shaders/strokes.gdshaderinc"
global uniform float dark;
uniform float odd = 0.0;   // 0 and 1 in turn. Whoever gets another place in the buffer is written there one picture early, with `odd` + 2: hidden in that picture, but not when the next one asks where they were
// rose, peach, apricot, straw, sage, stem, sky, periwinkle, lilac, plum, bone, clay
const vec3 ROBE[12] = vec3[](vec3(.86,.31,.40), vec3(.93,.50,.31), vec3(.94,.36,.16), vec3(.93,.68,.22), vec3(.42,.63,.36), vec3(.22,.57,.33), vec3(.28,.55,.82), vec3(.34,.45,.90), vec3(.60,.48,.92), vec3(.47,.29,.62), vec3(.92,.85,.70), vec3(.78,.36,.23));
const vec3 SCARF[5] = vec3[](vec3(.92,.86,.74), vec3(.93,.74,.42), vec3(.88,.56,.50), vec3(.62,.60,.86), vec3(.56,.70,.58));
const vec3 HOOK = vec3(0.236, 0.800, -0.050);   // where the lantern hangs in the right hand
varying vec3 op; varying vec3 on; varying flat vec3 robe; varying flat vec4 who;   // place in the model; who: part, colour of the cloth over the head, of the skin, a number of their own
varying float seen;

// The rows of a joint's matrix stand in the first three columns, so that `v * m` turns v.
mat4 joint(int j, int row) { return mat4(texelFetch(clips, ivec2(j * 3, row), 0), texelFetch(clips, ivec2(j * 3 + 1, row), 0), texelFetch(clips, ivec2(j * 3 + 2, row), 0), vec4(0.0)); }
mat4 bones(int j, int o, float m, int row) { mat4 a = joint(j, row); if (m > 0.002) { a = a * (1.0 - m) + joint(o, row) * m; } return a; }
void vertex() {
	int k = int(UV.x * 256.0), j = k >> 4, o = k & 15, part = int(UV2.x * 16.0), robes = int(COLOR.r * 12.0 + 0.5) % 12, has = int(COLOR.b * 4.0 + 0.5);
	int now = int(INSTANCE_CUSTOM.y + 0.5), was = int(INSTANCE_CUSTOM.x + 0.5); float t = INSTANCE_CUSTOM.z, own = fract(COLOR.g * 97.3); seen = UV2.y; op = VERTEX; on = NORMAL;
	robe = ROBE[robes] * COLOR.g; who = vec4(float(part), floor(own * 4.999), fract(own * 13.7), own);
	mat4 m = bones(j, o, UV.y, now); if (t < 0.999) { m = m * t + bones(j, o, UV.y, was) * (1.0 - t); }
	vec4 v = vec4(VERTEX, 1.0); bool lamp = part == 8 || part == 9; if (lamp) { v.xyz = HOOK; } VERTEX = (v * m).xyz;
	if (lamp) { VERTEX += op - HOOK; } else { NORMAL = normalize(NORMAL * mat3(m[0].xyz, m[1].xyz, m[2].xyz) + 1e-6); }   // whatever the arm does, it hangs straight down
	if (part == 0 && op.y < 0.62) { float hi = op.y + 0.03; VERTEX.y = max(VERTEX.y > hi ? hi + (VERTEX.y - hi) * 0.15 : VERTEX.y, 0.012); }   // no shin lifts a heavy hem: cloth falls, and lies on the ground
	if (part >= 5 && (lamp ? (has & 2) == 0 : (has & 1) == 0)) { VERTEX = vec3(0.0, 0.9, 0.0); }   // what they do not have is one point inside of them
	if (INSTANCE_CUSTOM.w > 1.5 && abs(INSTANCE_CUSTOM.w - 2.0 - odd) < 0.5) { VERTEX = vec3(0.0, 0.9, 0.0); }
	VERTEX.y *= COLOR.a; vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz; if (dot(eye.xz, eye.xz) < 0.16 && eye.y > 0.0 && eye.y < 1.9) { VERTEX = vec3(0.0, -50.0, 0.0); }   // nobody looks out from inside of one
}
void fragment() {
	int part = int(who.x + 0.5); vec3 c = robe, glow = vec3(0.0); float ro = 0.93;
	vec2 u = vec2(op.x + op.z, op.y) * 0.9 + who.w * 7.0; float weave = textureGrad(noise_t, u, dFdx(u), dFdy(u)).r - 0.5; bool cloth = part < 2 || part == 4;
	switch (part) {
		case 1: c = SCARF[int(who.y + 0.5)]; break;
		case 2: c = mix(vec3(0.92, 0.54, 0.36), vec3(0.46, 0.22, 0.13), who.z); ro = 0.7; glow = c * vec3(0.30, 0.22, 0.18); break;
		case 3: c = vec3(0.16, 0.055, 0.15); break;
		case 4: c = vec3(0.86, 0.66, 0.38); break;
		case 5: c = vec3(0.70, 0.40, 0.17) * (0.80 + 0.34 * step(0.5, fract(atan(op.z + 0.30, op.x) * 3.5 + floor(op.y * 45.0) * 0.5))); break;   // woven
		case 6: c = mix(vec3(0.90, 0.55, 0.22), vec3(0.98, 0.80, 0.50), smoothstep(0.0, 0.05, abs(fract(op.x * 22.0) - 0.5) - 0.1)); glow = c * 0.06; break;
		case 7: c = vec3(1.0, 0.97, 0.92); glow = c * 0.12; break;
		case 8: c = vec3(0.70, 0.30, 0.17); break;
		case 9: c = vec3(1.0, 0.70, 0.34); glow = vec3(1.0, 0.62, 0.24) * 1.5 * (1.0 + dark * 1.8); break;
		case 10: c = vec3(0.20, 0.50, 0.24); break;
	}
	if (cloth) { c *= 1.0 + weave * 0.30; if (part == 0) { c *= mix(1.0, 0.86, smoothstep(0.075, 0.060, abs(op.y - 0.115))); } }   // a darker band above the hem
	if (strokes > 0.0 && glow.r < 1.0) { vec3 rise; c = painted(c, op + who.w * 9.0, dFdx(op), dFdy(op), on, length(VERTEX) / abs(PROJECTION_MATRIX[1][1]), part == 2 ? 0.30 : 0.8, rise); }
	float open = 1.0 - pow(1.0 - clamp(seen, 0.0, 1.0), 1.9); if (!FRONT_FACING) { open *= 0.72; } c *= mix(vec3(0.58, 0.50, 0.64), vec3(1.0), open);   // shade is plum, never black
	ALBEDO = c; ROUGHNESS = ro; SPECULAR = 0.3; EMISSION = glow; AO = open; AO_LIGHT_AFFECT = 0.25; if (cloth) { BACKLIGHT = c * 0.42; EMISSION += c * vec3(0.11, 0.10, 0.13) * (1.0 - 0.85 * dark); }
}
