shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Zona RECTANGULAR de una salva naval: borde de trazos, velo tenue y marco interior
// que se cierra como cuenta atrás. Rectángulo para no confundirla con el cerco
// circular del bombardeo aéreo.

uniform vec3 color : source_color = vec3(1.0, 0.1, 0.05);
uniform float progress = 0.0;
uniform float alert = 1.0;

float frame(vec2 q, float inset, float width) {
	vec2 d = abs(q) - (vec2(1.0) - inset);
	float edge = max(d.x, d.y);
	return 1.0 - smoothstep(width, width + 0.012, abs(edge));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float dashes = step(0.4, fract((q.x + q.y) * 7.0 + TIME * 0.4));
	float rim = frame(q, 0.015, 0.018) * (0.55 + 0.45 * dashes);
	float closing = frame(q, 0.03 + progress * 0.9, 0.012);
	float inside = step(max(abs(q.x), abs(q.y)), 1.0);
	float veil = inside * (0.08 + 0.12 * alert);
	ALBEDO = color;
	ALPHA = clamp(max(max(rim * 0.95, closing * 0.85), veil), 0.0, 1.0);
}
