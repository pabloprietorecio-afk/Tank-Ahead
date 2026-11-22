shader_type spatial;

// Corteza fotográfica (Bark001 de ambientCG, CC0) para los troncos con el paisaje en MEDIO o ALTO.
// U da la vuelta al tronco y V va en metros de altura, así que no se estira en los árboles altos.
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float charred = 0.0;

varying float height_m;

void vertex() {
	height_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 uv = vec2(UV.x * 2.0, height_m * 0.45);
	vec3 color = texture(bark, uv).rgb * tint;
	color = mix(color, vec3(0.04, 0.035, 0.03) + color * 0.08, charred);
	ALBEDO = color;
	NORMAL_MAP = texture(bark_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
