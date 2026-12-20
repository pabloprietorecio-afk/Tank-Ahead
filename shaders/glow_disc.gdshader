shader_type spatial;
// Charco de luz falso bajo una farola: disco aditivo con caída radial.
// Sin luz real: ambienta la noche sin coste de iluminación por píxel.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.48, 1.0);
uniform float strength = 0.32;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float alpha = strength * pow(clamp(1.0 - d, 0.0, 1.0), 1.8);
	ALBEDO = tint.rgb;
	ALPHA = alpha;
}
