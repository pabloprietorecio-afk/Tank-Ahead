shader_type spatial;
render_mode cull_back;

#include "res://shaders/surface_common.gdshaderinc"

// Mar del fondo: un plano fuera del campo. Oleaje a dos escalas, más claro y con rompiente
// junto a la orilla (UV.y = 0 en la playa, 1 mar adentro).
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
	float swell = noise4(vec2(p.x * 0.012 + t * 0.2, p.y * 0.03 - t)).r;
	float chop = noise4(p * 0.09 + vec2(t * 0.7, -t * 0.4)).g;
	float shallow = 1.0 - smoothstep(0.0, shelf, out_m + (swell - 0.5) * 30.0);
	vec3 color = mix(deep_color, shore_color, shallow);
	color *= 0.86 + swell * 0.2 + chop * 0.1;
	// Rompientes: líneas de espuma que llegan a la playa, y borreguillos mar adentro.
	// Una rompiente cada `surf_wavelength` m que avanza hacia la playa: llega a 22 m de la orilla
	// al empezar cada ola y a la orilla en el 55 % del ciclo (ver surf.gdshader).
	float crest = fract((out_m - 22.0 + (swell - 0.5) * 6.0) / surf_wavelength + surf_clock / surf_period);
	float surf = smoothstep(0.82, 0.97, 1.0 - min(crest, 1.0 - crest) * 6.0) * (1.0 - smoothstep(0.0, shelf * 0.6, out_m));
	float caps = smoothstep(0.74, 0.8, chop * 0.6 + swell * 0.4) * 0.35 * (1.0 - smoothstep(300.0, 900.0, out_m));
	if (working_basin) {
		float inland = smoothstep(0.0, 35.0, p.y - basin_mouth_z);
		color = mix(color, mix(deep_color, shore_color, 0.56) * (0.89 + chop * 0.19), inland);
		surf *= 1.0 - inland;
		caps *= mix(1.0, 0.32, inland);
	}
	color = mix(color, vec3(0.86, 0.9, 0.9), clamp(surf * 0.8 + caps, 0.0, 1.0));
	ALBEDO = color;
	ROUGHNESS = 0.25 + surf * 0.5;
	SPECULAR = 0.4;
}
