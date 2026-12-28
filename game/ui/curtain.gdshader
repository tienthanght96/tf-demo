shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Night mist that closes over the island from its edges and opens again from the middle. The seam between mist and picture carries a
// soft light in the colours of the team; inside the mist hang a few stars.
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float k = 1.0;          // 0 all open .. 1 all closed
uniform float t = 0.0;
uniform float ratio = 1.7778;
uniform float shine = 1.0;
uniform vec3 one : source_color = vec3(0.4, 0.7, 1.0);
uniform vec3 two : source_color = vec3(0.7, 0.5, 1.0);
varying vec2 uv;

void vertex() { uv = UV; }

float n(vec2 p) { return textureLod(grain, p, 0.0).r; }
float cloud(vec2 p) { return n(p) * 0.55 + n(p * 2.1 + 0.37) * 0.30 + n(p * 4.7 + 0.71) * 0.15; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }

float star(vec2 p, float size, float many) {
	vec2 c = floor(p * size), f = fract(p * size) - 0.5;
	float h = hash(c);
	vec2 at = vec2(hash(c + 3.1), hash(c + 7.7)) * 0.6 - 0.3;
	float d = length(f - at);
	return step(1.0 - many, h) * exp(-d * d * 160.0) * (0.45 + 0.55 * sin(t * (1.0 + 2.0 * h) + h * 40.0));
}

void fragment() {
	vec2 p = (uv - 0.5) * vec2(ratio, 1.0);
	vec2 w = vec2(cloud(p * 0.22 + vec2(t * 0.020, 0.0)), cloud(p * 0.22 + vec2(3.3, t * 0.026))) - 0.5;
	float c = cloud(p * 0.34 + w * 0.42 + vec2(t * 0.035, -t * 0.012));
	float r = length(p * vec2(0.86, 1.18));
	float edge = mix(1.45, -0.62, k);                 // where the mist stands now, from beyond the corners to nothing
	float d = r - edge + (c - 0.5) * 1.15;            // above 0: covered
	float cover = smoothstep(-0.02, 0.26, d);
	float live = smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.93, 1.0, k));
	float seam = (exp(-pow((d - 0.03) / 0.030, 2.0)) * 0.34 + exp(-pow((d - 0.07) / 0.13, 2.0)) * 0.30) * live;   // a thin line and the glow around it
	vec3 night = mix(vec3(0.020, 0.032, 0.085), vec3(0.075, 0.095, 0.215), smoothstep(0.30, 0.72, c));
	vec3 hue = mix(one, two, smoothstep(-0.7, 0.7, p.x + (c - 0.5) * 1.6));
	night += mix(hue, vec3(0.30, 0.42, 1.0), 0.55) * pow(max(0.0, c - 0.36), 1.5) * 0.95;
	night += hue * exp(-max(0.0, d - 0.08) * 6.0) * 0.16 * live;                     // the light reaches a little way into the mist
	night *= 1.0 - 0.45 * smoothstep(0.45, 1.25, r);
	vec2 q = p + vec2(t * 0.004, 0.0);
	night += vec3(0.85, 0.92, 1.0) * (star(q, 13.0, 0.16) * 0.55 + star(q + 5.0, 26.0, 0.10) * 0.30);
	vec3 light = mix(hue, vec3(1.0), 0.30 * smoothstep(0.3, 0.6, seam)) * seam * shine;
	COLOR = vec4(night * cover + light, clamp(cover, 0.0, 1.0));      // what shines is added, it lays no veil over the picture
}
