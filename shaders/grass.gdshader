shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Hierba en 3D alrededor de la cámara (paisaje ALTO, GrassField): una mata (dos tarjetas en
// cruz con el atlas `grass_atlas.png`) por celda de una rejilla que acompaña a la cámara. Cada
// celda del mundo tiene siempre la misma mata (sale de su posición), así que al moverse la
// rejilla la hierba no «baila». `ground_map` dice dónde crece (R: 0 en ríos, caminos, playa,
// trigales…) y a qué altura está el suelo (G, en las lomas). Se aplasta bajo los tanques y se
// desvanece hacia el borde de la rejilla.
#include "res://shaders/front_cover.gdshaderinc"
uniform int biome = 0;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform vec2 map_origin = vec2(-210.0);
uniform float map_size = 420.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float radius = 17.0;
uniform float spacing = 0.75;
uniform float tall_min = 0.25;
uniform float tall_max = 0.6;
uniform bool meadow = false;
varying float sun_dried;
uniform float alpha_cut = 0.42;
// Tanques cercanos: xy = posición, z = radio de lo que aplastan.
uniform vec4 tanks[8];
uniform int tank_count = 0;


float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 cell = floor(origin.xz / spacing + 0.5);
	float r1 = hash12(cell);
	float r2 = hash12(cell + 17.31);
	float r3 = hash12(cell + 41.7);
	float r4 = hash12(cell + 73.1);
	vec2 jitter = (vec2(r1, r2) - 0.5) * spacing * 0.9;
	vec2 world = cell * spacing + jitter;
	vec2 muv = (world - map_origin) / map_size;
	vec2 ground = textureLod(ground_map, muv, 0.0).rg;
	float inside = step(0.0, muv.x) * step(muv.x, 1.0) * step(0.0, muv.y) * step(muv.y, 1.0);
	float grow = smoothstep(0.55, 0.9, ground.r) * inside;
	float dist = length(world - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(radius * 0.55, radius, dist);
	float tall = mix(tall_min, tall_max, r3) * grow * fade * step(0.12, r4);
	sun_dried = 0.0;
	if (biome > 0) {
		float cover = front_cover(world);
		float clusters = smoothstep(biome == 1 ? 0.48 : 0.20, 0.78, cover);
		tall *= clusters * mix(0.55, 1.2, r2);
		sun_dried = mix(0.90, 0.32, cover);
	} else if (meadow) {
		vec2 patch = world * 0.19;
		vec2 grid = floor(patch);
		vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(patch));
		float density = mix(mix(hash12(grid), hash12(grid + vec2(1, 0)), w.x),
			mix(hash12(grid + vec2(0, 1)), hash12(grid + vec2(1, 1)), w.x), w.y);
		tall *= mix(0.22, 1.48, smoothstep(0.22, 0.82, density));
		sun_dried = (1.0 - density) * (0.4 + 0.4 * r2);
	}
	for (int i = 0; i < tank_count; i++) {
		float d = length(world - tanks[i].xy);
		tall *= mix(0.08, 1.0, smoothstep(tanks[i].z * 0.7, tanks[i].z * 1.15, d));
	}
	float angle = r1 * 6.2831;
	vec2 cs = vec2(cos(angle), sin(angle));
	vec3 v = VERTEX * vec3(tall * 1.4, tall, tall * 1.4);
	if (meadow) {
		v.xz += vec2(r2 - 0.5, r3 - 0.5) * tall * VERTEX.y * 0.72;
	}
	v.xz = vec2(v.x * cs.x - v.z * cs.y, v.x * cs.y + v.z * cs.x);
	// Viento: rachas que doblan las puntas.
	float gust = sin(TIME * 1.9 + world.x * 0.35 + world.y * 0.25) * 0.5 + 0.5;
	v.xz += vec2(0.8, 0.6) * VERTEX.y * VERTEX.y * tall * (0.12 + gust * 0.25);
	VERTEX = v + vec3(world.x - origin.x, ground.g, world.y - origin.z);
	NORMAL = meadow ? normalize(vec3(NORMAL.x * cs.x - NORMAL.z * cs.y, NORMAL.y, NORMAL.x * cs.y + NORMAL.z * cs.x)) : vec3(0.0, 1.0, 0.0);
	// Una de las cuatro matas del atlas (en la malla, UV.y = 1 al pie y 0 en la punta).
	float which = floor(r4 * 4.0);
	UV = UV * 0.5 + vec2(mod(which, 2.0), floor(which / 2.0)) * 0.5;
}

void fragment() {
	vec4 tuft = texture(atlas, UV);
	// La luz, como si la mata mirara hacia arriba, por las dos caras.
	vec3 sky_normal = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = meadow ? normalize(mix(sky_normal, FRONT_FACING ? NORMAL : -NORMAL, 0.65)) : sky_normal;
	// Altura dentro de la mata (0 al pie, 1 en la punta), sacada de la UV de su celda del atlas.
	float up = clamp(1.0 - fract(UV.y * 2.0 - 0.0005), 0.0, 1.0);
	ALBEDO = tuft.rgb * tint * mix(0.6, 1.1, up);
	// Un poco de luz propia: a la sombra de los árboles, las matas no se quedan negras.
	ALBEDO *= mix(vec3(1.0), vec3(1.35, 0.86, 0.67), sun_dried);
	if (biome > 0) {
		float luma = dot(ALBEDO, vec3(0.30, 0.59, 0.11));
		ALBEDO = mix(ALBEDO, luma * vec3(1.32, 1.19, 0.87), sun_dried * (0.32 + 0.62 * up));
	}
	EMISSION = ALBEDO * (meadow ? 0.035 : 0.12);
	ALPHA = tuft.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = tuft.rgb * tint * 0.35;
}
