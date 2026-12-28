shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Mist that drifts over the island's rim, and moonlight falling through it. Drawn twice: under everyone (low) and over the front (high).
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float angle = 0.785;
uniform float unit = 118.8;
uniform float low = 0.636;
uniform float mist = 1.0;
uniform float beams = 0.0;
uniform vec4 tint : source_color = vec4(0.42, 0.62, 0.95, 1.0);
varying vec2 at;

void vertex() { at = VERTEX + vec2(-1500.0, -1000.0); }

void fragment() {
	vec2 s = vec2(at.x, at.y / low) / unit;
	vec2 g = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * s;
	float n = texture(grain, g * 0.045 + vec2(TIME * 0.006, TIME * 0.002)).r * 0.65 + texture(grain, g * 0.13 - vec2(TIME * 0.009, 0.0)).r * 0.35;
	vec2 q = abs(g) - vec2(3.6, 2.1);      // clear over the field, thicker towards the rim
	float rim = smoothstep(0.0, 3.6, length(max(q, vec2(0.0))));
	float m = smoothstep(0.42, 0.78, n) * (0.10 + 0.55 * rim) * mist * (1.0 - smoothstep(7.5, 10.5, length(s)));
	float x = at.x * 0.86 + at.y * 0.5, ray = texture(grain, vec2(x * 0.00062 + TIME * 0.0016, 0.13)).r * 0.6 + texture(grain, vec2(x * 0.0021 - TIME * 0.001, 0.61)).r * 0.4;
	float b = smoothstep(0.52, 0.80, ray) * beams * exp(-pow((at.x * 0.5 - at.y * 0.86 - 150.0) / 760.0, 2.0)) * smoothstep(900.0, -500.0, at.y);
	vec3 moon = vec3(0.62, 0.80, 1.0);
	COLOR = vec4(tint.rgb * m * 0.75 + moon * b * 0.30, m * 0.62) * COLOR.a;
}
