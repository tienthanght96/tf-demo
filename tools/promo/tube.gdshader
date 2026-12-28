shader_type canvas_item;
// An old television: a bent glass, 270 lines, dots of three colours, light that runs over, snow and a picture that slips.
uniform sampler2D screen : filter_linear, repeat_disable;
uniform float time = 0.0;
uniform float open = 1.0;       // 0 off .. 1 on: the picture opens from a line
uniform float snow = 0.0;
uniform float slip = 0.0;       // how badly the picture tears
uniform float white = 0.0;
const vec2 DOTS = vec2(1920.0, 1080.0);
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec3 pick(vec2 u) { return texture(screen, u).rgb; }
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c *= 1.0 + vec2(c.y * c.y, c.x * c.x) * vec2(0.016, 0.028) + 0.004;
	vec2 u = c * 0.5 + 0.5;
	vec2 far = abs(c) - vec2(1.0) + vec2(0.045, 0.08);
	float edge = length(max(far / vec2(0.045, 0.08), 0.0));
	float inside = 1.0 - smoothstep(0.94, 1.0, edge);
	// on and off: a bright line that opens
	float tall = max(0.003, smoothstep(0.25, 1.0, open));
	float wide = smoothstep(0.0, 0.3, open);
	vec2 v = (u - 0.5) / vec2(max(wide, 0.001), tall) + 0.5;
	inside *= step(abs(v.x - 0.5), 0.5) * step(abs(v.y - 0.5), 0.5) * step(0.001, open);
	float line = floor(v.y * 270.0);
	float tear = slip * (hash(vec2(floor(line / 9.0), floor(time * 24.0))) - 0.5) * 0.09 * step(0.45, hash(vec2(floor(line / 17.0), floor(time * 18.0) + 3.0)));
	float bar = smoothstep(0.06, 0.0, abs(fract(v.y + time * 0.9) - 0.5)) * slip;
	v.x += tear + bar * 0.02 * sin(line * 0.9);
	v.y = mix(v.y, fract(v.y + slip * 0.35 * step(0.8, slip)), step(0.8, slip));
	float off = 0.00045 + 0.0008 * abs(c.x) + slip * 0.004;
	vec3 s = vec3(pick(v + vec2(off, 0.0)).r, pick(v).g, pick(v - vec2(off, 0.0)).b);
	vec3 halo = vec3(0.0);
	for (int i = 0; i < 16; i++) {      // light runs over from what is bright
		float a = float(i) * 2.39996; float r = sqrt(float(i) + 0.5) * 5.5;
		vec3 h = pick(v + vec2(cos(a), sin(a)) * r / DOTS); halo += h * h;
	}
	s += halo / 16.0 * 0.22;
	float l = dot(s, vec3(0.3, 0.59, 0.11));
	float beam = 0.5 + 0.5 * cos(6.28318 * (v.y * 270.0 - 0.5));
	s *= mix(0.70 + 0.44 * beam, 1.0, 0.35 + 0.45 * clamp(l, 0.0, 1.0));
	int m = int(FRAGCOORD.x) % 3;
	s *= vec3(m == 0 ? 1.07 : 0.965, m == 1 ? 1.07 : 0.965, m == 2 ? 1.07 : 0.965) * 1.06;
	float grain = hash(floor(v * vec2(640.0, 270.0)) + fract(time * 7.13) * 91.7);
	s = mix(s, vec3(grain * 0.85), max(snow, bar * 0.35 * step(0.55, grain)));
	s *= 1.0 + 0.012 * sin(6.28318 * (UV.y * 1.3 - time * 0.45));
	s *= 1.0 - 0.30 * pow(length(c * vec2(0.72, 0.72)), 3.2);
	s = mix(s, vec3(0.93, 0.97, 1.0), max(white, (1.0 - smoothstep(0.3, 1.0, open)) * 0.9));
	float glass = smoothstep(1.35, 0.2, length((UV - vec2(0.16, 0.05)) * vec2(1.5, 2.6))) * 0.018;
	COLOR = vec4(s * inside + glass * step(edge, 1.0), 1.0);
}
