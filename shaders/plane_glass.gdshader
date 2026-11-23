shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

#include "res://shaders/surface_common.gdshaderinc"

// Cristal de cabinas, morros acristalados y torretas: casi transparente de frente y espejo de
// canto, con su armazón (cuadernas y largueros) del color del avión. `framed` = 0 para las
// cúpulas de burbuja, que solo tienen el marco del parabrisas y el de abajo.
uniform vec3 frame_color : source_color = vec3(0.3, 0.33, 0.25);
uniform float framed = 1.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	float frame = 1.0 - smoothstep(0.06, 0.16, n.y + 0.04);
	if (framed > 0.5) {
		frame = max(frame, groove(lp.z / 0.42, 0.045));
		frame = max(frame, groove(atan(lp.y, lp.x) / 6.2831 * 8.0, 0.04) * step(n.z, 0.6));
	} else {
		// Solo el arco del parabrisas.
		frame = max(frame, smoothstep(-0.55, -0.62, n.z) * (1.0 - smoothstep(-0.8, -0.86, n.z)));
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.04, 0.06, 0.07), frame_color, frame);
	ALPHA = mix(0.3 + 0.55 * fresnel, 1.0, frame);
	ROUGHNESS = mix(0.04, 0.65, frame);
	SPECULAR = mix(0.9, 0.5, frame);
}
