// Común del material de vinilo para los Piips (renderer Compatibility).
// Con atlas: recolorea hasta 4 celdas (8×4) y aplana el degradado del paquete (color liso de juguete).
// Sin atlas: usa el color de vértice (zonas pintadas por hueso).
// Luz propia: difusa envolvente (sombras suaves, sin negros), brillo satinado amplio y borde de luz.
// Corte (piezas rígidas): se descarta lo que queda por encima de corte_y en el espacio de la malla
// (el pelo bajo un gorro).
uniform float corte_y = 1000000.0;
varying vec3 pos_malla;
varying vec3 nrm_malla;

void vertex() {
	pos_malla = VERTEX;
	nrm_malla = NORMAL;
}

// Tela: relieve del tejido dibujado por código (sin texturas) en el espacio de la malla, proyectado
// desde el eje más de frente (triplanar simple), y convertido en normal con derivadas de pantalla
// (no hacen falta tangentes; funciona en Compatibility). Se apaga solo cuando el tejido es más fino que
// un píxel, para que de lejos no haga moaré.
// 0 nada · 1 algodón · 2 punto · 3 vaquero · 4 peluche · 5 cuero · 6 metal · 7 satén
uniform int tela = 0;
uniform float tela_escala = 1.0;   // >1, tejido más grande
uniform float tela_relieve = 1.0;

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Altura del tejido (0..1) y su periodo en metros (para apagarlo de lejos).
float tejido(vec2 uv, out float periodo) {
	if (tela == 1) {  // algodón: tafetán, cuadradito suave
		periodo = 0.004 * tela_escala;
		vec2 q = uv / periodo * 6.2832;
		return 0.5 + 0.5 * sin(q.x) * sin(q.y);
	} else if (tela == 2) {  // punto: columnas de uves
		periodo = 0.008 * tela_escala;
		vec2 q = uv / periodo;
		float col = fract(q.x);
		float v = abs(col - 0.5) * 2.0;
		float fila = fract(q.y * 1.4 + v * 0.6);
		return smoothstep(0.0, 0.35, fila) * smoothstep(1.0, 0.65, fila) * (1.0 - 0.4 * v);
	} else if (tela == 3) {  // vaquero: sarga en diagonal
		periodo = 0.0035 * tela_escala;
		return 0.5 + 0.5 * sin((uv.x + uv.y * 0.5) / periodo * 6.2832);
	} else if (tela == 4) {  // peluche: pelillo
		periodo = 0.003 * tela_escala;
		return ruido(uv / periodo) * 0.7 + ruido(uv / periodo * 2.3) * 0.3;
	} else if (tela == 5) {  // cuero: grano fino y suave
		periodo = 0.004 * tela_escala;
		return ruido(uv / periodo) * 0.5;
	}
	periodo = 1.0;
	return 0.0;
}

vec3 normal_tela(vec3 n_vista, vec3 pos_vista) {
	if (tela == 0 || tela >= 6) {
		return n_vista;
	}
	vec3 a = abs(nrm_malla);
	vec2 uv = a.x > a.y && a.x > a.z ? pos_malla.zy : (a.y > a.z ? pos_malla.xz : pos_malla.xy);
	float periodo;
	float h = tejido(uv, periodo);
	// De lejos, el tejido no se ve: fuera antes de que haga moaré.
	float px = length(fwidth(uv)) / periodo;
	float amp = (tela == 4 ? 0.0009 : (tela == 5 ? 0.0003 : 0.0006)) * tela_relieve * clamp(1.6 - px * 2.0, 0.0, 1.0);
	if (amp <= 0.0) {
		return n_vista;
	}
	h *= amp;
	vec3 dpdx = dFdx(pos_vista);
	vec3 dpdy = dFdy(pos_vista);
	vec3 r1 = cross(dpdy, n_vista);
	vec3 r2 = cross(n_vista, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n_vista - grad);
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
// Color medio de la piel en la textura original (a = 0: sin dato). Con él la piel elegida conserva los
// degradados de la textura (mejillas más cálidas, sombras suaves) en vez de quedar lisa.
uniform vec4 ref_piel = vec4(0.0);
// Metal y rugosidad por píxel (glTF: G = rugosidad, B = metal), de los texturizadores PBR.
uniform sampler2D mapa_mr : hint_default_white, filter_linear_mipmap;
uniform bool usar_mr = false;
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
		vec3 piel = color_piel.rgb;
		if (ref_piel.a > 0.0) {
			// La luz de la textura (relativa a su piel media), aplicada al tono elegido.
			vec3 t = texture(atlas, UV).rgb;
			float k = dot(t, vec3(0.299, 0.587, 0.114)) / max(dot(ref_piel.rgb, vec3(0.299, 0.587, 0.114)), 0.01);
			vec3 matiz = t / max(ref_piel.rgb, vec3(0.01));
			matiz /= max(dot(matiz, vec3(0.333)), 0.01);
			piel = clamp(color_piel.rgb * clamp(k, 0.6, 1.35) * mix(vec3(1.0), matiz, 0.35), 0.0, 1.0);
		}
		c = mix(c, piel, texture(mascara_piel, UV).r);
		gris = dot(c, vec3(0.299, 0.587, 0.114));
	}
	ALBEDO = mix(vec3(gris), c, saturacion);
#ifdef DOBLE_CARA
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
#endif
	NORMAL = normal_tela(NORMAL, VERTEX);
	if (usar_mr) {
		vec3 mr = texture(mapa_mr, UV).rgb;
		ROUGHNESS = clamp(mr.g, 0.12, 1.0);
		METALLIC = mr.b;
	} else {
		ROUGHNESS = 0.8;
		METALLIC = 0.0;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + envolver) / (1.0 + envolver), 0.0, 1.0);
	d = d * d * (3.0 - 2.0 * d); // paso suave entre luz y sombra
	vec3 luz = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += luz * mix(color_sombra.rgb * 0.22, vec3(1.0), d);
	vec3 h = normalize(LIGHT + VIEW);
	if (usar_mr) {
		// Brillo según la rugosidad de cada punto (GGX) y del color del metal donde lo es.
		float a = max(ROUGHNESS * ROUGHNESS, 0.02);
		float a2 = a * a;
		float ndh = max(dot(NORMAL, h), 0.0);
		float q = ndh * ndh * (a2 - 1.0) + 1.0;
		float dist_ggx = a2 / (PI * q * q);
		vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(h, VIEW), 0.0), 5.0);
		SPECULAR_LIGHT += luz * PI * dist_ggx * f * 0.25 * max(ndl, 0.0);
	} else {
		float esp = pow(max(dot(NORMAL, h), 0.0), 12.0);
		SPECULAR_LIGHT += luz * esp * satinado * especular * PI;
	}
	float r = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	SPECULAR_LIGHT += luz * r * borde * especular * max(ndl + 0.4, 0.0);
}
