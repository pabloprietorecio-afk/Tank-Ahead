shader_type sky;

// Superficies amplias de luz para los reflejos de la pintura y del acero.
void sky() {
	vec3 direction = normalize(EYEDIR);
	float key = pow(max(dot(direction, normalize(vec3(0.48, 0.82, -0.31))), 0.0), 14.0);
	float fill = pow(max(dot(direction, normalize(vec3(-0.88, 0.44, -0.17))), 0.0), 20.0);
	float rim = pow(max(dot(direction, normalize(vec3(-0.25, 0.57, 0.78))), 0.0), 32.0);
	COLOR = vec3(0.11, 0.12, 0.13) + key * vec3(2.4, 2.28, 2.10)
		+ fill * vec3(0.68, 0.76, 0.88) + rim * vec3(1.3, 1.44, 1.6);
}
