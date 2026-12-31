shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float power = 2.8;
uniform float strength = 1.05;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), power);
	ALBEDO = glow_color.rgb;
	ALPHA = clamp(fresnel * strength, 0.0, 1.0);
}
