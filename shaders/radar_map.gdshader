shader_type canvas_item;

// Fondo del radar con el mapa táctico (TacticalMap) debajo, girado como el radar: arriba es hacia
// donde mira la torreta. Fuera del círculo, nada.
uniform sampler2D map_tex : filter_linear_mipmap;
uniform vec2 player = vec2(0.0);
uniform float yaw = 0.0;
uniform vec2 origin = vec2(-220.0);
uniform float map_size = 440.0;
uniform float range = 200.0;
uniform float radius_px = 90.0;
uniform vec2 rect_size = vec2(188.0);
uniform float opacity = 0.62;
uniform vec4 background : source_color = vec4(0.0, 0.12, 0.03, 0.55);

void fragment() {
	vec2 p = (UV - 0.5) * rect_size;
	float d = length(p);
	if (d > radius_px) {
		discard;
	}
	vec2 local = p / (radius_px - 6.0) * range;
	float c = cos(-yaw);
	float s = sin(-yaw);
	vec2 offset = vec2(local.x * c - local.y * s, local.x * s + local.y * c);
	vec2 uv = (player + offset - origin) / map_size;
	vec4 m = texture(map_tex, uv);
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float a = m.a * opacity * inside;
	COLOR = vec4(mix(background.rgb, m.rgb, a), background.a + (1.0 - background.a) * a * 0.85);
}
