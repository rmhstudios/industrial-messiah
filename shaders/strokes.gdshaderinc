// Brush strokes that lie on the things themselves, for when post.gdshader does not paint them on the glass. The paint is part of a surface: it stays on it when the
// view turns, and goes along with whatever moves. One picture has everything, see `strokes` in tools/art/textures.py: how light a dab is, how warm, and the slope of its bristles.
// Dabs cover about the same share of the view near and far. Their sizes on a thing are powers of two, and where one gives way to the next
// it does so dab by dab, so nothing swims or grows. Off costs one question. All of this only `if (strokes > 0.0)`.
global uniform float strokes;   // 0 off, 1 full
global uniform float strokes_lens;   // how much narrower the eye sees at rest than right now, as tangents. Speed and blows widen the view for a moment, and no dab may change for that
global uniform sampler2D strokes_t : filter_linear_mipmap_anisotropic, repeat_enable;
// One side. The picture is 2^k wide. `over`: how many dabs of the next size lie on top, below -0.2 none and above 1.2 all, so mostly this is one read
vec4 dab(vec2 u, vec2 ux, vec2 uy, float k, float over) {
	vec4 a = vec4(0.5); float s = exp2(-k);
	if (over < 1.2) { a = textureGrad(strokes_t, u * s + k * vec2(0.3819, 0.2361), ux * s, uy * s); }
	if (over > -0.2) { s *= 0.5; vec4 b = textureGrad(strokes_t, u * s + (k + 1.0) * vec2(0.3819, 0.2361), ux * s, uy * s); a = mix(a, b, smoothstep(b.g - 0.2, b.g + 0.2, over)); }
	return a;
}
// c: the colour that is painted over. p: where on the thing, as it was made. n: which way it faces there. far: how far away, in units of p, over PROJECTION_MATRIX[1][1]. What has no distance, the sky, divides by strokes_lens. amount: 1, less where things must stay readable
// -> the colour. rise: the slope of the paint, to be added to n. n may have any length: between the corners of a round thing it is shorter than 1. Without one there is no paint
vec3 painted(vec3 c, vec3 p, vec3 dx, vec3 dy, vec3 n, float far, float amount, out vec3 rise) {
	vec3 w = n * n; w /= max(w.x + w.y + w.z, 1e-9); w = max(w * w - 0.06, 0.0); w /= max(w.x + w.y + w.z, 0.05); float o = clamp(log2(max(far * strokes_lens, 0.001)) + 0.6, -2.0, 10.0), k = floor(o), over = (o - k - 0.25) * 2.8 - 0.2; vec4 q; vec2 m = vec2(0.0); rise = vec3(0.0);
	if (w.x > 0.0) { q = dab(p.zy, dx.zy, dy.zy, k, over) - 0.5; m += q.rg * w.x; rise += vec3(0.0, q.a, q.b) * w.x; }
	if (w.y > 0.0) { q = dab(p.xz + 0.31, dx.xz, dy.xz, k, over) - 0.5; m += q.rg * w.y; rise += vec3(q.b, 0.0, q.a) * w.y; }
	if (w.z > 0.0) { q = dab(p.xy + 0.67, dx.xy, dy.xy, k, over) - 0.5; m += q.rg * w.z; rise += vec3(q.b, q.a, 0.0) * w.z; }
	amount *= strokes; rise *= 3.4 * amount; return c * (1.0 + m.r * mix(3.2, 1.7, smoothstep(0.30, 0.75, dot(c, vec3(0.21, 0.72, 0.07)))) * amount) * (1.0 + m.g * vec3(0.22, 0.03, -0.28) * amount);   // white things would look dirty
}
