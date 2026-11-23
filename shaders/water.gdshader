shader_type spatial;
render_mode cull_back;

#include "res://shaders/surface_common.gdshaderinc"

// Agua de río o arroyo: una cinta a ras de suelo. UV.x va de 0 a 1 de orilla a orilla y UV.y
// son metros a lo largo (la corriente baja por ahí). Más clara y con espuma en las orillas y
// en los vados; oscura en el centro. Con `frozen` es hielo con nieve encima.
// Azul marino apagado, con algo de verde en lo somero.
uniform vec3 deep_color : source_color = vec3(0.07, 0.11, 0.19);
uniform vec3 shallow_color : source_color = vec3(0.17, 0.22, 0.25);
uniform float width = 14.0;
uniform float flow = 1.2;
// Qué parte de la anchura es fondo somero (1 = todo vadeable).
uniform float shallows = 0.25;
uniform float frozen = 0.0;
// Paisaje en MEDIO o ALTO (Scenery): agua lisa y oscura como un espejo, que refleja el cielo
// (y en ALTO, la orilla y los árboles con las sondas de reflejo del río).
uniform float mirror = 0.0;
// Cielo que refleja el agua (Weather._apply): el del horizonte y el de más arriba.
global uniform vec3 water_sky;
global uniform vec3 water_sky_top;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float near = detail_fade(VERTEX, 30.0, 140.0);
	float across = abs(UV.x - 0.5) * 2.0;
	vec2 along = vec2(UV.x * width, UV.y);
	// Ondas que bajan con la corriente, a dos escalas.
	float t = TIME * flow;
	float w1 = noise4(vec2(along.x * 0.5, along.y * 0.16 - t * 0.22)).r;
	float w2 = noise4(vec2(along.x * 1.3 + 4.0, along.y * 0.5 - t * 0.5)).g;
	float w3 = noise4(p * 1.9 + vec2(t * 0.15, -t * 0.1)).b;
	float waves = w1 * 0.5 + w2 * 0.3 + w3 * 0.2;
	float shore = smoothstep(1.0 - shallows, 1.0, across + (w1 - 0.5) * 0.15);
	vec3 color = mix(deep_color, shallow_color, shore);
	color *= 0.85 + waves * mix(0.3, 0.08, mirror);
	// Espuma fina pegada a la orilla y rizos claros en la corriente.
	float foam = smoothstep(0.9, 1.0, across + (w2 - 0.5) * 0.12) * 0.5;
	float ripple = smoothstep(0.62, 0.7, w2 * 0.6 + w3 * 0.4) * (0.25 + shore * 0.5) * near;
	// Con el agua de espejo, apenas espuma: un hilo en la orilla.
	float froth = mix(1.0, 0.25, mirror * (1.0 - frozen));
	color = mix(color, vec3(0.72, 0.78, 0.76), clamp((foam + ripple * 0.35) * froth, 0.0, 1.0));
	float rough = 0.22 + shore * 0.15 + foam * 0.5;
	float h = waves * 0.05;
	if (frozen > 0.0) {
		float snow = smoothstep(0.4, 0.65, noise4(p * 0.3).r);
		vec3 ice = mix(vec3(0.55, 0.65, 0.7), vec3(0.88, 0.91, 0.94), snow);
		color = mix(color, ice * (0.9 + w3 * 0.1), frozen);
		rough = mix(rough, mix(0.2, 0.7, snow), frozen);
		h *= 1.0 - frozen;
	}
	float spec = 0.35;
	// La corriente: un oleaje suave que baja por el río (bandas que se alargan de orilla a orilla
	// y avanzan con el agua), un picado fino más rápido y motas de espuma que se ve que flotan
	// río abajo. Mueven el reflejo, que es lo que hace que el agua parezca viva.
	float run = UV.y - t * 0.9;
	vec2 q = vec2(along.x * 0.22, run * 0.34);
	float swell = noise4(q).r * 0.6 + noise4(q * 2.3 + 7.0).g * 0.4;
	// (Crestas alargadas de orilla a orilla: el picado de una corriente.)
	float chop = noise4(vec2(along.x * 0.45, UV.y * 2.6 - t * 1.5) + 3.0).b * 0.6 + noise4(vec2(along.x * 1.1, UV.y * 5.2 - t * 1.9) + 9.0).a * 0.4;
	float fleck = smoothstep(0.9, 0.96, noise4(vec2(along.x * 5.0, (UV.y - t * 1.05) * 5.0) + 11.0).a) * smoothstep(0.45, 0.7, noise4(vec2(along.x * 0.3, (UV.y - t * 1.05) * 0.3) + 5.0).r) * (1.0 - shore * 0.5) * near * (1.0 - frozen);
	if (mirror > 0.0) {
		// El agua de verdad apenas tiene color propio: casi todo lo que se ve es reflejo.
		// Más clara en las orillas (se ve el fondo) y oscura en lo hondo.
		float calm = mirror * (1.0 - foam * froth * 1.6) * (1.0 - frozen);
		color = mix(color, color * mix(0.32, 0.75, shore) + vec3(0.0, 0.012, 0.01), calm);
		rough = mix(rough, 0.06 + waves * 0.06 + ripple * 0.06 + shore * 0.04, clamp(calm, 0.0, 1.0));
		spec = mix(spec, 0.6, calm);
		h = h * mix(1.0, 0.35, calm) + (swell * 0.04 + chop * 0.014) * calm;
	}
	color = mix(color, vec3(0.62, 0.62, 0.58), fleck * 0.45);
	// Trazas de limo pardo arrastradas por la corriente, largas y lentas, más cerca de las orillas.
	float silt = smoothstep(0.64, 0.8, noise4(vec2(along.x * 0.32, UV.y * 0.055 - t * 0.04) + 21.0).r * 0.7 + noise4(vec2(along.x * 0.9, UV.y * 0.16 - t * 0.07) + 2.0).g * 0.3) * (0.55 + shore * 0.45) * (1.0 - frozen);
	color = mix(color, vec3(0.22, 0.15, 0.09), silt * 0.5);
	// Reflejo del cielo según el ángulo (Fresnel, algo exagerado: el cielo es mucho más luminoso
	// que la orilla, y es lo que hace que el agua se lea como agua y no como barro). Lo lejano
	// refleja el horizonte y lo cercano el cielo de más arriba, más oscuro: ese degradado liso,
	// apenas movido por las ondas, es lo que distingue el agua del suelo. Con hielo, nada.
	vec3 n_view = normalize(NORMAL);
	float facing = clamp(dot(n_view, normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 4.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW), n_view), 0.0)).xyz;
	vec3 sky = mix(water_sky, water_sky_top, smoothstep(0.03, 0.55, bounce.y));
	float sheen = clamp(0.12 + fresnel * 2.0, 0.0, 0.9) * (1.0 - foam) * (1.0 - frozen) * (1.0 - fleck) * mix(0.6, 1.0, mirror);
	// El oleaje aclara y oscurece el reflejo a bandas que bajan con la corriente.
	sheen *= 0.72 + (swell - 0.5) * 0.9 + (chop - 0.5) * 0.25 * near;
	// Destellos: crestas del picado que pillan de lleno el cielo (más a lo lejos).
	float glint = smoothstep(0.72, 0.82, chop * 0.7 + swell * 0.3) * clamp(fresnel * 2.5, 0.0, 1.0) * (1.0 - frozen);
	// El reflejo, teñido del azul marino del agua (apagado: el agua se lee azul, no del color del
	// cielo que tenga encima) y más flojo donde hay limo.
	vec3 tinted = mix(sky, vec3(0.2, 0.31, 0.5), 0.6);
	sheen *= 1.0 - silt * 0.6;
	ALBEDO = color * (1.0 - sheen * 0.5);
	EMISSION = tinted * sheen * 0.8 + sky * glint * 0.5;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = spec;
	NORMAL = bump_normal(NORMAL, VERTEX, h * near);
}
