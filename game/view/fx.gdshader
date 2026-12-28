shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// One frame of a painted effect melting into the next, laid over the scene as light: the brighter it is, the more it adds and the less it
// hides. The upper two thirds of the sheet are the light on black, the lower third is how much it hides, at half size.
uniform vec2 step_ = vec2(0.0);   // from this frame to the next, on the sheet
uniform float k = 0.0;
uniform float light = 0.5;
uniform float gain = 1.05;

#define AT(uv) vec4(texture(TEXTURE, uv).rgb, texture(TEXTURE, vec2((uv).x * 0.5, (uv).y * 0.5 + 0.6666667)).r)

void fragment() {
	vec4 c = mix(AT(UV), AT(UV + step_), k);
	float bright = max(c.r, max(c.g, c.b));
	COLOR = vec4(c.rgb * gain * COLOR.rgb, c.a * (1.0 - light * smoothstep(0.1, 0.85, bright))) * COLOR.a;
}
