shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://shaders/surface_common.gdshaderinc"

// Espigas de un trigal (paisaje MEDIO o ALTO): una tarjeta con una mata de trigo cada ~0,6 m de
// hilera, girada siempre hacia la cámara (solo alrededor del eje vertical), que asoma por encima
// de la masa del trigal. Se mece con olas de viento que cruzan el campo (las mismas que aclaran la
// masa en textured_fill, patrón 9) y se tumba donde ha pasado un tanque: lee el mismo mapa de lo
// pisado que la masa (CropTrample) y, ahí, desaparece (queda la paja tumbada de la masa).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut = 0.4;
uniform sampler2D trample : filter_linear, repeat_disable, hint_default_black;
uniform vec2 trample_size = vec2(0.0);
uniform float trample_height = 0.1;
uniform vec3 trample_color : source_color = vec3(0.5, 0.42, 0.25);
uniform float trample_rows = 0.0;
uniform float trample_spread = 1.0;
// Hacia dónde sopla el viento y cuánto dobla las espigas (m en la punta).
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float wind_bend = 0.22;

varying float crushed;
varying float gust;
varying float ear_height;

// Ola de viento en un punto del mundo (0..1): bandas anchas que cruzan el campo.
float wind_wave(vec2 p) {
	float along = dot(p, normalize(wind_dir));
	float across = dot(p, vec2(-wind_dir.y, wind_dir.x));
	float w = sin(along * 0.16 - TIME * 1.7 + noise(vec2(across * 0.05, along * 0.02)) * 4.0) * 0.5 + 0.5;
	return w * w;
}

void vertex() {
	// UV2.x: el pie de la tarjeta (0) o la punta (1); UV2.y: su borde izquierdo (0) o derecho (1).
	// El pie de la tarjeta y su media anchura van en el CUSTOM0 de la malla.
	vec3 center = CUSTOM0.xyz;
	ear_height = UV2.x;
	crushed = 0.0;
	if (trample_size.x > 0.0) {
		crushed = textureLod(trample, center.xz / trample_size + 0.5, 0.0).r;
	}
	vec3 world_center = (MODEL_MATRIX * vec4(center, 1.0)).xyz;
	// Girar la tarjeta hacia la cámara alrededor de la vertical.
	vec3 to_cam = CAMERA_POSITION_WORLD - world_center;
	vec2 flat_dir = normalize(to_cam.xz + vec2(0.0001));
	vec3 right_w = vec3(flat_dir.y, 0.0, -flat_dir.x);
	vec3 right = normalize((inverse(MODEL_MATRIX) * vec4(right_w, 0.0)).xyz);
	float half_w = CUSTOM0.w;
	vec3 offset = right * (UV2.y - 0.5) * 2.0 * half_w;
	float tall = VERTEX.y - center.y;
	gust = wind_wave(world_center.xz);
	vec3 bend = vec3(wind_dir.x, 0.0, wind_dir.y) * (wind_bend * (0.35 + gust) + sin(TIME * 3.1 + world_center.x * 1.7) * 0.03);
	vec3 pos = center + offset + vec3(0.0, tall, 0.0) + bend * ear_height * ear_height;
	pos.y = center.y + (pos.y - center.y) * mix(1.0, trample_height, crushed) - crushed * 0.6;
	VERTEX = pos;
	NORMAL = normalize(vec3(0.0, 0.6, 0.0) + (inverse(MODEL_MATRIX) * vec4(flat_dir.x, 0.0, flat_dir.y, 0.0)).xyz);
}

void fragment() {
	vec4 ear = texture(atlas, UV);
	vec2 texels = UV * vec2(textureSize(atlas, 0));
	float lod = max(0.0, log2(max(length(dFdx(texels)), length(dFdy(texels)))));
	float alpha = ear.a * (1.0 + lod * 0.35) * (1.0 - crushed);
	vec3 color = ear.rgb * tint * mix(0.55, 1.0, ear_height);
	// El viento tumba un poco las espigas y enseña su cara más clara: la ola se ve pasar.
	color *= 0.9 + gust * 0.22;
	ALBEDO = color;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = texels;
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
	BACKLIGHT = color * 0.45;
}
