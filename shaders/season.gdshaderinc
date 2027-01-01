// The time of year, see World.season_look: a weight for spring, summer, autumn and winter. All zero is the garden as it always was,
// so whoever uses this asks `year` first and leaves everything alone when there is none. In the caverns there is none.
global uniform vec4 season;
vec4 year_at(float x) { return x < 2048.0 ? season : vec4(0.0); }
bool seasonal(vec4 s) { return dot(s, vec4(1.0)) > 0.0; }
const vec3 SNOW = vec3(0.60, 0.66, 0.79), SNOW_SHADE = vec3(0.22, 0.34, 0.68);
// Green things through the year. `tip`: how near the top of a blade, `n`: broad patches.
vec3 green_year(vec3 c, vec4 s, float tip, float n) {
	c = mix(c, c * vec3(1.30, 1.22, 0.85), s.x);
	c = mix(c, c * vec3(0.66, 0.86, 0.70), s.y);   // deep
	c = mix(c, vec3(0.50, 0.33, 0.045), s.y * smoothstep(0.25, 0.60, tip) * smoothstep(0.36, 0.60, n) * 0.9);   // dry gold on the tips
	c = mix(c, mix(vec3(0.19, 0.085, 0.016), vec3(0.62, 0.34, 0.045), clamp(tip * 1.3 + (n - 0.5) * 1.6, 0.0, 1.0)), s.z * 0.8);
	return mix(c, mix(vec3(0.045, 0.10, 0.09), vec3(0.42, 0.40, 0.27), smoothstep(0.05, 0.55, tip)), s.w * 0.9);
}
