shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;

// Hélice girando: a 2.000 o 3.000 vueltas por minuto no se ven las palas, solo un disco
// borroso, más denso hacia el buje, con el anillo de las puntas pintadas (amarillas en los
// aliados) y alguna «pala fantasma» que va y viene, como en las películas de la época.
uniform int blades = 3;
uniform vec4 tip_color : source_color = vec4(0.95, 0.78, 0.1, 1.0);

varying vec2 p;

void vertex() {
	p = VERTEX.xy;
}

void fragment() {
	float r = length(p);
	float a = atan(p.y, p.x);
	float ghost = pow(abs(cos((a * float(blades) - TIME * 5.0) * 0.5)), 24.0);
	float tip = step(0.9, r) * tip_color.a;
	ALBEDO = mix(vec3(0.07, 0.07, 0.07), tip_color.rgb, tip);
	ALPHA = (0.16 + 0.12 * ghost + 0.1 * tip) * mix(1.0, 0.7, r) * (1.0 - smoothstep(0.94, 1.0, r));
	ROUGHNESS = 0.6;
}
