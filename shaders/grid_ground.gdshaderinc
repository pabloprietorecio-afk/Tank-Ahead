#include "res://shaders/front_cover.gdshaderinc"

#include "res://shaders/surface_common.gdshaderinc"
#include "res://shaders/far_common.gdshaderinc"

// Terreno: hierba, pasto seco, tierra y grava mezclados con ruido, con relieve, rodadas de
// oruga, charcos cuando llueve y nieve. La retícula retro es opcional (grid_strength).
uniform vec3 grass : source_color = vec3(0.22, 0.27, 0.12);
uniform vec3 dry_grass : source_color = vec3(0.36, 0.33, 0.18);
uniform vec3 dirt : source_color = vec3(0.30, 0.23, 0.15);
uniform vec3 gravel : source_color = vec3(0.38, 0.37, 0.34);
uniform vec3 line_color : source_color = vec3(0.2, 1.0, 0.33);
uniform float grid_strength = 0.0;
uniform float cell_size = 20.0;
// Nieve (0..1) y suelo mojado (0..1).
uniform float tint = 0.0;
uniform float wet = 0.0;
// Medio lado del campo de batalla (m): más allá, el suelo son las parcelas lejanas del frente
// (ver far_common: `biome` elige también el suelo de dentro: 0 prado, 1 desierto, 2 estepa).
uniform float arena_half = 200.0;
// Playa: hacia dónde queda el mar (cero = no hay) y a qué distancia del centro empieza la arena.
uniform vec2 beach_dir = vec2(0.0);
uniform float beach_from = 128.0;
uniform vec3 beach_color : source_color = vec3(0.74, 0.68, 0.52);
// Paisaje en MEDIO o ALTO (Scenery): grano de fotos CC0 multiplicado sobre los colores de
// siempre (las texturas guardan el detalle a la mitad: 0,5 = sin cambio). 0 = apagado.
uniform float photo = 0.0;
uniform sampler2D grass_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_detail : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef RIVER_CUT
// Cauce de los ríos (Water.cut_ground): ahí no hay suelo, se ve el río hundido con sus orillas.
uniform sampler2D river_mask : filter_linear, repeat_disable;
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
#endif

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
#ifdef RIVER_CUT
	vec2 muv = (p - mask_origin) / mask_size;
	if (muv.x > 0.0 && muv.y > 0.0 && muv.x < 1.0 && muv.y < 1.0 && texture(river_mask, muv).r > 0.5) {
		discard;
	}
#endif
	float near = detail_fade(VERTEX, 25.0, 90.0);
	float large = fbm(p * 0.012);
	float medium = fbm(p * 0.06 + 13.0);
	vec4 mid = noise4(p * 0.55 + 21.0);
	vec4 fine = noise4(p * 2.6);
	vec4 micro = noise4(p * 9.0 + 5.0);

	float dry_f = smoothstep(0.35, 0.7, medium);
	// El borde de las calvas con ruido girado y a dos escalas: con el ruido de rejilla a secas los
	// contornos salían en escalones, como pixelados.
	vec2 pr = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float edge_n = noise4(pr * 0.43 + 7.0).r * 0.55 + noise4(vec2(pr.y, -pr.x) * 1.13 + 3.0).g * 0.3 + noise4(pr * 2.9 + 1.0).b * 0.15;
	float edge_m = noise4(vec2(pr.y, -pr.x) * 0.47 + 17.0).a * 0.6 + noise4(pr * 1.21 + 9.0).r * 0.4;
	float dirt_f = smoothstep(0.52, 0.7, large + (edge_n - 0.5) * 0.3);
	float gravel_f = smoothstep(0.74, 0.86, fbm(p * 0.03 + 40.0) + (edge_m - 0.5) * 0.22) * 0.85;

	// Hierba: matas y briznas.
	float tuft = smoothstep(0.35, 0.75, mid.b * 0.6 + fine.r * 0.4);
	float blades = noise4(vec2(p.x * 7.0 + p.y * 2.0, p.y * 3.0)).g;
	vec3 turf = mix(grass, dry_grass, dry_f);
	turf *= 0.72 + tuft * 0.4 + (blades - 0.5) * 0.3 * near * (1.0 - photo * 0.8);
	turf = mix(turf, turf * vec3(1.15, 1.1, 0.75), smoothstep(0.7, 0.9, fine.b) * 0.5 * near * (biome == 1 ? 0.0 : 1.0));
	float sandy_patch = 0.0;
	float cover = biome == 0 ? 1.0 : front_cover(p);
	float ripple_h = 0.0;
	if (biome == 1) {
		// Dunas claras en los huecos; costra y grava donde arraiga el matorral.
		float wave = sin((p.x * 0.8 + p.y * 0.35) * 3.2 + (mid.r + large) * 9.0) * 0.5 + 0.5;
		ripple_h = wave * smoothstep(0.3, 0.6, mid.g);
		turf = mix(grass, dry_grass, dry_f) * (0.9 + ripple_h * 0.14 * near + (mid.b - 0.5) * 0.12);
		// Costras más claras, endurecidas, entre las rizaduras.
		turf = mix(turf, turf * vec3(1.1, 1.07, 0.98), smoothstep(0.6, 0.8, noise4(p * 0.07 + 4.0).a) * 0.6);
		float drift = 1.0 - smoothstep(0.20, 0.57, cover + 0.12 * (edge_n - 0.5));
		turf = mix(turf, beach_color * vec3(1.12, 1.01, 0.81) * (0.85 + wave * 0.16 * near), drift * 0.67);
		dirt_f *= 1.0 - drift;
		gravel_f = max(gravel_f, smoothstep(0.56, 0.78, cover + (edge_m - 0.5) * 0.4) * 0.52);
		tuft = 0.0;
		blades = 0.0;
	} else if (biome == 2) {
		// Estepa: pasto alto y pajizo a mechones, con flores sueltas (amarillas, lilas, blancas).
		float sweep = noise4(vec2(p.x * 0.5 + p.y * 1.7, p.y * 0.25)).r;
		turf *= 0.9 + sweep * 0.22;
		float stubble = 1.0 - smoothstep(0.22, 0.60, cover + (edge_n - 0.5) * 0.32);
		turf = mix(turf, dry_grass * vec3(1.14, 1.06, 0.88), stubble * 0.75);
		dirt_f = max(dirt_f, stubble * (0.68 + 0.28 * mid.r));
		vec4 bloom = noise4(p * 6.5 + 31.0);
		float flower = smoothstep(0.9, 0.95, bloom.r) * near * smoothstep(0.35, 0.6, mid.a);
		vec3 petal = bloom.g < 0.4 ? vec3(0.9, 0.78, 0.2) : (bloom.g < 0.7 ? vec3(0.62, 0.5, 0.78) : vec3(0.92, 0.9, 0.82));
		turf = mix(turf, petal, flower * 0.85);
	} else {
		// Prado normando: verde jugoso, con trébol oscuro y margaritas.
		float clover = smoothstep(0.55, 0.75, noise4(p * 0.35 + 14.0).g);
		turf = mix(turf, turf * vec3(0.78, 1.0, 0.8), clover * 0.5);
		// Franjas de pasto ralo dejan entrever la tierra a distintas escalas.
		float worn = smoothstep(0.49, 0.76, 0.50 * medium + 0.32 * mid.a + 0.18 * edge_n);
		// Lenguas de arena descubierta entre terrones de césped.
		float opening = medium * 0.38 + mid.a * 0.36 + edge_m * 0.26;
		sandy_patch = smoothstep(0.47, 0.63, opening + 0.12 * (fine.g - 0.5));
		dirt_f = max(dirt_f, max(worn * 0.78, sandy_patch));
		turf = mix(turf, dry_grass * vec3(1.06, 0.96, 0.82), worn * 0.53);
		float daisy = smoothstep(0.93, 0.97, noise4(p * 7.0 + 2.0).b) * detail_fade(VERTEX, 3.0, 15.0) * clover;
		turf = mix(turf, vec3(0.68, 0.65, 0.51), daisy * 0.45);
	}
	// Tierra: terrones y piedrecillas.
	vec3 soil = dirt * (0.7 + mid.a * 0.35 + (micro.r - 0.5) * 0.3 * near);
	float pebble = smoothstep(0.8, 0.92, noise4(p * 19.0 + 5.0).g) * near;
	soil = mix(soil, gravel * 0.95, pebble * 0.45);
	// Grava.
	// Grava: piedra suelta con algo de tierra, cantos mayores con su sombra y matas que la rompen
	// (con el paisaje detallado, para que no parezca un charco gris).
	vec3 stones = gravel * (0.65 + fine.g * 0.4 + micro.b * 0.3 * near);
	if (photo > 0.0) {
		float cobble = smoothstep(0.55, 0.8, noise4(p * 3.2 + 9.0).b);
		stones = mix(stones, dirt * (0.8 + mid.a * 0.3), 0.3) * (0.86 + cobble * 0.3 * near);
		gravel_f *= mix(0.5, 1.0, smoothstep(0.3, 0.62, mid.a + (fine.r - 0.5) * 0.3));
	}

	float photo_h = 0.0;
	vec3 beach_grain = vec3(1.0);
	if (photo > 0.0) {
		// Dos escalas de la misma foto para que no se note la repetición; de cerca la fina.
		float close = photo * detail_fade(VERTEX, 35.0, 170.0);
		vec3 g_fine = texture(grass_detail, p * 0.29).rgb * 2.0;
		vec3 g_wide = texture(grass_detail, pr * 0.071 + vec2(0.31, 0.77)).rgb * 2.0;
		vec3 d_fine = texture(dirt_detail, p * 0.24 + vec2(0.5, 0.1)).rgb * 2.0;
		vec3 d_wide = texture(dirt_detail, p * 0.041).rgb * 2.0;
		vec3 s_fine = texture(gravel_detail, p * 0.45).rgb * 2.0;
		vec3 grass_d = mix(vec3(1.0), g_fine, close) * mix(vec3(1.0), g_wide, photo * 0.55);
		vec3 dirt_d = mix(vec3(1.0), d_fine, close) * mix(vec3(1.0), d_wide, photo * 0.5);
		// En el desierto no hay hierba: la arena toma el grano de la tierra, suave.
		if (biome == 1) {
			grass_d = mix(vec3(1.0), vec3(dot(dirt_d, vec3(0.333))), 0.45);
			// Y la tierra del desierto, sin el matiz de la foto (que la ponía rosada).
			dirt_d = vec3(dot(dirt_d, vec3(0.333)));
		}
		if (biome == 0) {
			// Conservar el grano de la foto sin multiplicar dos veces su tinte verde.
			float grey = dot(grass_d, vec3(0.299, 0.587, 0.114));
			grass_d = mix(vec3(1.0), mix(vec3(grey), grass_d, 0.38), 0.78);
		}
		turf *= grass_d;
		// La arena de la playa, con el claroscuro de la tierra (sin su matiz).
		beach_grain = mix(vec3(1.0), vec3(dot(dirt_d, vec3(0.333))), 0.5);
		soil *= dirt_d;
		stones *= mix(vec3(1.0), s_fine, close);
		float lum_g = dot(g_fine, vec3(0.33));
		float lum_d = dot(d_fine, vec3(0.33));
		photo_h = mix(lum_g * 0.06, lum_d * 0.05, dirt_f) * close;
	}
	if (biome == 0) {
		vec3 pale_soil = mix(dirt, beach_color, 0.38) * (0.77 + 0.32 * mid.r + 0.12 * fine.r * near);
		soil = mix(soil, pale_soil, sandy_patch);
	}
	vec3 color = mix(turf, soil, dirt_f);
	color = mix(color, stones, gravel_f);
	float bare = max(dirt_f, gravel_f);
	float h = mix(tuft * 0.07 + blades * 0.03 * near + ripple_h * 0.035, mid.a * 0.05 + micro.r * 0.02 * near + pebble * 0.02, dirt_f);
	h = mix(h, fine.g * 0.03 + micro.b * 0.03 * near, gravel_f);
	h += photo_h;
	if (biome == 2) {
		h += tuft * cover * 0.095 * (1.0 - bare);
	} else if (biome == 1) {
		h += 0.036 * ripple_h * (1.0 - bare) + 0.045 * gravel_f * fine.g;
	}
	if (biome == 0) {
		h += (tuft * 0.095 + 0.055 * mid.r) * (1.0 - bare) - sandy_patch * 0.045;
	}

	// Playa: la hierba se acaba en una orla de dunas bajas y, hasta el agua, arena lisa con las
	// rizaduras de la marea y alguna raya de algas y conchas.
	float beach_f = 0.0;
	if (dot(beach_dir, beach_dir) > 0.5) {
		float toward = dot(p, beach_dir);
		beach_f = smoothstep(beach_from - 12.0, beach_from + 9.0, toward + (large - 0.5) * 34.0 + (mid.r - 0.5) * 7.0);
		float tide = sin(toward * 1.9 + (mid.g + large) * 7.0) * 0.5 + 0.5;
		vec3 sand = beach_color * (0.9 + tide * 0.1 * near + (mid.b - 0.5) * 0.1 + (micro.g - 0.5) * 0.08 * near);
		// Más oscura y prieta cuanto más cerca del agua.
		sand *= mix(1.0, 0.82, smoothstep(beach_from + 40.0, beach_from + 120.0, toward));
		float wrack = smoothstep(0.82, 0.9, noise4(vec2(toward * 0.9, dot(p, vec2(beach_dir.y, beach_dir.x)) * 0.05) + 3.0).r) * 0.35;
		sand = mix(sand, sand * vec3(0.55, 0.6, 0.5), wrack);
		color = mix(color, sand * beach_grain, beach_f);
		h = mix(h, tide * 0.02 + micro.g * 0.01 * near, beach_f);
		bare = max(bare * (1.0 - beach_f), beach_f * 0.4);
	}

	// Rodadas de oruga: pares de surcos sinuosos con las huellas de los eslabones.
	float lane = (p.x + sin(p.y * 0.02) * 30.0) / 70.0;
	float across = abs(fract(lane) - 0.5) * 70.0;
	float rut = (1.0 - smoothstep(0.35, 0.75, abs(across - 1.6))) * step(0.5, noise(p * 0.01 + 5.0));
	float tread = 0.6 + 0.4 * step(0.5, fract(p.y * 2.2)) * near;
	// Fuera del campo no hay rodadas: el terreno se funde con las parcelas lejanas.
	float far_f = smoothstep(arena_half + 10.0, arena_half + 90.0, max(abs(p.x), abs(p.y)));
	// (En la playa la arena sigue hasta la orilla.)
	far_f *= 1.0 - beach_f;
	rut *= (1.0 - far_f) * (1.0 - beach_f);
	color = mix(color, dirt * 0.55, rut * 0.65 * tread);
	h -= rut * 0.06 * tread;
	bare = max(bare, rut);
	if (far_f > 0.0) {
		color = mix(color, far_fields(p), far_f * 0.88);
		h *= 1.0 - far_f;
	}

	float rough = mix(0.96, 0.9, bare);
	// Lluvia: todo más oscuro y charcos brillantes en las zonas de tierra y en las rodadas.
	if (wet > 0.0) {
		float puddle = smoothstep(0.52, 0.6, noise4(p * 0.09 + 9.0).a * 0.7 + bare * 0.3 + rut * 0.2) * wet;
		color *= 1.0 - wet * 0.12;
		color = mix(color, color * 0.45 + vec3(0.02, 0.025, 0.03), puddle);
		rough = mix(mix(rough, 0.6, wet * 0.6), 0.06, puddle);
		h *= 1.0 - puddle;
	}
	// Nieve: cubre lo llano, deja asomar hierba y rodadas.
	if (tint > 0.0) {
		float snow = tint * smoothstep(0.2, 0.55, medium + 0.25 + (fine.r - 0.5) * 0.2) * (1.0 - rut * 0.7);
		vec3 snow_color = vec3(0.86, 0.89, 0.93) * (0.9 + mid.r * 0.1) + smoothstep(0.9, 0.97, micro.a) * 0.25 * near;
		color = mix(color, snow_color, snow);
		rough = mix(rough, 0.55, snow);
		h = mix(h, mid.b * 0.05, snow);
	}

	vec2 coord = p / cell_size;
	vec2 dist = abs(fract(coord - 0.5) - 0.5) / (fwidth(coord) + 0.00001);
	float grid = 1.0 - clamp(min(dist.x, dist.y) / 1.5, 0.0, 1.0);
	ALBEDO = color;
	EMISSION = line_color * grid * grid_strength;
	ROUGHNESS = rough;
	NORMAL = bump_normal(NORMAL, VERTEX, h * near);
}
