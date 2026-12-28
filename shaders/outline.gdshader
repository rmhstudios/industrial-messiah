shader_type canvas_item;
// Only the outline of a picture, filled with one tone. For what nobody has named yet, see UI.outline.
uniform vec4 tone : source_color = vec4(1.0);
void fragment() { COLOR = vec4(tone.rgb, texture(TEXTURE, UV).a * tone.a); }
