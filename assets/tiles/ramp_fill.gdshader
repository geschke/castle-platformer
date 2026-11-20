shader_type canvas_item;
// Ramps (scripts/ramp.gd): the same seamless stone texture as the tiles, laid out in world
// coordinates. The vertex colour is a brightness factor (lit treads, darker risers and underside).

uniform sampler2D fill : source_color, repeat_enable, filter_nearest;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 surface = texture(fill, world_pos / vec2(textureSize(fill, 0))).rgb;
	COLOR = vec4(surface * COLOR.rgb, COLOR.a);
}
