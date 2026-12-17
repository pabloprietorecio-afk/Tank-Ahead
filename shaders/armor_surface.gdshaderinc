#include "res://shaders/surface_common.gdshaderinc"

// Material único de los vehículos. Cada vértice trae su color base (COLOR.rgb) y su tipo de
// superficie (COLOR.a * 20), así todo un casco se dibuja de una vez:
//  0 blindaje pintado (soldaduras, tornillos)   1 pintado liso (piezas fundidas)
//  2 acero desnudo      3 oruga                 4 goma
//  5 madera             6 lona                  7 luz (emisiva)
//  8 distintivo pintado 9 cristal               10 mate liso (tripulación)
// UV = coordenadas de la cara en metros (centradas), UV2 = mitad del tamaño de la cara.
uniform vec3 paint_base : source_color = vec3(0.35, 0.38, 0.25);
uniform int camo_mode = 0;
uniform vec3 camo_a : source_color = vec3(0.3, 0.35, 0.2);
uniform vec3 camo_b : source_color = vec3(0.35, 0.25, 0.15);
uniform float camo_scale = 1.0;
uniform vec3 dust_color : source_color = vec3(0.34, 0.29, 0.2);
uniform float wear = 0.6;
// Activado solo en los modelos revisados; el resto conserva exactamente su acabado habitual.
uniform float recon_patina : hint_range(0.0, 1.0) = 0.0;
uniform float burnt = 0.0;
uniform vec2 track_offset = vec2(0.0);
uniform float detail_scale = 1.0;
// Barro pegado (abajo: orugas, ruedas, faldones y bajos del casco): su color, lo mojado que está
// (0 seco y polvoriento, 1 recién salido del fango) y la altura del suelo bajo el carro (la pone
// el tanque al moverse), para medir la altura de cada punto sobre el suelo.
uniform vec3 mud_color : source_color = vec3(0.2, 0.15, 0.1);
uniform float mud_wet = 0.6;
uniform float mud_amount = 1.0;
uniform float ground_y = 0.0;
// Las fichas tienen sus propias texturas y no dependen del ajuste de paisaje de la partida.
#ifdef HISTORICAL_FINISH
uniform sampler2D exhibit_steel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D exhibit_oxidation : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
// Paisaje en MEDIO o ALTO: grano de fotos CC0 (tierra, chapa, óxido) en el barro y la pintura.
global uniform float scenery_photo;
global uniform sampler2D photo_soil;
global uniform sampler2D photo_metal;
global uniform sampler2D photo_rust_mask;

varying vec3 lp;
varying vec3 ln;
varying float world_y;

#ifdef HISTORICAL_FINISH
float exhibit_texture(sampler2D surface, vec3 point, vec3 blend) {
	return dot(vec3(texture(surface, point.zy).r, texture(surface, point.xz).r,
		texture(surface, point.xy).r), blend);
}
#endif

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	int kind = int(COLOR.a * 20.0 + 0.5);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float s = detail_scale;
	vec3 n = normalize(ln);
	vec3 an = abs(n);
	vec2 tp = an.y > 0.6 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	vec2 q = tp / s;

	vec2 ed = UV2 - abs(UV);
	float has_edge = step(0.0001, UV2.x + UV2.y);
	float edge_d = mix(10.0, min(ed.x, ed.y), has_edge) / s;
	float face_min = min(UV2.x, UV2.y) / s;

	vec4 nz = noise4(q * 1.3 + lp.y * 0.7);
	float n_large = nz.r * 0.6 + noise4(q * 3.1 + 5.0).g * 0.4;
	vec4 fine = noise4(q * 11.0 + 3.0);
	float low = 1.0 - smoothstep(0.15 * s, 1.15 * s, world_y - ground_y);

	vec3 col = base;
	float h = 0.0;
	float rough = 0.8;
	float metal = 0.0;
	vec3 emission = vec3(0.0);
	float dust = 0.0;

	if (kind <= 1) {
		col = apply_camo(paint_base, camo_mode, camo_a, camo_b, camo_scale, lp) * base;
		col *= 0.8 + n_large * 0.4;
		rough = 0.62 + fine.g * 0.2;
		metal = 0.15;
		// Canto de las planchas: pintura gastada y cordón de soldadura.
		float rim = (1.0 - smoothstep(0.0, 0.03, edge_d)) * has_edge;
		float weld = smoothstep(0.02, 0.035, edge_d) * (1.0 - smoothstep(0.05, 0.065, edge_d)) * has_edge * step(0.2, face_min);
		h += weld * (0.004 + fine.b * 0.003) * s;
		col *= 1.0 - weld * 0.18;
		if (kind == 0 && face_min > 0.3) {
			// Tornillos a lo largo del borde de las planchas grandes.
			float along = ed.x < ed.y ? UV.y : UV.x;
			float pitch = 0.26 * s;
			vec2 bolt_p = vec2((fract(along / pitch) - 0.5) * pitch, min(ed.x, ed.y) - 0.11 * s) / s;
			float bolt = 1.0 - smoothstep(0.018, 0.03, length(bolt_p));
			h += bolt * 0.008 * s;
			col = mix(col, col * 0.7, bolt * 0.5);
		}
		// Desconchones: más cerca de los cantos.
		// (Pequeños y sobre todo en los cantos: lejos de ellos, alguno suelto.)
		float chip_n = noise4(q * 34.0 + 7.0).r * 0.65 + noise4(q * 15.0 + 1.0).g * 0.35;
		float chip = smoothstep(0.85, 0.89, chip_n + rim * 0.38 * wear + (wear - 0.6) * 0.08);
		vec3 steel = mix(vec3(0.07, 0.06, 0.055), vec3(0.2, 0.1, 0.05), fine.a * 0.7);
		col = mix(col, steel, chip * 0.85);
		metal = mix(metal, 0.6, chip);
		h -= chip * 0.0015 * s;
		col = mix(col, col * 1.5 + 0.03, rim * 0.35);
		// Churretes de óxido y lluvia en las caras verticales.
		float vertical = 1.0 - smoothstep(0.3, 0.6, an.y);
		float streak = smoothstep(0.55, 0.85, noise4(vec2(tp.x * 5.0 / s, tp.y * 0.5 / s + 2.0)).g) * vertical;
		col = mix(col, col * vec3(0.62, 0.46, 0.36), streak * 0.55 * wear);
		dust = max(n.y, 0.0) * (0.25 + nz.b * 0.35) + low * (0.35 + n_large * 0.5);
		h += (fine.g - 0.5) * 0.0012 * s;
	} else if (kind == 2) {
		col = base * (0.75 + n_large * 0.5);
		float rim = (1.0 - smoothstep(0.0, 0.025, edge_d)) * has_edge;
		col = mix(col, vec3(0.45, 0.43, 0.4), rim * 0.4);
		col = mix(col, vec3(0.25, 0.12, 0.06), smoothstep(0.62, 0.8, fine.r) * 0.5 * wear);
		rough = 0.45 + fine.g * 0.25;
		metal = 0.7;
		dust = low * 0.4 * n_large;
		h += (fine.g - 0.5) * 0.001 * s;
	} else if (kind == 3) {
		// Oruga: UV.y recorre la banda, UV.x la cruza.
		float scroll = lp.x < 0.0 ? track_offset.x : track_offset.y;
		float t = UV.y / (0.17 * s) + scroll;
		float f = fract(t);
		float aa = fwidth(t) + 0.001;
		float plate = smoothstep(0.06, 0.06 + aa + 0.04, f) * (1.0 - smoothstep(0.94 - aa - 0.04, 0.94, f));
		float bar = smoothstep(0.34, 0.4, f) * (1.0 - smoothstep(0.6, 0.66, f));
		float across = abs(UV.x) / max(UV2.x, 0.001);
		float pin = smoothstep(0.78, 0.84, across);
		float guide = 1.0 - smoothstep(0.1, 0.16, across);
		float fade = clamp(1.0 - (aa - 0.25) * 2.0, 0.0, 1.0);
		h = (plate * 0.014 + bar * (0.012 - guide * 0.006)) * s * fade;
		col = base * (0.55 + plate * 0.35 + n_large * 0.3);
		col = mix(col, vec3(0.42, 0.41, 0.39), bar * (0.35 + fine.r * 0.3) * fade);
		col *= 1.0 - pin * 0.35;
		col = mix(col, vec3(0.28, 0.14, 0.07), smoothstep(0.55, 0.8, fine.g) * 0.35);
		rough = 0.5 + fine.b * 0.3;
		metal = 0.65;
		dust = 0.25 + n_large * 0.45;
	} else if (kind == 4) {
		col = base * (0.8 + fine.r * 0.4);
		rough = 0.95;
		dust = 0.2 + low * 0.3 * n_large;
	} else if (kind == 5) {
		float grain = noise4(vec2(tp.x * 3.0, tp.y * 40.0) / s).r;
		float grain2 = noise4(vec2(tp.x * 40.0, tp.y * 3.0) / s).r;
		float g = UV2.x >= UV2.y ? grain : grain2;
		col = base * (0.65 + g * 0.6);
		h = g * 0.003 * s;
		rough = 0.9;
		dust = low * 0.3;
	} else if (kind == 6) {
		float fold = sin(tp.x * 16.0 / s + n_large * 5.0) * 0.5 + 0.5;
		col = base * (0.78 + fold * 0.2 + fine.r * 0.14);
		h = fold * 0.012 * s;
		rough = 1.0;
		dust = max(n.y, 0.0) * 0.3;
	} else if (kind == 7) {
		col = base;
#ifdef HISTORICAL_FINISH
		col *= 0.64;
		metal = 0.3;
#else
		emission = base * 1.6 * (1.0 - burnt);
#endif
		rough = 0.3;
	} else if (kind == 8) {
		col = base * (0.82 + n_large * 0.25);
		col = mix(col, col * 0.45, smoothstep(0.7, 0.8, fine.r) * wear);
		rough = 0.75;
		dust = low * 0.3 + max(n.y, 0.0) * 0.2;
	} else if (kind == 9) {
		col = base;
		rough = 0.12;
		metal = 0.4;
	} else {
		col = base * (0.9 + fine.r * 0.15);
		rough = 0.9;
	}

	#ifndef HISTORICAL_FINISH
	// Los materiales oscuros siguen leyéndose bajo una capa irregular de polvo.
	dust *= mix(0.30, 0.76, smoothstep(0.32, 0.71, n_large));
#endif
	dust = clamp(dust * (0.5 + wear), 0.0, 0.8);
	col = mix(col, dust_color * (0.8 + fine.a * 0.3), dust);
	rough = mix(rough, 0.97, dust);
	metal *= 1.0 - dust;

	// La pátina reutiliza las lecturas que ya hace la chapa del Sherman.
	float patina_grain = fine.r;
	float patina_mottling = n_large;
	// Grano de la pintura y de la chapa (foto): la pintura deja de ser un color plano.
#ifdef HISTORICAL_FINISH
	if (kind <= 2) {
		vec3 blend = pow(an, vec3(4.0));
		blend /= max(dot(blend, vec3(1.0)), 0.001);
		vec3 p = lp / s;
		float pits = exhibit_texture(exhibit_steel, p * 1.65, blend);
		float grain = exhibit_texture(exhibit_steel, p * 5.2 + 0.34, blend);
		float oxide_photo = exhibit_texture(exhibit_oxidation, p * 0.85 + 0.16, blend);
		float oxide = smoothstep(0.35, 0.82, oxide_photo);
		patina_grain = mix(pits, grain, 0.40);
		patina_mottling = mix(n_large, oxide_photo, 0.68);
		float exposed = clamp((dust + oxide) * 0.7, 0.0, 0.7);
		col *= 0.73 + pits * 0.47 + grain * 0.09;
		col = mix(col, col * vec3(0.73, 0.56, 0.43), oxide * (0.27 + 0.33 * exposed));
		rough = clamp(rough + (pits - 0.5) * 0.25 + oxide * 0.08, 0.25, 0.98);
		h += ((pits - 0.5) * (kind == 1 ? 0.012 : 0.005) + (grain - 0.5) * 0.0025) * s;
	}
#else
	if (scenery_photo > 0.0 && kind <= 2) {
		float close = scenery_photo * detail_fade(VERTEX, 20.0, 80.0);
		float grain = dot(texture(photo_metal, tp / s * 0.7 + vec2(lp.y * 0.13)).rgb, vec3(0.666));
		col *= mix(1.0, 0.55 + grain * 0.45, close);
		// Manchas de grasa y suciedad de formas reales (no de ruido).
		float grime_photo = texture(photo_rust_mask, tp / s * 0.35 + 0.2).r;
		float grime = smoothstep(0.55, 0.85, grime_photo);
		patina_grain = clamp(grain * 0.75, 0.0, 1.0);
		patina_mottling = mix(n_large, grime_photo, 0.48);
		col = mix(col, col * vec3(0.62, 0.55, 0.48), grime * 0.48 * wear * close);
		rough = clamp(rough + ((grain - 1.0) * 0.28 + grime * 0.12 - 0.09) * close, 0.25, 0.98);
		h += (grain - 1.0) * (kind == 1 ? 0.009 : 0.003) * s * close;
		if (kind <= 1) {
			// Pintura satinada en las zonas limpias; mate donde se acumulan tierra y óxido.
			float clean = (1.0 - grime) * (1.0 - dust);
			float sheen = clamp(clean * (0.32 + 0.52 * nz.r) + (1.0 - smoothstep(0.0, 0.035, edge_d)) * has_edge * 0.35, 0.0, 1.0);
			rough = mix(rough, 0.32 + 0.14 * fine.g, sheen * close);
			col *= mix(1.0, 0.81 + 0.26 * nz.b, close);
		}
	}

#endif

	// Pátina de vehículos revisados: arañazos en la chapa, pátina bajo la lluvia y polvo
	// que se concentra bajo los guardabarros. Usa las texturas del acabado histórico.
	if (recon_patina > 0.0 && (kind <= 2 || kind == 4)) {
		float close = recon_patina * detail_fade(VERTEX, 14.0, 36.0);
		float y = (world_y - ground_y) / max(s, 0.001);
		float grain = patina_grain;
		float grime_pattern = patina_mottling;
#ifdef HISTORICAL_FINISH
		if (kind == 4) {
			grain = texture(exhibit_steel, q * 2.7 + 0.37).r;
			grime_pattern = mix(grime_pattern, texture(exhibit_oxidation, q * 1.22 + 0.39).r, 0.68);
		}
#else
		if (kind == 4 && scenery_photo > 0.0) {
			grain = texture(photo_metal, q * 1.25 + 0.37).r;
			grime_pattern = mix(grime_pattern, texture(photo_rust_mask, q * 0.75 + 0.39).r, 0.48);
		}
#endif
		float mottling = smoothstep(0.29, 0.78, grime_pattern);
		float apron = 1.0 - smoothstep(0.60, 1.48, y + (n_large - 0.46) * 0.62);
		float grit = mix(fine.g, grain, 0.68);
		if (kind == 4) {
			// Polvo mate en grietas; el caucho sigue visible donde roza con el suelo.
			float dust_mask = (0.25 + apron * 0.66) * smoothstep(0.20, 0.78, 0.52 * grime_pattern + 0.48 * grit);
			vec3 road_dust = mix(vec3(0.062, 0.041, 0.026), vec3(0.20, 0.146, 0.092), mottling);
			col *= mix(1.0, 0.64 + grit * 0.56, close);
			col = mix(col, road_dust, dust_mask * close);
			h += (grit - 0.5) * 0.008 * s * close;
		} else {
			float vertical = 1.0 - smoothstep(0.28, 0.74, an.y);
			// Chapa y fundición tienen el mismo verde, pero no el mismo relieve.
			float stain = smoothstep(0.32, 0.82, mottling * 0.70 + n_large * 0.30);
			float run = smoothstep(0.56, 0.88, noise4(vec2(q.x * 17.0, q.y * 1.8) + 2.3).r) * vertical;
			float rim = has_edge * (1.0 - smoothstep(0.003, 0.043, edge_d));
			float chipped = smoothstep(0.64, 0.86, 0.56 * grit + 0.44 * fine.a + rim * 0.24);
			col *= mix(vec3(1.0), vec3(1.05, 1.035, 0.91) * (0.78 + 0.48 * grit), close);
			col *= mix(vec3(1.0), vec3(0.58, 0.47, 0.35), close * stain * (0.32 + run * 0.34));
			vec3 exposed_steel = mix(vec3(0.10, 0.083, 0.062), vec3(0.24, 0.195, 0.134), grit);
			col = mix(col, exposed_steel, close * chipped * (0.10 + rim * 0.31));
			col = mix(col, vec3(0.145, 0.103, 0.064), close * apron * stain * 0.47);
			h += ((grit - 0.5) * (kind == 1 ? 0.011 : 0.007) - chipped * 0.0018) * s * close;
			rough = clamp(rough + close * ((grit - 0.50) * 0.18 + stain * 0.16 - chipped * 0.16), 0.24, 0.99);
		}
	}

	// Bisel óptico de la plancha. La normal cambia de ángulo hacia el canto,
	// así que el reflejo recorre el borde al girar el carro o la cámara.
	if (kind <= 1) {
		float near_view = detail_fade(VERTEX, 14.0, 40.0);
		float bevel = (1.0 - smoothstep(0.0, 0.045, edge_d)) * has_edge;
		h -= bevel * bevel * 0.020 * s * near_view;
		// El hombro fundido ya tiene normales curvas y carece de UV de cara.
		float shoulder = (1.0 - has_edge) * smoothstep(0.18, 0.52, n.y)
			* (1.0 - smoothstep(0.80, 0.98, n.y));
		float polished = max(bevel, shoulder) * (0.65 + 0.35 * nz.g)
			* (1.0 - dust) * near_view;
		rough = mix(rough, 0.23 + fine.g * 0.07, polished);
		metal = mix(metal, 0.42, polished);
	}

	// Barro: sube por orugas, ruedas y faldones hasta una línea irregular de salpicaduras, con
	// gotas sueltas por encima y pegotes en lo plano de los guardabarros. Mojado y oscuro en lo
	// grueso, más claro y agrietado donde se ha secado.
	if (mud_amount > 0.0 && kind != 7 && kind != 9 && kind != 10) {
		float height = (world_y - ground_y) / s;
		float soil = 0.5;
		if (scenery_photo > 0.0) {
			soil = dot(texture(photo_soil, tp / s * 0.55 + 0.37).rgb, vec3(0.666)) * 0.5;
		}
		float splash_n = noise4(q * 2.2 + 9.0).r * 0.5 + noise4(q * 6.0 + 3.0).g * 0.3 + soil * 0.2 + fine.b * 0.1;
		float line = 0.9 + (splash_n - 0.5) * 0.9;
		float mud = 1.0 - smoothstep(line - 0.1, line + 0.03, height);
		// Lo más bajo, las orugas y las ruedas: casi todo barro.
		mud = max(mud, (1.0 - smoothstep(0.18, 0.32, height)) * 0.9);
		if (kind == 3 || kind == 4) {
			mud = max(mud * 1.15, (1.0 - smoothstep(0.55, 0.9, height)) * smoothstep(0.35, 0.6, splash_n));
		}
		// Pegotes en lo plano de abajo (guardabarros, rodillos).
		float clod = smoothstep(0.58, 0.72, splash_n + soil * 0.2) * smoothstep(0.55, 0.85, n.y) * (1.0 - smoothstep(0.9, 1.3, height));
		// Gotas salpicadas por encima de la línea.
		float drops = smoothstep(0.9, 0.95, noise4(q * 19.0 + 4.0).r) * (1.0 - smoothstep(line, line + 0.55, height)) * (1.0 - n.y * 0.5);
		mud = clamp(max(max(mud, clod), drops * 0.85) * mud_amount, 0.0, 1.0);
		if (mud > 0.001) {
			// El caucho y la cresta del eslabón conservan material visible entre depósitos.
			if (kind == 3 || kind == 4) {
				mud *= mix(0.18, 0.64, smoothstep(0.36, 0.70, splash_n));
			}
			mud *= mix(0.55, 1.0, smoothstep(0.32, 0.7, soil));
			float thick = smoothstep(0.35, 0.9, mud);
			vec3 mud_col = mud_color * (0.72 + soil * 0.5 + fine.r * 0.25);
			// Seco y claro en el borde y por fuera; mojado (más oscuro y con brillo) en lo grueso.
			float wet = mud_wet * thick * smoothstep(0.35, 0.6, splash_n + fine.g * 0.2);
			mud_col = mix(mud_col * 1.35 + 0.02, mud_col * 0.62, wet);
			mud_col = mix(mud_col, dust_color, (1.0 - thick) * 0.3);
			col = mix(col, mud_col, mud);
			rough = mix(rough, mix(0.96, 0.55, wet), mud);
			metal *= 1.0 - mud;
			h += (thick * 0.012 + (soil - 0.5) * 0.006 * thick) * s;
		}
	}

	if (burnt > 0.0) {
		vec3 char_col = mix(vec3(0.025, 0.023, 0.022), vec3(0.2, 0.09, 0.04), smoothstep(0.45, 0.75, n_large) * 0.8);
		char_col = mix(char_col, vec3(0.3, 0.29, 0.27), smoothstep(0.75, 0.9, fine.r) * 0.3);
		col = mix(col, char_col, burnt);
		rough = mix(rough, 0.95, burnt);
		metal = mix(metal, 0.1, burnt);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emission;
	NORMAL = bump_normal(NORMAL, VERTEX, h * detail_fade(VERTEX, 25.0, 70.0));
}
