// Plaii · filtro «Píxel suave»: píxeles nítidos con los bordes suavizados (bilineal afilado).
shader_type canvas_item;
uniform vec2 tam_fuente = vec2(256.0, 224.0);

void fragment() {
	vec2 t = UV * tam_fuente;
	vec2 f = fract(t) - 0.5;
	vec2 s = max(fwidth(t), vec2(1e-4));
	vec2 uv = (floor(t) + 0.5 + clamp(f / s, -0.5, 0.5)) / tam_fuente;
	COLOR = texture(TEXTURE, uv);
}
