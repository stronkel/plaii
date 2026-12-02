// Material de vinilo mate para los Piips (renderer Compatibility).
// Con atlas: recolorea hasta 4 celdas (8×4) conservando el degradado del paquete.
// Sin atlas: usa el color de vértice (zonas pintadas por hueso).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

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
uniform float rugosidad = 0.8;
uniform float borde = 0.35;

vec3 tinte(vec3 c, vec2 cel, vec2 objetivo, vec4 nuevo, vec4 ref) {
	if (cel == objetivo) {
		// Mismo degradado, otro color: escala por la luminancia relativa a la del color de referencia.
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		float lr = max(dot(ref.rgb, vec3(0.299, 0.587, 0.114)), 0.01);
		return clamp(nuevo.rgb * (l / lr), 0.0, 1.0);
	}
	return c;
}

void fragment() {
	vec3 c;
	if (usar_atlas) {
		c = texture(atlas, UV).rgb;
		vec2 cel = floor(UV * vec2(8.0, 4.0));
		c = tinte(c, cel, celda_0, color_0, ref_0);
		c = tinte(c, cel, celda_1, color_1, ref_1);
		c = tinte(c, cel, celda_2, color_2, ref_2);
		c = tinte(c, cel, celda_3, color_3, ref_3);
	} else {
		c = COLOR.rgb;
	}
	ALBEDO = c;
	ROUGHNESS = rugosidad;
	METALLIC = 0.0;
	RIM = borde;
	RIM_TINT = 0.6;
}
