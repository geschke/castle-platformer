shader_type canvas_item;
// Tiles carry only their shape and shading (see tools/build_tiles.gd). The surface comes from a
// large seamless texture laid out in world coordinates, so neighbouring tiles always fit together.
//   TEXTURE (atlas): R = brightness factor / 2, G = extra light, A = coverage

uniform sampler2D fill : source_color, repeat_enable, filter_nearest;
// Colour factor for the surface (the background is darker and a bit cooler, so Arnold's dark
// trousers stand out; see BG_TINT in tools/build_tiles.gd).
uniform vec3 tint : source_color = vec3(1.0);

varying vec2 world_pos;
varying vec4 vertex_color;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vertex_color = COLOR;
}

void fragment() {
	vec4 shape = texture(TEXTURE, UV);
	vec3 surface = texture(fill, world_pos / vec2(textureSize(fill, 0))).rgb * tint;
	COLOR = vec4(surface * shape.r * 2.0 + vec3(shape.g), shape.a) * vertex_color;
}
