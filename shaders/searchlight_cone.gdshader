shader_type spatial;
// Haz de foco nocturno: cono translúcido aditivo que se apaga con la distancia.
// Sin luz ni sombras: es solo el volumen visible del haz (el SpotLight3D sin
// sombras pone la mancha en el suelo). UV.y va de la boca ancha a la estrecha.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.74, 1.0);
uniform float strength = 0.20;

void fragment() {
	// Más denso junto a la lente, desvanecido al llegar a la orilla.
	float along = UV.y;
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Borde difuminado (fresnel suave), caída con la distancia y sin tapa dura
	// ni en la lente ni al final del haz: nada de bloque amarillo.
	float alpha = strength * pow(along, 2.3) * pow(smoothstep(0.0, 0.85, edge), 1.6)
		* smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.96, 1.0, along) * 0.55);
	ALBEDO = tint.rgb;
	ALPHA = alpha;
}
