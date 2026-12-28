shader_type canvas_item;
// One frame of the game: a part of it, in blocks of `block` screen dots, darkened for a title, in few colours when it is an old screen.
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);
uniform float block = 1.0;
uniform float dark = 0.0;
uniform float few = 0.0;
uniform vec2 dots = vec2(1920.0, 1080.0);
void fragment() {
	vec2 p = UV * dots;
	vec2 q = block > 1.5 ? (floor(p / block) + 0.5) * block : p;
	vec3 c;
	if (block > 1.5) {
		c = vec3(0.0);
		for (int i = 0; i < 16; i++) {      // the middle of the block is not enough: sparks would blink
			vec2 o = (vec2(float(i % 4), float(i / 4)) - 1.5) * 0.25 * block;
			c += texture(TEXTURE, part.xy + part.zw * clamp((q + o) / dots, 0.0, 1.0)).rgb / 16.0;
		}
	} else {
		c = texture(TEXTURE, part.xy + part.zw * UV).rgb;
	}
	if (few > 0.0) {
		ivec2 b = ivec2(p / 4.0) % 2;
		float d = (float(b.x ^ b.y) * 2.0 + float(b.y)) / 4.0 - 0.375;
		c = mix(c, floor(c * 6.0 + 0.5 + d * 0.9) / 6.0, few);
	}
	COLOR = vec4(mix(c, c * c * vec3(0.30, 0.26, 0.5), dark), 1.0);
}
