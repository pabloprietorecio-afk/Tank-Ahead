shader_type canvas_item;

// Máscara de prismáticos: dos círculos solapados, el resto oscuro.
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform float radius_x = 200.0;

void fragment() {
	vec2 p = UV * screen_size;
	vec2 c = screen_size * 0.5;
	float r = screen_size.y * 0.46;
	// Conserva el centro y la altura de la óptica; ajusta la anchura al margen
	// que deja el HUD para el zoom, también en una tableta de formato 4:3.
	p.x = c.x + (p.x - c.x) * r / max(radius_x, 1.0);
	float d1 = length(p - (c - vec2(r * 0.55, 0.0)));
	float d2 = length(p - (c + vec2(r * 0.55, 0.0)));
	float d = min(d1, d2) - r;
	float mask = smoothstep(-12.0, 4.0, d);
	COLOR = vec4(0.0, 0.0, 0.0, mask * 0.96);
}
