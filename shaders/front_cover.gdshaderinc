// Cobertura continua en metros de mundo, compartida por el suelo y las matas.
float front_cover(vec2 p) {
	vec2 q = vec2(dot(p, vec2(0.083, 0.045)), dot(p, vec2(-0.027, 0.049)));
	vec2 i = floor(q);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(q));
	vec4 k = dot(i, vec2(127.1, 311.7)) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 n = fract(sin(k) * 4375.5);
	return mix(mix(n.x, n.y, w.x), mix(n.z, n.w, w.x), w.y);
}
