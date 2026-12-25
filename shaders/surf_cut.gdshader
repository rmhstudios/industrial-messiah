shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The same surface with a piece left out. Of its own, because a shader that can leave things out is slower everywhere.
#define CUT
#include "res://shaders/surf.gdshaderinc"
