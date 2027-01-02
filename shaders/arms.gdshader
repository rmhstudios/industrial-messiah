shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The same surface for weapons, see Figures._armed: a corner whose tiers (UV2) do not hold this one folds away, the alpha of a corner says where it cuts and is not
// the radius of a cable, and what is set into the blade is seen in it, see imbued.gdshaderinc.
#define ARMED
#include "res://shaders/surf.gdshaderinc"
