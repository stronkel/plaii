// Plaii · filtro «CRT curvo»: pantalla abombada, líneas de barrido y máscara de fósforos.
shader_type canvas_item;
uniform vec2 tam_fuente = vec2(256.0, 224.0);

void fragment() {
	vec2 cc = UV - 0.5;
	float d = dot(cc, cc);
	vec2 uv = UV + cc * d * 0.18;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec3 c = texture(TEXTURE, uv).rgb;
		float linea = sin(uv.y * tam_fuente.y * 6.2831853) * 0.5 + 0.5;
		c *= mix(0.65, 1.1, linea);
		int columna = int(mod(FRAGCOORD.x, 3.0));
		vec3 mascara = columna == 0 ? vec3(1.08, 0.92, 0.92) : (columna == 1 ? vec3(0.92, 1.08, 0.92) : vec3(0.92, 0.92, 1.08));
		c *= mascara;
		c *= 1.0 - d * 0.9;
		COLOR = vec4(c, 1.0);
	}
}
