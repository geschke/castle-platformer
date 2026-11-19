shader_type canvas_item;
render_mode unshaded;
// Light rim around Arnold's whole silhouette (used on a CanvasGroup that holds all puppet
// parts, so the joints get no lines). Like a bit of back light: dark trousers stay readable
// in front of a dark wall. Strength, width and colour are set from player_visual.gd.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float width = 1.0;                 // screen pixels
uniform vec4 rim_color : source_color = vec4(0.92, 0.88, 0.75, 0.3);

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 dir = vec2(cos(float(i) * 0.785398), sin(float(i) * 0.785398));
		around = max(around, textureLod(screen_texture, SCREEN_UV + dir * width * SCREEN_PIXEL_SIZE, 0.0).a);
	}
	COLOR = mix(vec4(rim_color.rgb, rim_color.a * around), c, c.a);
}
