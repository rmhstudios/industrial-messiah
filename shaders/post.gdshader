shader_type canvas_item;
// Film finish: warm split tone, soft vignette, fine grain, storm veil, damage and speed cues.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength = 1.0; uniform float grain = 0.016; uniform float hurt = 0.0; uniform float veil = 0.0; uniform float letterbox = 0.0; uniform float fade = 0.0;
global uniform vec4 sand_color;
void fragment() {
	vec2 u = SCREEN_UV; vec3 c = texture(screen, u).rgb; float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 g = mix(vec3(l), c, 0.88); g = mix(g * vec3(0.94, 0.985, 1.05), g * vec3(1.045, 1.0, 0.93), smoothstep(0.12, 0.7, l)); g = mix(g, g * g * (3.0 - 2.0 * g), 0.22); c = mix(c, g, strength);
	vec2 q = u - 0.5; float v = dot(q, q); c *= 1.0 - v * 0.55 * strength; c = mix(c, vec3(0.45, 0.05, 0.02), hurt * smoothstep(0.05, 0.45, v)); c = mix(c, sand_color.rgb * 0.75, veil * (0.35 + v));
	float n = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 91.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5; c += n * grain * strength; c *= 1.0 - fade; if (abs(q.y) > 0.5 - letterbox) { c = vec3(0.0); }
	COLOR = vec4(c, 1.0);
}
