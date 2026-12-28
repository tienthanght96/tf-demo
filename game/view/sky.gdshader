shader_type canvas_item;
render_mode unshaded;
// What the island floats over: a sea of cloud under the moon. It turns with the camera and never gets bright, so light on the island reads.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float angle = 0.785;
uniform float unit = 118.8;
uniform float low = 0.636;
uniform float dim = 0.0;
varying vec2 at;

void vertex() { at = VERTEX + vec2(-2400.0, -1600.0); }

float cloud(vec2 p) {
	vec2 w = vec2(texture(grain, p * 0.021 + TIME * 0.0011).r, texture(grain, p * 0.021 + 0.37 - TIME * 0.0009).r) - 0.5;
	return texture(grain, p * 0.026 + w * 0.16 + vec2(TIME * 0.0022, 0.0)).r * 0.62 + texture(grain, p * 0.083 + w * 0.3 - vec2(0.0, TIME * 0.003)).r * 0.27 + texture(grain, p * 0.21 + w * 0.4).r * 0.11;
}

void fragment() {
	vec2 s = vec2(at.x, at.y / low) / unit;
	vec2 g = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * s;
	float n = cloud(g), up = cloud(g + vec2(0.55, 0.55) * mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))));
	float body = smoothstep(0.36, 0.66, n), rim = clamp((n - up) * 5.0, 0.0, 1.0) * body;
	vec3 deep = mix(vec3(0.030, 0.040, 0.125), vec3(0.055, 0.085, 0.215), smoothstep(-900.0, 700.0, at.y));
	vec3 c = mix(deep, vec3(0.105, 0.150, 0.330), body);
	c += vec3(0.30, 0.44, 0.72) * rim * 0.55;
	c += vec3(0.42, 0.16, 0.50) * smoothstep(0.52, 0.8, texture(grain, g * 0.012 + 0.6).r) * 0.22 * (0.4 + body);
	vec2 star = fract(g * 2.2) - 0.5, id = floor(g * 2.2);
	float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
	c += vec3(0.8, 0.9, 1.0) * step(0.86, h) * exp(-dot(star, star) * 420.0) * (1.0 - body) * (0.6 + 0.4 * sin(TIME * (1.0 + h * 2.0) + h * 40.0));
	// the island lights the mist right under it
	c += vec3(0.10, 0.28, 0.42) * exp(-dot(s, s) * 0.012) * (0.35 + body * 0.65);
	COLOR = vec4(c * mix(1.0, 0.45, dim), 1.0);
}
