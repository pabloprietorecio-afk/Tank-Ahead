shader_type spatial;
// Mar del fondo, versión barata: una sola lectura de ruido (dos canales hacen
// de oleaje y rizado), sin especular y con rompientes solo junto a la orilla.
// Mirar hacia el buque llenaba media pantalla con este shader por píxel.
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/surface_common.gdshaderinc"

// UV.y = 0 en la playa, 1 mar adentro.
uniform vec3 deep_color : source_color = vec3(0.07, 0.19, 0.3);
uniform vec3 shore_color : source_color = vec3(0.22, 0.42, 0.44);
// Metros de mar somero junto a la playa.
uniform float shelf = 120.0;
uniform float reach = 2400.0;
// Calm tidal water inside the port, blended with the same sea at the mouth.
uniform bool working_basin = false;
uniform float basin_mouth_z = 0.0;
// Reloj de las olas (Ambience): las rompientes llegan a la orilla al compás del golpe que suena.
global uniform float surf_clock;
uniform float surf_period = 7.0;
uniform float surf_wavelength = 40.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float out_m = working_basin ? max(0.0, basin_mouth_z - p.y) : UV.y * reach;
	float t = TIME * 0.35;
	// Una sola muestra: el canal R es el oleaje largo y el G el rizado corto.
	vec4 n = noise4(vec2(p.x * 0.055 + t * 0.25, p.y * 0.055 - t));
	float swell = n.r;
	float chop = n.g;
	float shallow = 1.0 - smoothstep(0.0, shelf, out_m + (swell - 0.5) * 30.0);
	vec3 color = mix(deep_color, shore_color, shallow);
	color *= 0.86 + swell * 0.2 + chop * 0.1;
	float foam = 0.0;
	// Rompientes y borreguillos solo donde se ven: cerca de la orilla.
	if (out_m < shelf * 0.75) {
		float crest = fract((out_m - 22.0 + (swell - 0.5) * 6.0) / surf_wavelength + surf_clock / surf_period);
		foam = smoothstep(0.82, 0.97, 1.0 - min(crest, 1.0 - crest) * 6.0)
			* (1.0 - smoothstep(0.0, shelf * 0.6, out_m)) * 0.8;
	}
	if (out_m < 700.0) {
		foam += smoothstep(0.78, 0.84, chop * 0.6 + swell * 0.4) * 0.22
			* (1.0 - smoothstep(300.0, 700.0, out_m));
	}
	if (working_basin) {
		float inland = smoothstep(0.0, 35.0, p.y - basin_mouth_z);
		color = mix(color, mix(deep_color, shore_color, 0.56) * (0.89 + chop * 0.19), inland);
		foam *= 1.0 - inland * 0.85;
	}
	color = mix(color, vec3(0.86, 0.9, 0.9), clamp(foam, 0.0, 1.0));
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
