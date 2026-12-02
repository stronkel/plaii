// Capa de la cara: textura compuesta (ojos, cejas, boca, mejillas, pegatinas, trazos)
// sobre una malla que copia la forma de la cabeza. Misma luz que el vinilo.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D cara : source_color, filter_linear;
uniform float envolver = 0.5;
uniform vec4 color_sombra : source_color = vec4(0.86, 0.80, 0.92, 1.0);

void fragment() {
	vec4 t = texture(cara, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a;
	ROUGHNESS = 0.4;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + envolver) / (1.0 + envolver), 0.0, 1.0);
	d = d * d * (3.0 - 2.0 * d);
	vec3 luz = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += luz * mix(color_sombra.rgb * 0.55, vec3(1.0), d);
	vec3 h = normalize(LIGHT + VIEW);
	// Ojos brillantes: brillo más concentrado que en el vinilo.
	SPECULAR_LIGHT += luz * pow(max(dot(NORMAL, h), 0.0), 60.0) * 0.5 * PI;
}
