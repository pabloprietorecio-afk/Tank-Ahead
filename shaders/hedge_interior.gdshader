shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/surface_common.gdshaderinc"

varying vec3 local;
varying vec2 patch_offset;

void vertex() {
	local = VERTEX;
	patch_offset = MODEL_MATRIX[3].xz * 0.19;
}

void fragment() {
	// La coordenada continua evita estirar las hojas al girar el paño en la cresta.
	vec2 p = vec2(local.x + local.z * 0.57, local.y + local.z * 0.81) + patch_offset;
	float thicket = noise4(p * 0.87).r;
	vec4 leaves = noise4(p * vec2(15.0, 20.0));
	float relief = smoothstep(0.31, 0.73, leaves.g * 0.68 + leaves.b * 0.32);
	vec3 olive = mix(vec3(0.033, 0.049, 0.021), vec3(0.085, 0.115, 0.047), relief);
	vec3 shoots = vec3(0.15, 0.17, 0.074);
	float warm = smoothstep(0.49, 0.83, thicket) * relief;
	ALBEDO = mix(olive, shoots, warm * 0.72) * (0.66 + 0.34 * smoothstep(0.1, 1.9, local.y));
	NORMAL = bump_normal(normalize(NORMAL), VERTEX, relief * 0.003 * detail_fade(VERTEX, 6.0, 37.0));
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
}
