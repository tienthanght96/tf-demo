shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Half of a large effect: what is in front of the fighter standing in it, or what is behind. The two halves add up to the whole at every
// point, so no edge shows where they meet. The picture: light on black above; below it, at half size, how much it hides and how much is front.
uniform sampler2D next_ : filter_linear;
uniform float k = 0.0;
uniform bool front = false;
uniform float light = 0.35;
uniform float gain = 1.0;

void fragment() {
	vec2 hide = vec2(min(UV.x * 0.5, 0.4985), UV.y * 0.5 + 0.6666667), near = vec2(max(UV.x * 0.5 + 0.5, 0.5015), hide.y);
	vec3 a = texture(TEXTURE, UV).rgb, b = texture(next_, UV).rgb, c = mix(a, b, k);
	float cover = mix(texture(TEXTURE, hide).r, texture(next_, hide).r, k);
	float share = mix(texture(TEXTURE, near).r, texture(next_, near).r, k);
	share = front ? share : 1.0 - share;
	float bright = max(c.r, max(c.g, c.b));
	COLOR = vec4(c * gain * COLOR.rgb, cover * (1.0 - light * smoothstep(0.1, 0.85, bright))) * share * COLOR.a;
}
