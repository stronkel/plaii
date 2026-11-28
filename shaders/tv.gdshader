// Plaii · filtro «TV»: líneas de barrido suaves y viñeta, como una tele de tubo.
shader_type canvas_item;
uniform vec2 tam_fuente = vec2(256.0, 224.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float linea = sin(UV.y * tam_fuente.y * 6.2831853) * 0.5 + 0.5;
	c.rgb *= mix(0.70, 1.05, linea);
	vec2 d = UV - 0.5;
	c.rgb *= 1.0 - dot(d, d) * 0.55;
	COLOR = c;
}
