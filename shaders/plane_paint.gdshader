shader_type spatial;
render_mode cull_back;

#include "res://shaders/surface_common.gdshaderinc"

// Pintura de los aviones (ver PlaneModel): camuflaje de la época por bando y frente, marcas
// nacionales, bandas de teatro, franjas de invasión, líneas de paneles, desconchones, hollín
// de los escapes y suciedad. Todo en coordenadas del modelo (metros; morro hacia -Z).
// UV.x = parte (PlaneModel.Part); UV.y = fracción a lo largo de la pieza.
uniform vec3 top_a : source_color = vec3(0.3, 0.35, 0.2);
uniform vec3 top_b : source_color = vec3(0.4, 0.3, 0.2);
uniform vec3 belly : source_color = vec3(0.6, 0.65, 0.7);
// 0 liso, 1 manchas, 2 astillas.
uniform int pattern = 0;
// Metal sin pintar (los Mustang y B-17 de 1944).
uniform float metal = 0.0;
// 0 RAF, 1 EE. UU., 2 Alemania, 3 URSS.
uniform int nation = 0;
// Costados del color de la panza con manchas (cazas alemanes).
uniform float side_mottle = 0.0;
uniform float plane_length = 9.5;
uniform float half_span = 5.5;
uniform float fus_w = 0.5;
uniform float fus_h = 0.75;
// Marcas: alas (x, z del centro, radio), fuselaje (z, y, radio) y deriva (z, y, radio).
uniform vec3 wing_mark = vec3(3.5, -0.5, 0.6);
uniform vec3 fus_mark = vec3(1.7, 0.0, 0.4);
uniform vec3 fin_mark = vec3(4.2, 1.2, 0.35);
// Banda del fuselaje (blanca en África, amarilla en el Este, «Sky» de la RAF) y puntas de las
// alas por debajo (amarillas en el Este). Alfa 0 = no llevan.
uniform vec4 band : source_color = vec4(0.0);
uniform float band_z = 3.0;
uniform vec4 under_tips : source_color = vec4(0.0);
// Franjas de invasión: si las lleva, ancho de cada franja, dónde empiezan en el ala y en el fuselaje.
uniform float stripes = 0.0;
uniform float stripe_w = 0.46;
uniform float stripe_x = 2.5;
uniform float stripe_z = 2.8;
uniform vec3 spinner : source_color = vec3(0.1);
// Escapes: z donde empiezan, si los hay (1) y altura de la fila.
uniform vec3 exhaust = vec3(0.0);

varying vec3 lp;
varying vec3 ln;
varying float part;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	part = UV.x;
}

// Estrella de cinco puntas (distancia con signo; negativa dentro). Inigo Quilez, licencia MIT.
float star5(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-0.809016994375, -0.587785252292);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

// Marca nacional en p (m, centrada; +y hacia arriba de la marca), de radio R. Devuelve color y
// cobertura. `kind`: 0 ala por arriba, 1 ala por abajo, 2 fuselaje.
vec4 insignia(vec2 p, float R, int kind) {
	float r = length(p) / R;
	vec3 red = vec3(0.62, 0.1, 0.08);
	vec3 white = vec3(0.86, 0.86, 0.82);
	if (nation == 0) {
		vec3 blue = vec3(0.12, 0.15, 0.3);
		if (kind == 0) {
			if (r < 0.5) return vec4(red, 1.0);
			if (r < 1.0) return vec4(blue, 1.0);
		} else if (kind == 1) {
			if (r < 0.4) return vec4(red, 1.0);
			if (r < 0.62) return vec4(white, 1.0);
			if (r < 1.0) return vec4(blue, 1.0);
		} else {
			if (r < 0.38) return vec4(red, 1.0);
			if (r < 0.58) return vec4(white, 1.0);
			if (r < 0.88) return vec4(blue, 1.0);
			if (r < 1.0) return vec4(0.88, 0.72, 0.15, 1.0);
		}
		return vec4(0.0);
	}
	if (nation == 1) {
		vec3 blue = vec3(0.1, 0.14, 0.32);
		vec2 q = abs(p) / R;
		bool bars = q.x < 2.0 && q.y < 0.26 && q.x > 0.6;
		bool outline = q.x < 2.08 && q.y < 0.34;
		if (star5(p / R, 0.95, 0.38) < 0.0 || bars) return vec4(white, 1.0);
		if (r < 1.0 || outline) return vec4(blue, 1.0);
		return vec4(0.0);
	}
	if (nation == 2) {
		vec2 q = abs(p) / R;
		float arm = 0.2;
		bool bar = (q.x < 1.0 && q.y < arm) || (q.y < 1.0 && q.x < arm);
		bool edge = (q.x < 1.0 + 0.0 && q.y < arm + 0.14) || (q.y < 1.0 && q.x < arm + 0.14);
		if (bar) return vec4(0.05, 0.05, 0.05, 1.0);
		if (edge) return vec4(white, 1.0);
		return vec4(0.0);
	}
	float d = star5(p / R, 1.0, 0.4);
	if (d < 0.0) return vec4(0.7, 0.08, 0.06, 1.0);
	if (d < 0.07) return vec4(white, 1.0);
	if (d < 0.11) return vec4(0.7, 0.08, 0.06, 1.0);
	return vec4(0.0);
}

void fragment() {
	int pt = int(part + 0.5);
	vec3 n = normalize(ln);
	float fade = detail_fade(VERTEX, 25.0, 180.0);
	// Coordenadas del camuflaje: vistas desde arriba en alas y lomo, de lado en los costados.
	vec2 cp = abs(n.y) > 0.45 ? lp.xz : vec2(lp.z, lp.y + 13.0 * step(0.0, lp.x));
	float camo = 0.0;
	if (pattern == 1) {
		camo = smoothstep(0.46, 0.54, fbm(cp * 0.42 + 3.0));
	} else if (pattern == 2) {
		// Astillas: parches de bordes rectos, de una rejilla girada.
		vec2 g = vec2(dot(cp, vec2(0.83, 0.56)) * 0.34, dot(cp, vec2(-0.42, 0.91)) * 0.3);
		camo = step(0.5, hash(floor(g) + 11.0));
	}
	vec3 top = mix(top_a, top_b, camo);
	// Lomo y panza: el corte serpentea un poco por los costados.
	float wave = (fbm(lp.zx * 0.5) - 0.5) * 0.3;
	float lower = pt == 0 || pt == 6 ? -0.3 + wave : 0.0;
	bool under = n.y < lower;
	vec3 col = under ? belly : top;
	if (side_mottle > 0.5 && (pt == 0 || pt == 3) && !under && n.y < 0.62) {
		// Costados claros con manchas suaves de los dos grises.
		float m = smoothstep(0.58, 0.68, fbm(cp * 1.4));
		col = mix(belly, mix(top_a, top_b, step(0.5, fbm(cp * 0.7 + 5.0))), m * 0.85);
	}
	if (metal > 0.5) {
		// Aluminio a paneles, cada uno de un tono, y el panel antirreflejos delante de la cabina.
		float panel = hash(floor(vec2(lp.z / 0.9, lp.x / 1.1 + lp.y / 0.6)) + 3.0);
		col = top_a * (0.92 + panel * 0.14);
		if (pt == 0 && n.y > 0.35 && lp.z < -plane_length * 0.5 + plane_length * 0.4) {
			col = vec3(0.29, 0.28, 0.2);
		}
	}
	float painted = metal > 0.5 ? 0.0 : 1.0;
	// Banda del fuselaje.
	if (band.a > 0.5 && pt == 0 && abs(lp.z - band_z) < 0.32) {
		col = band.rgb;
		painted = 1.0;
	}
	if (under_tips.a > 0.5 && pt == 1 && n.y < 0.0 && abs(lp.x) > half_span * 0.82) {
		col = under_tips.rgb;
		painted = 1.0;
	}
	// Franjas de invasión: tres blancas y dos negras alrededor de cada ala y de la cola.
	if (stripes > 0.5) {
		float d = -1.0;
		if (pt == 1) d = abs(lp.x) - stripe_x;
		if (pt == 0) d = lp.z - stripe_z;
		if (d >= 0.0 && d < stripe_w * 5.0) {
			int k = int(d / stripe_w);
			col = (k % 2 == 0) ? vec3(0.85, 0.85, 0.82) : vec3(0.05, 0.05, 0.05);
			painted = 1.0;
		}
	}
	// Marcas nacionales.
	vec4 mark = vec4(0.0);
	if (pt == 1) {
		float side = sign(lp.x);
		vec2 p = vec2(lp.x - side * wing_mark.x, -(lp.z - wing_mark.y));
		bool top_side = n.y > 0.0;
		bool show = true;
		if (nation == 1) show = top_side ? lp.x < 0.0 : lp.x > 0.0;
		if (nation == 3) show = !top_side;
		if (show) mark = insignia(p, wing_mark.z, top_side ? 0 : 1);
	} else if (pt == 0 && abs(n.x) > 0.3) {
		mark = insignia(vec2(lp.z - fus_mark.x, lp.y - fus_mark.y), fus_mark.z, 2);
	} else if (pt == 3) {
		vec2 p = vec2(lp.z - fin_mark.x, lp.y - fin_mark.y);
		if (nation == 3) {
			mark = insignia(p, fin_mark.z, 2);
		} else if (nation == 0 && abs(p.x) < fin_mark.z * 1.1 && abs(p.y) < fin_mark.z * 1.6) {
			// Franjas de la deriva de la RAF: roja delante, blanca y azul.
			float f = (p.x / (fin_mark.z * 1.1)) * 0.5 + 0.5;
			mark = vec4(f < 0.36 ? vec3(0.62, 0.1, 0.08) : (f < 0.5 ? vec3(0.86, 0.86, 0.82) : vec3(0.12, 0.15, 0.3)), 1.0);
		}
	}
	if (mark.a > 0.5) {
		col = mark.rgb;
		painted = 1.0;
	}
	// Piezas que no llevan pintura de camuflaje.
	float rough = 0.7;
	float metallic = 0.0;
	if (pt == 5) {
		col = spinner;
		if (nation == 2 && spinner.r < 0.2) {
			// Espiral blanca en el buje (cazas alemanes de 1943-44).
			float a = atan(lp.y, lp.x) / 6.2831;
			if (fract(a + lp.z * 1.4) < 0.16) col = vec3(0.85, 0.85, 0.82);
		}
		painted = 1.0;
	} else if (pt == 4) {
		// Frente del motor radial: cilindros oscuros en estrella.
		float a = atan(lp.y, lp.x) / 6.2831;
		col = vec3(0.07) + vec3(0.07) * step(0.5, fract(a * 14.0)) * smoothstep(0.1, 0.5, length(lp.xy) / fus_w);
		rough = 0.5;
		metallic = 0.5;
		painted = 0.0;
	} else if (pt == 8) {
		col = vec3(0.03);
		painted = 1.0;
	} else if (pt == 9) {
		// Casco de cuero y chaqueta.
		col = vec3(0.2, 0.14, 0.09);
		rough = 0.8;
		painted = 1.0;
	} else if (pt == 10) {
		col = vec3(0.11, 0.08, 0.06);
		rough = 0.5;
		metallic = 0.6;
		painted = 0.0;
	}
	// Desgaste: líneas de paneles, bordes de ataque y la zona de pisar junto a la cabina pelados,
	// hollín de los escapes, aceite bajo el morro y la pintura apagada por el sol.
	vec3 bare = vec3(0.6, 0.61, 0.63);
	if (pt <= 3 || pt == 6) {
		float lines = 0.0;
		if (pt == 0 || pt == 6) {
			lines = max(groove(lp.z / 0.85, 0.012), groove(lp.y / 0.55 + 0.3, 0.01) * step(abs(n.y), 0.7));
		} else {
			lines = max(groove(lp.x / 1.2, 0.01), groove(lp.z / 0.95 + 0.2, 0.012));
		}
		col *= 1.0 - lines * 0.22 * fade;
		if (pt != 0 && pt != 6 && n.z < -0.7) {
			float chip = smoothstep(0.62, 0.7, fbm(lp.xy * 6.0));
			col = mix(col, bare, chip * 0.75 * painted);
		}
		if (pt == 1 && n.y > 0.5 && abs(lp.x) < fus_w + 1.1) {
			float chip = smoothstep(0.7, 0.74, fbm(lp.xz * 7.0));
			col = mix(col * 0.92, bare, chip * 0.6 * painted);
		}
		if (exhaust.y > 0.5 && pt == 0 && abs(n.x) > 0.15) {
			float dz = lp.z - exhaust.x;
			float reach = plane_length * 0.32;
			if (dz > 0.0 && dz < reach) {
				float y0 = exhaust.z - dz * 0.05;
				float spread = 0.12 + dz * 0.07;
				float soot = smoothstep(0.0, 0.25, dz) * (1.0 - dz / reach) * exp(-pow((lp.y - y0) / spread, 2.0));
				soot *= 0.55 + 0.45 * fbm(vec2(lp.z * 1.5, lp.y * 12.0));
				col = mix(col, vec3(0.05, 0.045, 0.04), clamp(soot * 0.85, 0.0, 1.0));
			}
		}
		if (n.y < -0.3 && lp.z < -plane_length * 0.1) {
			float oil = smoothstep(0.55, 0.8, fbm(vec2(lp.x * 7.0, lp.z * 0.6)));
			col = mix(col, vec3(0.07, 0.06, 0.05), oil * 0.5);
		}
		col *= 0.9 + 0.16 * fbm(lp.xz * 0.6 + lp.y * 0.3);
		col = mix(col, col * 1.1 + 0.02, max(n.y, 0.0) * 0.35);
		rough = mix(0.62, 0.8, fbm(lp.xz * 2.0));
		if (metal > 0.5 && painted < 0.5) {
			rough = 0.28 + 0.12 * hash(floor(vec2(lp.z / 0.9, lp.x / 1.1)));
			metallic = 0.85;
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metallic;
}
