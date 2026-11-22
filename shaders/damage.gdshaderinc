// Impactos en un edificio (BuildingDamage): hasta 6 puntos en el espacio de la malla, en metros,
// con su radio en .w. Alrededor de cada uno: el boquete (negro, con el borde mellado), el anillo
// de ladrillo o piedra rota que deja al aire y el tizne de la explosión, que se va apagando.
// Necesita surface_common.gdshaderinc (noise4).
uniform vec4 damage[6];
uniform int damage_count = 0;

// x = boquete, y = borde roto, z = tizne (0..1).
vec3 damage_at(vec3 p) {
	vec3 r = vec3(0.0);
	for (int i = 0; i < damage_count; i++) {
		vec4 d = damage[i];
		vec3 q = p - d.xyz;
		float rag = noise4(vec2(q.x + q.z, q.y) * 2.6 + float(i) * 7.3).r * 0.6 + noise4(vec2(q.x - q.z, q.y) * 6.1 + float(i) * 3.1).g * 0.4;
		float dist = length(q) / max(d.w, 0.05) + (rag - 0.5) * 0.45;
		r.x = max(r.x, 1.0 - smoothstep(0.36, 0.44, dist));
		r.y = max(r.y, 1.0 - smoothstep(0.48, 0.72, dist));
		r.z = max(r.z, (1.0 - smoothstep(0.6, 1.75, dist)) * (0.75 + rag * 0.25));
	}
	return r;
}

// Aplica los impactos al color, la rugosidad, el relieve y la luz propia (ventanas encendidas).
void apply_damage(vec3 p, float grain, inout vec3 color, inout float rough, inout float h, inout vec3 emission) {
	if (damage_count <= 0) {
		return;
	}
	vec3 dm = damage_at(p);
	vec3 rim = mix(vec3(0.42, 0.37, 0.31), vec3(0.47, 0.28, 0.2), step(0.55, grain)) * (0.55 + grain * 0.6);
	color *= 1.0 - dm.z * 0.78;
	color = mix(color, rim, dm.y * (1.0 - dm.x));
	color = mix(color, vec3(0.012, 0.011, 0.01), dm.x);
	emission *= 1.0 - clamp(dm.z * 1.6, 0.0, 1.0);
	rough = mix(rough, 1.0, max(dm.y, dm.z * 0.5));
	h += dm.y * (1.0 - dm.x) * grain * 0.05 - dm.x * 0.08;
}
