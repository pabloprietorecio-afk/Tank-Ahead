shader_type canvas_item;

void vertex() {
	vec2 p = VERTEX;
	VERTEX = vec2(p.x - 0.13*p.y, p.y + 0.28*p.x);
}

void fragment() {
	vec3 color = texture(TEXTURE, UV).rgb;
	float luma = dot(color,vec3(0.30,0.59,0.11));
	vec2 edge = abs(UV*2.0-1.0);
	float corner = pow(edge.x,8.0) + pow(edge.y,8.0);
	float frame = floor(TIME*18.0);
	float grit = fract(sin(dot(floor(UV*vec2(350.0,230.0)),vec2(12.9898,78.233)) + mod(frame,127.0))*43758.5453);
	luma = clamp(luma + (grit-0.5)*0.024,0.0,1.0);
	float scan = 0.98 + 0.02*cos(FRAGCOORD.y*3.14159);
	COLOR = vec4((vec3(0.035,0.05,0.04) + luma*vec3(0.84,0.98,0.85))*scan, 1.0-smoothstep(0.91,1.0,corner));
}
