shader_type canvas_item;
uniform float far_scale;
uniform float top_left;
varying vec2 sheet_point;
varying vec4 tint;
void vertex() {
	tint = COLOR;
	sheet_point = VERTEX / vec2(426.0,295.0);
}
void fragment() {
	float t = sheet_point.y;
	float width_at_y = mix(far_scale,1.0,t);
	vec2 uv = vec2((sheet_point.x-top_left*(1.0-t))/width_at_y,t/width_at_y);
	COLOR = tint * texture(TEXTURE,uv);
}
