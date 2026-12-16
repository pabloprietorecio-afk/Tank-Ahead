shader_type spatial;
render_mode cull_back;

#include "res://shaders/surface_common.gdshaderinc"
#include "res://shaders/damage.gdshaderinc"

// Superficie iluminada con textura procedural en relieve para mallas no cúbicas.
// pattern: 0 liso, 1 corteza, 2 follaje, 3 roca, 4 metal con aros, 5 tejas, 6 madera/paja,
//          7 ladera (hierba en lo llano, roca en lo escarpado), 8 lona, 9 trigal (paisaje detallado).
uniform vec3 base_color : source_color = vec3(0.5);
uniform vec3 detail_color : source_color = vec3(0.2);
uniform int pattern = 0;
uniform float scale = 1.0;
// Camuflaje: 0 liso, 1 manchas, 2 franjas, 3 encalado de invierno.
uniform int camo_mode = 0;
uniform vec3 camo_a : source_color = vec3(0.3, 0.35, 0.2);
uniform vec3 camo_b : source_color = vec3(0.35, 0.25, 0.15);
uniform float camo_scale = 1.0;
uniform float roughness_value = 0.9;
uniform float metallic_value = 0.0;
// Deforma la malla con ruido (copas de árbol y rocas irregulares). 0 = sin deformar.
uniform float lumpiness = 0.0;
uniform float sway = 0.0;
// Cultivos que se aplastan al paso de los tanques (CropTrample): mapa de lo pisado sobre el plano
// XZ de la malla, que mide `trample_size` (0 = no es un cultivo). Donde está pisado, la malla se
// queda a `trample_height` de su altura y toma `trample_color`.
uniform sampler2D trample : filter_linear, repeat_disable, hint_default_black;
uniform vec2 trample_size = vec2(0.0);
uniform float trample_height = 0.1;
uniform vec3 trample_color : source_color = vec3(0.5, 0.42, 0.25);
// Hileras del cultivo a lo largo de Z y cuánto se ensanchan al tumbarse (para que la paja
// tumbada tape la calle entre hileras y lo pisado se vea como una franja entera).
uniform float trample_rows = 0.0;
uniform float trample_spread = 1.0;
// Lo quemado por explosiones (CropTrample.blast_at), mismo mapa que lo pisado.
uniform sampler2D scorch : filter_linear, repeat_disable, hint_default_black;
// Paisaje en MEDIO o ALTO (Scenery.apply_globals): grano de fotos CC0 en rocas, tejados y madera.
global uniform float scenery_photo;
global uniform sampler2D photo_rock;
global uniform sampler2D photo_roof;
global uniform sampler2D photo_slate;
global uniform sampler2D photo_wood;
global uniform sampler2D photo_metal;
global uniform sampler2D photo_rust;
global uniform sampler2D photo_rust_mask;
global uniform sampler2D photo_soil;

varying vec3 lp;
varying vec3 ln;
varying float node_seed;
varying float crushed;
varying float burnt;
// Escala del objeto (las mallas van en espacio unidad y se escalan): para medir en metros.
varying vec3 obj_scale;

void vertex() {
	node_seed = fract(sin(dot(NODE_POSITION_WORLD.xz, vec2(12.9898, 78.233))) * 43758.5453);
	if (lumpiness > 0.0) {
		vec3 dir = normalize(VERTEX + vec3(0.0001));
		vec2 key = dir.xz * 2.3 + dir.y * 1.7 + node_seed * 37.0;
		float bulge = textureLod(noise_tex, (key + 0.5) / 64.0 * 3.0, 0.0).r;
		VERTEX *= 1.0 + (bulge - 0.5) * lumpiness;
	}
	crushed = 0.0;
	burnt = 0.0;
	if (trample_size.x > 0.0) {
		crushed = textureLod(trample, VERTEX.xz / trample_size + 0.5, 0.0).r;
		burnt = textureLod(scorch, VERTEX.xz / trample_size + 0.5, 0.0).r;
		VERTEX.y *= mix(1.0, trample_height, crushed);
		if (trample_rows > 0.0) {
			float row = (floor((VERTEX.z / trample_size.y + 0.5) * trample_rows) + 0.5) / trample_rows - 0.5;
			float centre = row * trample_size.y;
			VERTEX.z = centre + (VERTEX.z - centre) * mix(1.0, trample_spread, crushed);
		}
	}
	if (sway > 0.0) {
		float phase = TIME * 1.1 + NODE_POSITION_WORLD.x * 0.3 + NODE_POSITION_WORLD.z * 0.2;
		VERTEX.x += sin(phase) * sway * (VERTEX.y + 0.5);
		VERTEX.z += cos(phase * 0.8) * sway * 0.6 * (VERTEX.y + 0.5);
	}
	lp = VERTEX;
	ln = NORMAL;
	obj_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec3 p = lp / scale;
	vec3 n = normalize(ln);
	float around = atan(p.z, p.x);
	float d = 0.0;
	float h = 0.0;
	float rough = roughness_value;
	float metal = metallic_value;
	// A lo lejos el grano fino se funde con su media para que no centellee.
	float lod = detail_fade(VERTEX, 60.0, 220.0);
	vec4 nz = mix(vec4(0.5), noise4(p.xz * 2.0 + p.y * 1.3), lod);
	vec4 fine = mix(vec4(0.5), noise4(p.xz * 9.0 + p.y * 7.0 + 2.0), detail_fade(VERTEX, 30.0, 100.0));
	float shade = 0.82 + nz.r * 0.2 + nz.g * 0.14;
	vec3 painted = apply_camo(base_color, camo_mode, camo_a, camo_b, camo_scale, lp);
	vec3 color = painted * shade;
	vec3 view_normal = NORMAL;

	if (pattern == 1) {
		// Corteza: surcos verticales irregulares.
		float ridges = noise4(vec2(around * 4.0, p.y * 1.2)).r;
		float furrow = smoothstep(0.35, 0.6, abs(ridges - 0.5) * 2.0 + fine.r * 0.3);
		float marks = smoothstep(0.7, 0.8, noise4(vec2(around * 1.5, p.y * 9.0)).g);
		d = max(1.0 - furrow, marks * 0.9) * 0.85;
		h = furrow * 0.02;
		color = mix(painted * shade, detail_color, clamp(d, 0.0, 1.0));
	} else if (pattern == 2) {
		// Follaje: racimos de hojas claros y huecos oscuros.
		vec2 leaf_uv = p.xz * 2.6 + vec2(p.y * 2.3, p.y * 3.1);
		vec4 clump = noise4(leaf_uv);
		vec2 turned = vec2(leaf_uv.x * 0.8 - leaf_uv.y * 0.6, leaf_uv.x * 0.6 + leaf_uv.y * 0.8);
		float leaves = noise4(turned * 2.7 + 5.0).g * 0.55 + noise4(leaf_uv * 4.3 + 9.0).b * 0.45;
		float depth = smoothstep(0.25, 0.7, clump.r * 0.6 + leaves * 0.4);
		float height_light = 0.6 + clamp(lp.y + 0.5, 0.0, 1.0) * 0.55;
		color = mix(painted * 0.55, mix(painted, detail_color, clump.b), depth) * height_light;
		color = mix(color, color * vec3(1.25, 1.2, 0.8), smoothstep(0.55, 0.85, leaves) * 0.4);
		// Tono distinto en cada árbol.
		color *= mix(vec3(0.9, 0.95, 0.9), vec3(1.12, 1.05, 0.9), node_seed);
		h = clump.r * 0.05;
		rough = 0.85;
	} else if (pattern == 3) {
		// Roca: facetas, estratos, grietas y liquen.
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		if (dot(facet, view_normal) < 0.0) {
			facet = -facet;
		}
		view_normal = normalize(mix(view_normal, facet, 0.75));
		float strata = groove(p.y * 1.4 + nz.r * 0.9, 0.05);
		float cracks = (1.0 - smoothstep(0.0, 0.04, abs(noise4(vec2(around * 1.3, p.y * 0.8) + 3.0).b - 0.5))) * step(0.45, nz.a);
		float lichen = smoothstep(0.62, 0.72, noise4(p.xz * 0.9 + p.y + 9.0).g) * max(n.y, 0.0);
		color = painted * (0.72 + nz.r * 0.3 + fine.r * 0.18);
		color = mix(color, detail_color, clamp(strata * 0.45 + cracks * 0.7, 0.0, 1.0));
		color = mix(color, vec3(0.3, 0.33, 0.16), lichen * 0.5);
		h = fine.g * 0.02 - cracks * 0.03 - strata * 0.012;
		rough = 0.95;
	} else if (pattern == 4) {
		// Chapa cilíndrica: aros, remaches y óxido.
		float hoop = groove(p.y * 2.5, 0.07);
		float seam = step(0.93, sin(around * 6.0));
		float rivets = hoop * step(0.5, fract(around * 7.0));
		float rust = smoothstep(0.58, 0.85, noise4(vec2(around * 2.0, p.y * 0.7) + 4.0).g);
		color = painted * (0.8 + nz.r * 0.3);
		color = mix(color, detail_color, clamp(hoop * 0.55 + seam * 0.4, 0.0, 1.0));
		color = mix(color, color * vec3(0.75, 0.45, 0.3), rust * 0.5);
		h = hoop * 0.012 + rivets * 0.004 - seam * 0.004;
		metal = max(metal, 0.45) * (1.0 - rust * 0.6);
		rough = mix(0.5, 0.9, rust);
	} else if (pattern == 5) {
		if (abs(n.y) < 0.1) {
			// Hastial: tablas verticales oscuras.
			float boards = groove((abs(n.x) > abs(n.z) ? p.z : p.x) * 6.0, 0.06);
			color = mix(detail_color * 2.2, vec3(0.4, 0.32, 0.23), 0.6) * (0.8 + fine.r * 0.3) * (1.0 - boards * 0.5);
			h = -boards * 0.01;
		} else {
			// Tejas solapadas en hileras.
			float rows = p.y * 5.0;
			float row = floor(rows);
			float fy = fract(rows);
			float cols = (abs(n.x) > abs(n.z) ? p.z : p.x) * 9.0 + mod(row, 2.0) * 0.5;
			float fx = fract(cols);
			float tile_lod = clamp(1.2 - fwidth(cols) * 2.0, 0.0, 1.0);
			float id = hash(vec2(floor(cols), row));
			float curve = sin(fx * 3.14159);
			float lap = 1.0 - smoothstep(0.0, 0.2, fy);
			color = painted * (0.72 + id * 0.45) * (0.7 + curve * 0.35 * tile_lod) * (0.78 + fy * 0.3);
			color = mix(color, detail_color, lap * 0.7 * tile_lod);
			float moss = smoothstep(0.6, 0.75, noise4(p.zy * 1.5 + node_seed * 9.0).r);
			color = mix(color, vec3(0.2, 0.24, 0.1), moss * 0.35);
			h = (fy * 0.035 + curve * 0.02) * tile_lod;
		}
	} else if (pattern == 6) {
		float fibre = noise4(vec2(p.x * 1.5 + p.z * 1.1, p.y * 24.0)).r;
		float bands = groove(p.x * 1.5 + noise4(p.yz * 4.0).r * 0.4, 0.05);
		color = painted * (0.7 + fibre * 0.5);
		color = mix(color, detail_color, bands * 0.6);
		h = fibre * 0.012 - bands * 0.008;
	} else if (pattern == 9) {
		// Trigal: por los lados, tallos verticales, más oscuros hacia el pie (entre ellos no llega
		// la luz); por arriba, el moteado de las espigas. Las olas del viento cruzan el campo y
		// lo aclaran a su paso (las mismas que mecen las espigas de wheat_cards.gdshader).
		vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 wind = normalize(vec2(0.8, 0.6));
		float along = dot(world.xz, wind);
		float across = dot(world.xz, vec2(-wind.y, wind.x));
		float gust = sin(along * 0.16 - TIME * 1.7 + noise(vec2(across * 0.05, along * 0.02)) * 4.0) * 0.5 + 0.5;
		gust *= gust;
		float high = clamp(lp.y / 1.3, 0.0, 1.0);
		if (n.y > 0.5) {
			float ears = noise4(lp.xz * 13.0).r * 0.6 + noise4(lp.xz * 31.0 + 4.0).g * 0.4;
			color = painted * vec3(0.98, 0.92, 0.75) * (0.65 + ears * 0.5) * mix(vec3(1.0), vec3(1.1, 1.04, 0.9), smoothstep(0.6, 0.85, ears));
		} else {
			float stalks = noise4(vec2((lp.x + lp.z) * 23.0, lp.y * 1.2)).r * 0.55 + noise4(vec2((lp.x - lp.z) * 57.0, lp.y * 2.0)).g * 0.45;
			color = painted * vec3(0.98, 0.9, 0.72) * mix(0.3, 0.95, pow(high, 0.8)) * (0.55 + stalks * 0.8);
			color = mix(color, detail_color * 0.55, smoothstep(0.55, 0.85, stalks) * 0.45 * (1.0 - high));
		}
		color *= 0.9 + gust * 0.24;
		h = (n.y > 0.5 ? noise4(lp.xz * 13.0).r : 0.0) * 0.03;
		rough = 0.85 - gust * 0.15;
	} else if (pattern == 7) {
		// Ladera: vegetación en lo llano, roca estratificada en lo escarpado.
		float broad = noise4(lp.xz * 0.045 + 3.0).r * 0.6 + noise4(lp.xz * 0.13 + 8.0).g * 0.4;
		float steep = 1.0 - smoothstep(0.76, 0.93, n.y + (nz.r - 0.5) * 0.14 + (broad - 0.5) * 0.16);
		float strata = groove(p.y * 2.2 + nz.g * 1.2, 0.08) * lod;
		vec3 rock = detail_color * 1.9 * (0.75 + nz.b * 0.4);
		// Con el paisaje detallado los estratos los pone la foto de la roca (abajo), no rayas.
		rock = mix(rock, rock * 0.72, strata * (1.0 - scenery_photo * 0.85));
		vec3 veg = painted * (0.5 + broad * 0.7 + nz.r * 0.2 + fine.r * 0.1);
		veg = mix(veg, veg * vec3(1.15, 1.05, 0.7), smoothstep(0.55, 0.8, nz.a));
		color = mix(veg, rock, steep);
		h = steep * (nz.b * 0.6 - strata * 0.3) + fine.g * 0.08;
		rough = 0.96;
	} else if (pattern == 8) {
		float fold = sin(p.z * 9.0 + nz.r * 4.0) * 0.5 + 0.5;
		float weave = noise4(p.zy * 40.0).r;
		color = painted * (0.75 + fold * 0.22 + weave * 0.12);
		h = fold * 0.02;
		rough = 1.0;
	} else if (pattern == 10) {
		// Arpillera: trama cruzada de hilo grueso, cada saco de un tono (por el sol y la tierra
		// con que se llenó), arrugas hacia las costuras y barro en la parte de abajo.
		vec3 m = lp * obj_scale;
		float warp = sin((m.x + m.z) * 95.0) * 0.5 + 0.5;
		float weft = sin(m.y * 95.0 + (m.x - m.z) * 20.0) * 0.5 + 0.5;
		float weave = mix(0.5, warp * weft + (1.0 - warp) * (1.0 - weft), detail_fade(VERTEX, 8.0, 30.0));
		float tone = noise4(m.xz * 1.3 + m.y * 2.0 + 8.0).r;
		float crease = smoothstep(0.55, 0.9, noise4(m.xz * 6.0 + m.y * 5.0).g);
		color = painted * (0.72 + tone * 0.38) * (0.86 + weave * 0.2) * (1.0 - crease * 0.18);
		color = mix(color, detail_color, smoothstep(0.5, 0.0, m.y) * 0.5);
		h = weave * 0.006 - crease * 0.015;
		rough = 1.0;
	}

	// (El bronce, como la campana, no se oxida así.)
	if (scenery_photo > 0.0 && pattern == 4 && !(base_color.r > 0.6 && base_color.g > 0.35)) {
		// Chapa pintada (bidones): grano de pintura gastada y, donde la máscara lo dice, el óxido
		// de verdad comiéndose la pintura; más en los aros y abajo, donde se acumula el agua.
		float close = scenery_photo * detail_fade(VERTEX, 50.0, 200.0);
		vec3 m = lp * obj_scale;
		vec2 wrap = vec2(around * 0.33 * max(obj_scale.x, 0.3), m.y) / 0.9 + node_seed * 3.0;
		vec3 grain = texture(photo_metal, wrap).rgb * 2.0;
		float eaten = texture(photo_rust_mask, wrap * 0.8 + 0.3).r;
		float low = 1.0 - smoothstep(-0.5, 0.1, lp.y);
		float hoop_rust = groove(p.y * 2.5, 0.12);
		float eaten2 = texture(photo_rust_mask, wrap * 2.1 + 0.7).r;
		float rust_f = smoothstep(0.5, 0.8, eaten * 0.55 + eaten2 * 0.45 + low * 0.35 + hoop_rust * 0.12 + (node_seed - 0.5) * 0.3);
		// Chorretones de óxido que bajan desde los aros.
		float streak = smoothstep(0.7, 0.9, noise4(vec2(around * 7.0, lp.y * 0.8)).r) * (1.0 - smoothstep(-0.2, 0.4, lp.y)) * 0.5;
		rust_f = max(rust_f, streak);
		// Óxido pardo de verdad (no naranja): el claroscuro de la foto sobre un pardo rojizo apagado.
		float rust_l = dot(texture(photo_rust, wrap * 1.3).rgb, vec3(0.333));
		vec3 rust_col = vec3(0.4, 0.22, 0.12) * (0.45 + rust_l * 1.1);
		// Pintura vieja: comida por el sol (más apagada) y con el grano de la chapa.
		vec3 faded = mix(painted, vec3(dot(painted, vec3(0.333))), 0.35) * 0.9;
		vec3 base = faded * mix(vec3(1.0), grain, 0.8) * (0.85 + nz.r * 0.2);
		color = mix(color, mix(base, rust_col, rust_f), close);
		rough = mix(rough, mix(0.55, 0.95, rust_f), close);
		metal = mix(metal, metal * (1.0 - rust_f), close);
		h += (rust_f * (texture(photo_rust, wrap * 3.0).r - 0.4) * 0.02) * close;
	}
	if (scenery_photo > 0.0 && pattern == 7) {
		// Taludes y laderas: terrones de la foto de tierra en lo llano y roca de verdad (en tres
		// proyecciones) en lo empinado; solo el claroscuro, el color es el del frente.
		float close = scenery_photo * detail_fade(VERTEX, 50.0, 220.0);
		vec3 m = lp * obj_scale;
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		float rock_l = dot(texture(photo_rock, m.zy / 4.0).rgb * w.x + texture(photo_rock, m.xz / 4.0).rgb * w.y + texture(photo_rock, m.xy / 4.0).rgb * w.z, vec3(0.666));
		float soil_l = dot(texture(photo_soil, m.xz / 2.6).rgb, vec3(0.666));
		float steep_l = 1.0 - smoothstep(0.7, 0.92, n.y);
		color *= mix(1.0, mix(soil_l, rock_l, steep_l), close);
		h += (mix(soil_l, rock_l, steep_l) - 1.0) * 0.05 * close;
	}
	if (scenery_photo > 0.0 && (pattern == 3 || pattern == 5 || pattern == 6)) {
		float close = scenery_photo * detail_fade(VERTEX, 60.0, 240.0);
		vec3 m = lp * obj_scale;
		if (pattern == 3) {
			// Roca: la foto en tres proyecciones, mezcladas según hacia dónde mira cada cara.
			vec3 w = pow(abs(n), vec3(4.0));
			w /= w.x + w.y + w.z;
			vec3 rock = (texture(photo_rock, m.zy / 3.0).rgb * w.x + texture(photo_rock, m.xz / 3.0).rgb * w.y + texture(photo_rock, m.xy / 3.0).rgb * w.z) * 2.0;
			color *= mix(vec3(1.0), rock, close);
			h += (dot(rock, vec3(0.33)) - 1.0) * 0.04 * close;
		} else if (pattern == 5 && abs(n.y) >= 0.1) {
			// Tejado: hiladas paralelas a la cumbrera. Pizarra si el tejado es oscuro.
			bool along_z = abs(n.x) > abs(n.z);
			float run = along_z ? m.z : m.x;
			float slope = dot(vec2(along_z ? m.x : m.z, m.y), normalize(vec2(n.y, -(along_z ? n.x : n.z))));
			bool slate = base_color.r < base_color.b * 1.3;
			vec3 tiles = slate ? texture(photo_slate, vec2(run, slope) / 2.2).rgb * 2.0 : texture(photo_roof, vec2(run, slope) / 2.4).rgb * 2.0;
			color = mix(color, painted * (0.9 + nz.r * 0.2) * tiles * mix(1.0, 0.85, lp.y + 0.5), close * 0.85);
			float relief = dot(tiles, vec3(0.33));
			h = mix(h, (relief - 0.6) * 0.024, close);
			rough = mix(rough, clamp((slate ? 0.57 : 0.83) + (1.0 - relief) * 0.14, 0.46, 0.97), close);
		} else if (base_color.r > 0.45 && base_color.g > 0.35 && base_color.b < 0.3) {
			// Paja (almiares, tejados de paja): hebras finas en vez de vetas de madera.
			float straw = noise4(vec2((m.x + m.z) * 14.0, m.y * 1.6)).r * 0.6 + noise4(vec2((m.x - m.z) * 33.0, m.y * 3.0)).g * 0.4;
			color *= mix(1.0, 0.72 + straw * 0.5, close);
			h += straw * 0.02 * close;
		} else {
			vec3 wood = texture(photo_wood, (m.xy + m.zy) / 1.6).rgb * 2.0;
			color *= mix(vec3(1.0), mix(vec3(1.0), wood, 0.7), close);
		}
	}
	// Lo aplastado: paja tumbada, más apagada y con vetas.
	color = mix(color, trample_color * (0.75 + fine.r * 0.5), crushed * 0.9);
	// Quemado: paja carbonizada, negra con pavesas grises.
	color = mix(color, vec3(0.05, 0.045, 0.04) * (0.6 + fine.g * 1.4), burnt * 0.95);
	vec3 no_glow = vec3(0.0);
	apply_damage(lp * obj_scale, fine.r, color, rough, h, no_glow);
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL = bump_normal(view_normal, VERTEX, h * detail_fade(VERTEX, 40.0, 110.0));
}
