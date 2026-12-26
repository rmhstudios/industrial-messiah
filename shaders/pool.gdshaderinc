// What disturbs the water round the viewer, worked out in native/src/water.rs. pool_w: where its square starts, one over its side, 0 while everything is calm.
global uniform sampler2D pool_t : filter_linear, repeat_disable; global uniform vec4 pool_w;
// height, foam, how far the surface has been carried along x and z
vec4 pool(vec2 p) { vec2 u = (p - pool_w.xy) * pool_w.z; vec2 e = min(u, 1.0 - u); float k = pool_w.w * smoothstep(0.0, 0.06, min(e.x, e.y)); return k > 0.0 ? textureLod(pool_t, u, 0.0) * k : vec4(0.0); }
vec2 pool_slope(vec2 p) { return pool_w.w > 0.0 ? vec2(pool(p + vec2(0.12, 0.0)).r - pool(p - vec2(0.12, 0.0)).r, pool(p + vec2(0.0, 0.12)).r - pool(p - vec2(0.0, 0.12)).r) / 0.24 : vec2(0.0); }
// The white of it: froth that frays with the paint, and the lit side of every wave that runs out.
float stir(float froth, float fray, vec2 slope) { return smoothstep(0.22, 0.42, froth + (fray - 0.5) * 0.5) * 0.85 + smoothstep(0.018, 0.085, -dot(slope, vec2(0.6, 0.8))) * 0.6; }
