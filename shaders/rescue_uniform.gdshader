shader_type spatial;
render_mode cull_back;
varying vec3 garment;
void vertex() {
	garment = VERTEX;
}
void fragment() {
	vec3 pos = garment * 115.;
	float weave = sin(pos.y * 1.7) * cos((pos.x + pos.z) * 2.4);
	float broad = sin(garment.y * 12. + garment.x * 17.) * cos(garment.z * 16.);
	float cloth = 1. - smoothstep(.16, .31, COLOR.r - COLOR.g);
	float fade = 1. - smoothstep(.25, 1.3, length(fwidth(pos)));
	vec3 base = OUTPUT_IS_SRGB ? max(1.055 * pow(COLOR.rgb, vec3(1.0/2.4)) - 0.055, vec3(0.0)) : COLOR.rgb;
	ALBEDO = base * (.98 + cloth * (.025 * weave * fade + .035 * broad));
	ROUGHNESS = .87;
}
