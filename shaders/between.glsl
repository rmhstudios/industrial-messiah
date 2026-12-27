#[compute]
#version 450
// Notes for between.gdshader, at half size: how far away everything is, and for what moves by itself the way it came on the screen since the painting before.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth_t;
layout(set = 0, binding = 1) uniform sampler2D motion_t;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D flow;
layout(push_constant, std430) uniform P {
	mat4 back;        // from this eye to the eye of the painting before
	vec4 lens;        // half the width and height of the view one metre away: this one, the one before
	vec4 at;          // near, 1 / far, nothing
	ivec4 size;       // of flow
} p;
void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(c, p.size.xy))) return;
	ivec2 full = textureSize(depth_t, 0); vec2 uv = (vec2(c) + 0.5) / vec2(p.size.xy); vec2 px = 1.0 / vec2(full); float z = -1.0; vec2 u = uv;
	for (int i = 0; i < 4; i++) {   // the nearest of four, or thin things would stay behind
		vec2 q = uv + (vec2(i & 1, i >> 1) - 0.5) * px; float d = textureLod(depth_t, q, 0.0).r; if (d > z) { z = d; u = q; }
	}
	float far = min(1.0 / mix(p.at.y, 1.0 / p.at.x, z), 9000.0);   // depth runs from 1 near to 0 far
	vec2 v = textureLod(motion_t, u, 0.0).xy; float own = 0.0;
	if (z > 0.0 && all(greaterThan(v, vec2(-0.99)))) {   // -1: stands still. The sky has no motion of its own noted, it would stand still on the screen while you turn
		vec2 n = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0) * p.lens.xy; vec3 w = (p.back * vec4(n * far, -far, 1.0)).xyz; vec2 s = uv;
		if (w.z < -0.01) { n = w.xy / (-w.z * p.lens.zw); s = vec2(n.x * 0.5 + 0.5, 0.5 - n.y * 0.5); }
		vec2 off = (v - (s - uv)) * vec2(full); own = float(dot(off, off) >= 0.5);   // below: the view alone moved it
	}
	imageStore(flow, c, vec4(far, v * own, own));
}
