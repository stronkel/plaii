// Capa de la cara: textura compuesta (ojos, cejas, boca, mejillas, pegatinas, trazos)
// sobre una malla que copia la forma de la cabeza. Sin decals (Compatibility no los tiene).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;

uniform sampler2D cara : source_color, filter_linear;
uniform float rugosidad = 0.8;

void fragment() {
	vec4 t = texture(cara, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a;
	ROUGHNESS = rugosidad;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
