shader_type spatial;
// Haz de foco nocturno: cono translúcido aditivo que se apaga con la distancia.
// Sin luz ni sombras: es solo el volumen visible del haz (el SpotLight3D sin
// sombras pone la mancha en el suelo). UV.y va de la boca ancha a la estrecha.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.74, 1.0);
uniform float strength = 0.34;

void fragment() {
	// Más denso junto a la lente, desvanecido al llegar a la orilla.
	float along = UV.y;
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float alpha = strength * pow(along, 1.6) * smoothstep(0.0, 0.35, edge);
	ALBEDO = tint.rgb;
	ALPHA = alpha;
}
