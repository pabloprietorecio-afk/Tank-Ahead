shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

#include "res://shaders/surface_common.gdshaderinc"

// Rompiente en la orilla (paisaje MEDIO o ALTO): una franja a lo largo de toda la playa, de 14 m
// sobre la arena a 22 m mar adentro. En cada ola (`period` segundos, reloj `surf_clock` que lleva
// Ambience, el mismo que marca el golpe de ola que suena):
//  1. la ola rota llega como una banda de espuma (las mismas líneas que pinta el mar más allá),
//  2. sube por la arena como una lámina de agua con el borde de espuma, más o menos según su
//     tamaño (`surf_size`),
//  3. y se retira dejando la arena mojada, oscura y brillante.
// La espuma es una foto CC0 (Foam002 de ambientCG) en blanco y negro.
global uniform float surf_clock;
global uniform float surf_size;
global uniform sampler2D photo_foam;

// Hacia dónde queda el mar y a qué distancia del centro está la orilla.
uniform vec2 sea_dir = vec2(0.0, 1.0);
uniform float shore = 262.0;
uniform float period = 7.0;
uniform float wavelength = 40.0;
uniform vec3 water_color : source_color = vec3(0.3, 0.38, 0.36);
uniform vec3 wet_sand : source_color = vec3(0.16, 0.14, 0.11);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float s = dot(p, sea_dir) - shore;
	float along = dot(p, vec2(-sea_dir.y, sea_dir.x));
	float cycle = floor(surf_clock / period);
	float phase = fract(surf_clock / period);
	// La orilla no es una regla: la ola entra antes por unos sitios que por otros.
	float wobble = (noise(vec2(along * 0.03, cycle * 1.7)) - 0.5) * 7.0 + (noise(vec2(along * 0.11, 3.0)) - 0.5) * 2.5;
	float size = surf_size;
	float arrive = 22.0 / wavelength;
	float run_end = arrive + 0.15;
	float runup = -(3.5 + 9.0 * size);
	float front;
	float spent = 0.0;
	if (phase < arrive) {
		front = 22.0 - phase * wavelength;
	} else if (phase < run_end) {
		float k = (phase - arrive) / (run_end - arrive);
		front = runup * (1.0 - (1.0 - k) * (1.0 - k));
	} else {
		float k = (phase - run_end) / (1.0 - run_end);
		front = mix(runup, 4.0, k * k);
		spent = k;
	}
	front += wobble * (phase < arrive ? 0.4 : 1.0);
	float behind = s - front;

	// Espuma: hilo grueso en el frente y encaje que se deshace hacia atrás.
	vec2 drift = vec2(0.0, surf_clock * 0.015);
	float lace = texture(photo_foam, p / 7.0 + drift).r * 0.65 + texture(photo_foam, p / 2.9 + vec2(0.37, 0.11) - drift).r * 0.35;
	float band = mix(6.5, 3.0, smoothstep(arrive, 1.0, phase));
	float edge = smoothstep(-0.25, 0.35, behind) * (1.0 - smoothstep(0.3, band, behind));
	float trail = smoothstep(0.0, 0.5, behind) * (1.0 - smoothstep(band, band * 2.6, behind));
	float foam = edge * smoothstep(0.42, 0.7, lace + (1.0 - behind / band) * 0.22);
	foam = max(foam, trail * smoothstep(0.62, 0.85, lace) * 0.75);
	foam *= mix(0.55, 1.0, size) * (1.0 - spent * 0.75);

	// Lámina de agua sobre la arena mientras sube y baja la ola.
	float sheet = step(s, 0.0) * smoothstep(-0.2, 0.8, behind) * (1.0 - spent * 0.4);
	// Arena mojada: hasta donde llegan las olas grandes, más oscura cuanto más cerca del agua.
	float wet = step(s, 0.0) * smoothstep(-14.0 + wobble, -3.0, s);
	// Mar adentro de la orilla la franja solo pone la espuma (el agua ya la pinta el mar).
	float sea_side = step(0.0, s);

	vec3 color = wet_sand;
	float alpha = wet * 0.6 * (1.0 - sea_side);
	color = mix(color, water_color, sheet);
	alpha = mix(alpha, 0.5, sheet);
	color = mix(color, vec3(0.9, 0.93, 0.93) * (0.85 + lace * 0.15), foam);
	alpha = mix(alpha, 0.96, foam);
	// A lo lejos se desvanece (centellearía).
	alpha *= 1.0 - smoothstep(260.0, 520.0, length(VERTEX));
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.3, 0.06, sheet), 0.85, foam);
	SPECULAR = 0.5;
}
