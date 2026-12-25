shader_type canvas_item;
// Cream paper with the world faintly behind it and a thick drawn edge. Rounded with a signed distance field.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(100.0); uniform float radius = 18.0; uniform vec4 tint : source_color = vec4(0.075, 0.06, 0.048, 0.62); uniform float blur = 3.2; uniform vec4 accent : source_color = vec4(0.0);
void fragment() {
	vec2 p = UV * size - size * 0.5; vec2 q = abs(p) - size * 0.5 + radius; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	vec3 b = textureLod(screen, SCREEN_UV, blur).rgb; b = mix(b, vec3(dot(b, vec3(0.3, 0.6, 0.1))), 0.25); vec3 c = mix(b, tint.rgb, tint.a); 
	// a line drawn by hand: thick, never quite even
	float a = atan(p.y, p.x), pen = 1.3 + 0.4 * sin(a * 3.0 + size.x * 0.1); c = mix(c, vec3(0.227, 0.137, 0.286), smoothstep(-pen - 0.7, -pen + 0.7, d)); c = mix(c, accent.rgb, accent.a * smoothstep(-pen - 0.7, -pen + 0.7, d));
	COLOR = vec4(c, COLOR.a * (1.0 - smoothstep(-0.7, 0.5, d)));
}
