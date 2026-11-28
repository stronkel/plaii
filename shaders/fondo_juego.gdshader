shader_type canvas_item;
// Fondo con la imagen del juego: desenfoque de 13 muestras sobre una imagen ya pequeña,
// un poco desaturada para que no compita con las tarjetas.
uniform float radio = 3.0;
uniform float saturacion = 0.75;

void fragment() {
	vec2 p = TEXTURE_PIXEL_SIZE * radio;
	vec4 c = texture(TEXTURE, UV) * 0.2;
	c += (texture(TEXTURE, UV + vec2(p.x, 0.0)) + texture(TEXTURE, UV - vec2(p.x, 0.0))
		+ texture(TEXTURE, UV + vec2(0.0, p.y)) + texture(TEXTURE, UV - vec2(0.0, p.y))) * 0.1;
	c += (texture(TEXTURE, UV + p) + texture(TEXTURE, UV - p)
		+ texture(TEXTURE, UV + vec2(p.x, -p.y)) + texture(TEXTURE, UV + vec2(-p.x, p.y))) * 0.075;
	c += (texture(TEXTURE, UV + vec2(2.0 * p.x, 0.0)) + texture(TEXTURE, UV - vec2(2.0 * p.x, 0.0))
		+ texture(TEXTURE, UV + vec2(0.0, 2.0 * p.y)) + texture(TEXTURE, UV - vec2(0.0, 2.0 * p.y))) * 0.025;
	float gris = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(gris), c.rgb, saturacion), c.a) * COLOR;
}
