shader_type spatial;

#include "res://shaders/surface_common.gdshaderinc"

uniform vec3 oxide : source_color = vec3(0.52, 0.26, 0.14);
varying vec3 hull_pos;
varying float deck_facing;

void vertex() {
	hull_pos = VERTEX;
	deck_facing = abs(NORMAL.y);
}

void fragment() {
	// Vertex colors in this mesh are authored in sRGB; match StandardMaterial3D.
	vec3 srgb = COLOR.rgb;
	vec3 linear_rgb = mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), srgb));
	vec3 base = OUTPUT_IS_SRGB ? srgb : linear_rgb;
	vec2 panel = vec2(hull_pos.x + hull_pos.z * 0.23, hull_pos.y + hull_pos.z * 0.19);
	vec4 cloud = noise4(panel * vec2(0.85, 1.5));
	vec4 runs = noise4(panel * vec2(8.7, 0.9) + 12.0);
	float stain = smoothstep(0.60, 0.86, cloud.r * 0.52 + runs.g * 0.48);
	float wet_edge = 1.0 - smoothstep(0.03, 0.34, abs(hull_pos.y - 0.18 + (cloud.b - 0.5) * 0.17));
	float plating = max(groove(panel.x * 0.32 + floor(hull_pos.y * 1.05) * 0.49, 0.012), groove(hull_pos.y * 1.05, 0.013));
	float side = 1.0 - smoothstep(0.38, 0.86, deck_facing);
	vec3 painted = base * (0.91 + 0.16 * cloud.g - side * (0.13 * plating + 0.20 * wet_edge));
	ALBEDO = mix(painted, oxide, side * stain * 0.41);
	ROUGHNESS = 0.80 + 0.13 * stain - 0.08 * wet_edge;
	SPECULAR = 0.25;
}
