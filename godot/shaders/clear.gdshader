shader_type spatial;
render_mode unshaded, skip_vertex_transform, shadows_disabled, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D map : filter_nearest, repeat_disable;
#include "res://shaders/n64.gdshaderinc"
void fragment() {
	vec4 c = surface(UV, FRAGCOORD.xy);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
