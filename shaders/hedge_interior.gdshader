shader_type spatial;
render_mode cull_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;
varying vec3 direction;

void vertex() {
	local = VERTEX;
	direction = NORMAL;
}

void fragment() {
	// Dos capas de hoja a distinta profundidad. La luz entra por los huecos
	// entre grupos y deja ver hojas más oscuras dentro de la mata.
	vec2 p = abs(direction.x) > 0.8 ? local.zy : vec2(local.x, local.y + local.z * clamp(direction.y, -0.8, 0.8));
	vec4 front = texture(leaves, p * 0.82);
	vec4 back = texture(leaves, vec2(p.x * 0.47 - p.y * 0.28, p.x * 0.28 + p.y * 0.47) + 0.31);
	float outer = smoothstep(0.15, 0.65, front.a);
	float inner = smoothstep(0.12, 0.62, back.a);
	vec3 sheltered = mix(vec3(0.019, 0.021, 0.010), back.rgb * vec3(0.29, 0.33, 0.19), inner);
	ALBEDO = mix(sheltered, front.rgb * vec3(0.57, 0.57, 0.36), outer);
	// El núcleo es opaco. Solo los ramilletes exteriores recortan la silueta.
	ROUGHNESS = 0.93;
	SPECULAR = 0.15;
}
