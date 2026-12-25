shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// A leaf on its way down, or lying there. See native/src/leaves.rs.
void fragment() { ALBEDO = COLOR.rgb; BACKLIGHT = COLOR.rgb * 0.5; ROUGHNESS = 1.0; if (!FRONT_FACING) { NORMAL = -NORMAL; } }
