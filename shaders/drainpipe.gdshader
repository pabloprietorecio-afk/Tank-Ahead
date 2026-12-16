shader_type spatial;
#include "res://shaders/surface_common.gdshaderinc"

global uniform sampler2D photo_concrete;
global uniform float scenery_photo;
varying vec3 pipe_pos;

void vertex() {
	pipe_pos = VERTEX;
}

void fragment() {
	// Los tubos se apilan con el eje en X. El barro sube desde el suelo y el agua
	// deja regueros verticales en el costado, distintos en cada pieza.
	vec2 p = vec2(pipe_pos.x + pipe_pos.z * 0.39, pipe_pos.y + pipe_pos.z * 0.54);
	float clouds = fbm(p * 2.8);
	float runs = noise4(vec2(pipe_pos.x * 8.0 + pipe_pos.z, pipe_pos.y * 1.2)).g;
	float damp = smoothstep(0.47, 0.76, 0.53 * clouds + 0.47 * runs);
	float mud = (1.0 - smoothstep(0.06, 0.45, pipe_pos.y + (clouds - 0.5) * 0.44)) * smoothstep(0.28, 0.64, clouds);
	float grain = noise4(p * 36.0).b - 0.5;
	float near_detail = detail_fade(VERTEX, 9.0, 38.0);
	float aggregate = 0.0;
	if (scenery_photo > 0.0) {
		aggregate = (dot(texture(photo_concrete, UV * 0.85 + pipe_pos.z * 0.16).rgb, vec3(0.3333)) - 0.5) * scenery_photo;
	}
	vec3 cement = vec3(0.31, 0.33, 0.35) * (0.78 + clouds * 0.46 + aggregate * 1.15 + grain * near_detail * 0.26);
	cement = mix(cement, cement * vec3(0.43, 0.46, 0.47), damp);
	ALBEDO = mix(cement, vec3(0.115, 0.093, 0.074), mud * 0.76);
	// La coordenada longitudinal continúa desde la boca por la pared interior.
	float inside = smoothstep(4.0, 4.65, UV.y) * (1.0 - smoothstep(7.23, 7.88, UV.y));
	AO = 1.0 - inside * 0.72;
	ALBEDO *= 1.0 - inside * 0.30;
	ROUGHNESS = 0.96 - damp * 0.10;
	NORMAL = bump_normal(normalize(NORMAL), VERTEX, near_detail * (grain * 0.0028 + aggregate * 0.007));
}
