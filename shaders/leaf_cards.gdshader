shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Copa de árbol hecha de ramilletes: cada tarjeta lleva una de las cuatro celdas del atlas de
// hojas (fotos CC0, ver assets/textures/LICENSE.txt). La normal de cada tarjeta sale del centro
// de la copa (`Scenery.leaf_crown_mesh`), así que la copa se ilumina como un volumen redondo y
// no como un puñado de cartas; COLOR.r es la oclusión (más oscuro dentro y abajo).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
// Cuánto se mecen con el viento (m por m de altura sobre el tronco).
uniform float sway = 0.04;
uniform float alpha_cut = 0.42;
// 0 = viva, 1 = calcinada (las hojas que quedan, negras y escasas).
uniform float charred = 0.0;

varying vec3 ao;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = world.x * 0.21 + world.z * 0.17;
	float lift = max(VERTEX.y + 0.5, 0.0);
	vec3 wind = vec3(sin(TIME * 1.3 + phase + VERTEX.x * 2.0), 0.0, cos(TIME * 1.05 + phase * 1.3 + VERTEX.z * 2.0));
	// Temblor fino de cada ramillete además del vaivén de la copa entera.
	wind += vec3(sin(TIME * 4.7 + VERTEX.y * 9.0 + phase), sin(TIME * 5.3 + VERTEX.x * 7.0), 0.0) * 0.25;
	VERTEX += wind * sway * lift;
	ao = COLOR.rgb;
}

void fragment() {
	vec4 leaf = texture(atlas, UV);
	// A lo lejos los mipmaps adelgazan el alfa y la copa se quedaría rala: se compensa.
	vec2 texels = UV * vec2(textureSize(atlas, 0));
	float lod = max(0.0, log2(max(length(dFdx(texels)), length(dFdy(texels)))));
	float alpha = leaf.a * (1.0 + lod * 0.32);
	// Las tarjetas vistas de canto se estiran en rayas: se desvanecen.
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	alpha *= smoothstep(0.12, 0.38, abs(dot(flat_n, VIEW)));
	vec3 color = leaf.rgb * tint * mix(vec3(0.42), vec3(1.0), ao);
	color = mix(color, vec3(0.05, 0.045, 0.04) * (0.6 + leaf.g * 0.8), charred);
	alpha *= 1.0 - charred * 0.45;
	ALBEDO = color;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = texels;
	ROUGHNESS = 0.78;
	SPECULAR = 0.28;
	// Luz que atraviesa las hojas a contraluz.
	BACKLIGHT = color * 0.55 * (1.0 - charred);
}
