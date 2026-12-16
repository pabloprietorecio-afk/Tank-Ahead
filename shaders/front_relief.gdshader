shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cartography : source_color, filter_linear_mipmap;
uniform sampler2D elevation : filter_linear;
void vertex(){
	vec2 step_uv = vec2(0.008,0.015);
	float h = textureLod(elevation,UV,0.0).r;
	VERTEX.y += h*2.7;
	float dx = textureLod(elevation,UV+vec2(step_uv.x,0),0.0).r-textureLod(elevation,UV-vec2(step_uv.x,0),0.0).r;
	float dz = textureLod(elevation,UV+vec2(0,step_uv.y),0.0).r-textureLod(elevation,UV-vec2(0,step_uv.y),0.0).r;
	NORMAL = normalize(vec3(-2.7*dx/(20.0*step_uv.x),1.0,-2.7*dz/(11.2*step_uv.y)));
}
void fragment(){
	ALBEDO = texture(cartography,UV).rgb;
	ROUGHNESS = 1.0;
}
