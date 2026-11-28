// Plaii · filtro «Portátil»: rejilla de píxeles de pantalla LCD.
shader_type canvas_item;
uniform vec2 tam_fuente = vec2(240.0, 160.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = fract(UV * tam_fuente);
	float rejilla = step(0.14, p.x) * step(0.14, p.y);
	c.rgb = mix(c.rgb * 0.78, c.rgb, rejilla);
	COLOR = c;
}
