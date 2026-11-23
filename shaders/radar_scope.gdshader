shader_type canvas_item;

// Radar en grande (RadarScope): el mapa táctico al alcance del radar, como una mesa de radar que
// se puede inclinar (perspectiva), acercar y desplazar. Fuera del alcance y hacia el borde del
// disco se desvanece poco a poco. Las cuentas de la proyección son las de RadarScope.project().
uniform sampler2D map_tex : filter_linear_mipmap;
uniform vec2 origin = vec2(-220.0);
uniform float map_size = 440.0;
uniform vec2 player = vec2(0.0);
uniform vec2 pan = vec2(0.0);
uniform float yaw = 0.0;
uniform float view_range = 200.0;
uniform float radar_range = 200.0;
uniform float tilt = 0.0;
uniform float depth = 0.6;
uniform vec4 background : source_color = vec4(0.0, 0.1, 0.03, 0.78);
uniform vec3 ring_color : source_color = vec3(0.2, 1.0, 0.33);

void fragment() {
	vec2 sn = UV * 2.0 - 1.0;
	float s = sin(tilt);
	float c = cos(tilt);
	// De la pantalla al plano de la mesa (inversa de la perspectiva).
	float ny = sn.y / (c + sn.y * s * depth);
	float w = 1.0 - ny * s * depth;
	vec2 n = vec2(sn.x * w, ny);
	if (w <= 0.05) {
		discard;
	}
	vec2 local = n * view_range;
	float cy = cos(-yaw);
	float sy = sin(-yaw);
	vec2 offset = vec2(local.x * cy - local.y * sy, local.x * sy + local.y * cy) + pan;
	vec2 world = player + offset;
	float dist = length(offset);
	// Se desvanece al acercarse al alcance del radar y al borde del disco que se ve.
	float fade = (1.0 - smoothstep(radar_range * 0.72, radar_range, dist)) * (1.0 - smoothstep(0.78, 1.0, length(n)));
	if (fade <= 0.001) {
		discard;
	}
	vec4 m = texture(map_tex, (world - origin) / map_size);
	vec3 color = mix(background.rgb, m.rgb, m.a * 0.85);
	// Anillos cada 50 m alrededor del tanque.
	float ring = 1.0 - smoothstep(0.0, 1.2 * view_range / 200.0, abs(mod(dist + 25.0, 50.0) - 25.0));
	color = mix(color, ring_color, ring * 0.35);
	COLOR = vec4(color, (background.a + (1.0 - background.a) * m.a * 0.6) * fade);
}
