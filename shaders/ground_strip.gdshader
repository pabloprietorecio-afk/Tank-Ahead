shader_type spatial;
render_mode cull_back;

#include "res://shaders/surface_common.gdshaderinc"

// Cinta pegada al suelo: caminos, calles, orillas, lechos secos, balasto de vía y fondos de
// trinchera. UV.x va de 0 a 1 de orilla a orilla y UV.y son metros a lo largo.
// pattern: 0 camino de tierra con rodadas, 1 adoquines, 2 barro de orilla, 3 balasto,
//          4 tierra removida (trinchera), 5 lecho seco de rambla, 6 tablones (puente).
uniform vec3 base_color : source_color = vec3(0.34, 0.27, 0.18);
uniform vec3 detail_color : source_color = vec3(0.22, 0.17, 0.11);
// Patrón 7: camino que sale de la playa. Las primeras rodadas se abren en la arena.
uniform float beach_run = 0.0;
uniform vec3 sand_color : source_color = vec3(0.66, 0.6, 0.46);
uniform int pattern = 0;
uniform float width = 8.0;
// Borde irregular (0 = recto, 1 = muy comido).
uniform float ragged = 0.6;
// Suelo mojado (0..1) y nieve (0..1), como el terreno.
uniform float wet = 0.0;
uniform float tint = 0.0;
// Paisaje en MEDIO o ALTO (Scenery): grano fotográfico de tierra o de grava, como el terreno.
uniform sampler2D worn_asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float photo = 0.0;
uniform sampler2D dirt_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_detail : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D photo_stone;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float near = detail_fade(VERTEX, 25.0, 90.0);
	float across = abs(UV.x - 0.5) * 2.0;
	vec4 mid = noise4(p * 0.45 + 3.0);
	vec4 fine = noise4(p * 2.4 + 11.0);
	// Orilla comida por la hierba.
	float edge = across + (mid.r - 0.5) * ragged * 0.5 + (fine.g - 0.5) * ragged * 0.2;
	if (pattern == 0 || pattern == 7) {
		// Siempre hay suelo bajo la cinta. Dejarlo asomar entre los trozos de arcén.
		edge += 0.08 + 0.16 * mid.b + 0.12 * fine.r;
	}
	if (edge > 1.0) {
		discard;
	}
	vec3 color = base_color * (0.78 + mid.g * 0.3 + (fine.r - 0.5) * 0.2 * near);
	float h = fine.r * 0.02;
	float rough = 0.95;
	if (pattern == 0 || pattern == 7) {
		// Dos rodadas a lo largo y piedrecillas.
		float lane = abs(abs(UV.x - 0.5) * width - 1.5);
		float rut = 1.0 - smoothstep(0.3, 0.7, lane);
		color = mix(color, detail_color, rut * 0.6);
		float pebble = smoothstep(0.82, 0.93, noise4(p * 17.0).b) * near;
		color = mix(color, color * 1.4, pebble * 0.4);
		float shoulder = smoothstep(0.40, 0.85, across);
		float packed = rut * (0.65 + 0.35 * mid.b);
		color = mix(color, base_color * vec3(1.15, 1.10, 0.99), packed * 0.58);
		color = mix(color, color * vec3(0.84, 0.97, 0.70), shoulder * mid.a * 0.55);
		h -= packed * 0.05;
		if (pattern == 7) {
			float sand = 1.0 - smoothstep(beach_run - 12.0, beach_run + 14.0, UV.y + (mid.r - 0.5) * 5.0);
			float tread = 0.5 + 0.5 * cos(UV.y * 22.0 + mid.g);
			float mark = rut * (0.35 + tread * 0.16 * near);
			// En la arena solo se deposita tierra en las rodadas; entre ellas aflora el suelo real.
			if (sand * (1.0 - mark) > 0.75 + (fine.g - 0.5) * 0.15) { discard; }
			color = mix(color, sand_color * (0.82 - mark * 0.6), sand);
			h *= 1.0 - sand * 0.80;
		}
	} else if (pattern == 8) {
		color = base_color * (0.65 + 0.13 * mid.g);
		if (photo > 0.0) {
			color = texture(worn_asphalt, vec2(UV.x, UV.y / width)).rgb;
		}
	} else if (pattern == 1) {
		// Adoquines en hiladas trabadas: cada piedra algo distinta de tamaño y de tono, con la
		// cara abombada y gastada, juntas de tierra y, con el paisaje detallado, grano de piedra.
		vec2 q = vec2(UV.x * width, UV.y) * 2.6;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5 + (hash(vec2(row, 7.0)) - 0.5) * 0.3;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float id = hash(cell);
		float id2 = hash(cell + 17.3);
		// Borde redondeado y algo torcido de cada piedra.
		vec2 wob = (vec2(noise4(p * 7.0).r, noise4(p * 7.0 + 5.0).g) - 0.5) * 0.12;
		vec2 d = min(f + wob, 1.0 - f - wob);
		float inset = min(d.x, d.y);
		float joint = (1.0 - smoothstep(0.02, 0.1 + id2 * 0.04, inset)) * near;
		float dome = smoothstep(0.0, 0.35, inset);
		vec3 stone = mix(vec3(1.0, 0.94, 0.84), vec3(0.88, 0.86, 0.84), id2) * (0.62 + id * 0.45);
		color = base_color * stone * (0.9 + (fine.r - 0.5) * 0.2);
		if (photo > 0.0) {
			vec3 ph = texture(photo_stone, (p + vec2(id, id2) * 3.0) * 0.6).rgb * 2.0;
			color *= mix(vec3(1.0), vec3(dot(ph, vec3(0.333))), photo * detail_fade(VERTEX, 30.0, 140.0));
		}
		// Caras pulidas por el paso de las ruedas, juntas oscuras con tierra.
		color *= 0.82 + dome * 0.22;
		color = mix(color, detail_color * vec3(0.9, 0.82, 0.7), joint * 0.85);
		h = dome * 0.035 * (1.0 - joint);
		rough = mix(0.84, 0.97, joint);
	} else if (pattern == 2) {
		// Barro: más oscuro y húmedo hacia el agua.
		float damp = 1.0 - smoothstep(0.35, 0.95, across);
		color = mix(color, detail_color, damp * 0.7);
		rough = mix(0.9, 0.45, damp);
	} else if (pattern == 3) {
		// Balasto: piedra machacada.
		float stone = noise4(p * 9.0).r * 0.6 + noise4(p * 23.0 + 4.0).g * 0.4 * near;
		color = base_color * (0.6 + stone * 0.7);
		h = stone * 0.04;
	} else if (pattern == 4) {
		// Tierra removida: terrones oscuros.
		float clod = noise4(p * 5.0).r;
		color = mix(detail_color, base_color, smoothstep(0.3, 0.7, clod)) * (0.8 + fine.b * 0.3);
		h = clod * 0.05;
	} else if (pattern == 5) {
		// Lecho seco: arena lavada, grava y cantos rodados.
		float gravel_f = smoothstep(0.5, 0.75, noise4(p * 0.8 + 7.0).g);
		float cobble = smoothstep(0.7, 0.85, noise4(p * 6.0).b) * near;
		color = mix(color, detail_color * 1.6, gravel_f * 0.5);
		color = mix(color, base_color * vec3(0.8, 0.8, 0.82) * (0.75 + fine.a * 0.4), cobble * 0.55);
		h = cobble * 0.04;
	} else if (pattern == 6) {
		// Tablones atravesados.
		float boards = groove(UV.y * 2.2, 0.035);
		float id = hash(vec2(floor(UV.y * 2.2), 3.0));
		float grain = noise4(vec2(UV.x * width * 0.6, UV.y * 30.0)).r;
		color = base_color * (0.7 + id * 0.35 + grain * 0.2);
		color = mix(color, detail_color, boards * 0.85);
		h = -boards * 0.03;
		rough = 0.85;
	}
	if (photo > 0.0 && pattern != 1 && pattern != 6 && pattern != 8) {
		float close = photo * detail_fade(VERTEX, 35.0, 170.0);
		vec3 grain = pattern == 3 ? texture(gravel_detail, p * 0.45).rgb * 2.0 : texture(dirt_detail, p * 0.26 + vec2(0.2, 0.6)).rgb * 2.0;
		// En los lechos secos y la playa solo el claroscuro: el matiz de la foto (brotes verdes) no va.
		if (pattern == 5) {
			grain = vec3(dot(grain, vec3(0.333)));
		}
		grain = mix(vec3(1.0), grain, close);
		if (pattern == 0 || pattern == 7) {
			float wear = smoothstep(0.4, 0.8, mid.b);
			grain = mix(grain, texture(gravel_detail, p * 0.38).rgb * 2.0, wear * 0.40 * close);
			grain = mix(vec3(1.0), grain, 0.70);
		}
		color *= grain;
		h += (dot(grain, vec3(0.33)) - 1.0) * 0.05;
	}
	if (wet > 0.0) {
		color *= 1.0 - wet * 0.25;
		rough = mix(rough, 0.45, wet * 0.7);
	}
	if (tint > 0.0) {
		float snow = tint * smoothstep(0.35, 0.7, mid.b + across * 0.4) * (pattern == 1 || pattern == 6 ? 0.55 : 0.8);
		color = mix(color, vec3(0.86, 0.89, 0.93), snow);
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	NORMAL = bump_normal(NORMAL, VERTEX, h * near);
}
