shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform bool lens_halo = false;
varying float transmission;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(-MODEL_MATRIX[2].xyz);
	vec3 to_eye = CAMERA_POSITION_WORLD - origin;
	float facing = dot(axis, normalize(to_eye));
	transmission = exp(-0.02 * length(to_eye));
	if (lens_halo) {
		transmission *= smoothstep(0.5, 0.97, facing);
		vec3 eye_offset = INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(origin + eye_offset, 1.0);
	} else {
		// Corte longitudinal de la luz dispersada, orientado hacia el observador.
		vec3 across = cross(axis, normalize(to_eye));
		across /= max(length(across), 0.001);
		float reach = length(MODEL_MATRIX[2].xyz);
		float along = UV.y * reach;
		float radius = 0.15 + along * 0.19;
		vec3 at = origin + axis * along + across * ((UV.x * 2.0 - 1.0) * radius);
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	}
}

void fragment() {
	float density;
	if (lens_halo) {
		float r = length(UV * 2.0 - 1.0);
		density = exp(-9.0 * r * r) * (1.0 - smoothstep(0.7, 1.0, r));
	} else {
		float edge = abs(UV.x * 2.0 - 1.0);
		density = 0.37 * exp(-3.0 * UV.y) * (1.0 - smoothstep(0.0, 1.0, edge)) * (1.0 - smoothstep(0.76, 1.0, UV.y));
	}
	ALBEDO = vec3(1.0, 0.83, 0.57);
	ALPHA = density * transmission;
}
