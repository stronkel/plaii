// Común del material de vinilo para los Piips (renderer Compatibility).
// Con atlas: recolorea hasta 4 celdas (8×4) y aplana el degradado del paquete (color liso de juguete).
// Sin atlas: usa el color de vértice (zonas pintadas por hueso).
// Luz propia: difusa envolvente (sombras suaves, sin negros), brillo satinado amplio y borde de luz.
// Corte (piezas rígidas): se descarta lo que queda por encima de corte_y en el espacio de la malla
// (el pelo bajo un gorro).
uniform float corte_y = 1000000.0;
varying vec3 pos_malla;

void vertex() {
	pos_malla = VERTEX;
}


uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform bool usar_atlas = true;
uniform vec2 celda_0 = vec2(-1.0);
uniform vec4 color_0 : source_color = vec4(1.0);
uniform vec4 ref_0 : source_color = vec4(1.0);
uniform vec2 celda_1 = vec2(-1.0);
uniform vec4 color_1 : source_color = vec4(1.0);
uniform vec4 ref_1 : source_color = vec4(1.0);
uniform vec2 celda_2 = vec2(-1.0);
uniform vec4 color_2 : source_color = vec4(1.0);
uniform vec4 ref_2 : source_color = vec4(1.0);
uniform vec2 celda_3 = vec2(-1.0);
uniform vec4 color_3 : source_color = vec4(1.0);
uniform vec4 ref_3 : source_color = vec4(1.0);
// 0 = degradado del paquete; 1 = color liso (el del centro de la celda).
uniform float aplanar : hint_range(0.0, 1.0) = 0.7;
// Máscara de piel (blanco = piel): la piel se pinta de color_piel conservando la luz de la textura.
uniform sampler2D mascara_piel : hint_default_black, filter_linear;
uniform bool usar_mascara = false;
uniform vec4 color_piel : source_color = vec4(0.91, 0.71, 0.56, 1.0);
uniform float saturacion : hint_range(0.0, 1.5) = 1.0;
uniform float envolver : hint_range(0.0, 1.0) = 0.3;  // cuánto «da la vuelta» la luz
uniform float satinado : hint_range(0.0, 1.0) = 0.1; // fuerza del brillo
uniform float borde : hint_range(0.0, 1.0) = 0.18;
uniform float especular : hint_range(0.0, 1.0) = 0.25; // brillo y borde de luz: bajo = mate
uniform vec4 color_sombra : source_color = vec4(0.86, 0.80, 0.92, 1.0); // sombras lilas, nunca negras

vec3 tinte(vec3 c, vec2 cel, vec2 objetivo, vec4 nuevo, vec4 ref) {
	if (cel == objetivo) {
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		float lr = max(dot(ref.rgb, vec3(0.299, 0.587, 0.114)), 0.01);
		return clamp(nuevo.rgb * (l / lr), 0.0, 1.0);
	}
	return c;
}

void fragment() {
	if (pos_malla.y > corte_y) {
		discard;
	}
	vec3 c;
	if (usar_atlas) {
		vec2 cel = floor(UV * vec2(8.0, 4.0));
		vec3 t = texture(atlas, UV).rgb;
		vec3 medio = textureLod(atlas, (cel + vec2(0.5, 0.3)) / vec2(8.0, 4.0), 0.0).rgb;
		c = mix(t, medio, aplanar);
		c = tinte(c, cel, celda_0, color_0, ref_0);
		c = tinte(c, cel, celda_1, color_1, ref_1);
		c = tinte(c, cel, celda_2, color_2, ref_2);
		c = tinte(c, cel, celda_3, color_3, ref_3);
	} else {
		c = COLOR.rgb;
	}
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	if (usar_mascara) {
		c = mix(c, color_piel.rgb, texture(mascara_piel, UV).r);
		gris = dot(c, vec3(0.299, 0.587, 0.114));
	}
	ALBEDO = mix(vec3(gris), c, saturacion);
#ifdef DOBLE_CARA
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
#endif
	ROUGHNESS = 0.8;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + envolver) / (1.0 + envolver), 0.0, 1.0);
	d = d * d * (3.0 - 2.0 * d); // paso suave entre luz y sombra
	vec3 luz = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += luz * mix(color_sombra.rgb * 0.22, vec3(1.0), d);
	vec3 h = normalize(LIGHT + VIEW);
	float esp = pow(max(dot(NORMAL, h), 0.0), 12.0);
	SPECULAR_LIGHT += luz * esp * satinado * especular * PI;
	float r = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	SPECULAR_LIGHT += luz * r * borde * especular * max(ndl + 0.4, 0.0);
}
