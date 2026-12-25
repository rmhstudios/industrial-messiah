shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;
// Paper of a seismograph: it turns under the pen and carries away what the pen wrote. line[0] is under the pen now.
const int N = 72;
uniform float line[N];
uniform float turned = 0.0;   // samples since the last whole one
uniform float rolled = 0.0;   // samples in all, moves the printed grid
uniform float half_w = 0.1;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float x = op.x / half_w; float at = (1.30 - atan(op.y, op.z)) / 0.05; float f = at + 1.0 - turned; int i = int(floor(f)); float t = fract(f);
	vec3 c = vec3(0.70, 0.60, 0.42); vec2 g = abs(fract(vec2(x * 5.0, (at - rolled) * 0.125)) - 0.5) * 2.0; vec2 aa = fwidth(vec2(x * 5.0, at * 0.125)) * 2.0 + 0.02;
	c = mix(c, vec3(0.50, 0.33, 0.20), max(smoothstep(1.0 - aa.x * 1.5, 1.0, g.x), smoothstep(1.0 - aa.y * 1.5, 1.0, g.y)) * 0.45);
	if (at >= 0.0 && i >= 0 && i < N - 1) {   // the way from one reading to the next, as wide as a pen draws
		float a = line[i], b = line[i + 1]; float lo = min(a, b), hi = max(a, b); float w = fwidth(x) * 0.7 + 0.012; float y = mix(a, b, t); float d = min(abs(x - y), max(max(lo - x, x - hi), 0.0) + (abs(b - a) > 0.05 ? abs(t - clamp((x - a) / (abs(b - a) < 0.001 ? 0.001 : b - a), 0.0, 1.0)) * 0.05 : 1.0));
		c = mix(c, vec3(0.05, 0.035, 0.03), 1.0 - smoothstep(w * 0.5, w * 1.3, d));
	}
	ALBEDO = c; ROUGHNESS = 0.95;
}
