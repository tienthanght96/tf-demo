shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The light and smoke of the last scene, in the colours of a class. mode: 0 a storm behind a fighter, 1 the blow flying past,
// 2 a band across the picture, 3 a lens flare, 4 embers in front, 5 light that swells over the picture and falls back.
uniform sampler2D grain : repeat_enable, filter_linear;
uniform int mode = 0;
uniform float t = 0.0;
uniform float k = 0.0;          // how far a mode has come, 0..1
uniform float power = 1.0;
uniform float ratio = 1.7778;
uniform vec2 centre = vec2(0.5);
uniform float dir = 1.0;
uniform vec3 strip = vec3(0.43, 0.22, 0.0);     // of the band: height of its middle, half its width, slant
uniform vec3 dark : source_color = vec3(0.1, 0.2, 0.8);
uniform vec3 mid : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 pale : source_color = vec3(0.7, 0.9, 1.0);
varying vec2 uv;

void vertex() { uv = UV; }

float n(vec2 p) { return textureLod(grain, p, 0.0).r; }
float cloud(vec2 p) { return n(p) * 0.55 + n(p * 2.3 + 0.37) * 0.29 + n(p * 5.1 + 0.71) * 0.16; }
float hash(float x) { return fract(sin(x * 127.1) * 43758.5); }
vec3 heat(float e) {
	vec3 c = mix(vec3(0.0), dark * 0.75, smoothstep(0.0, 0.30, e));
	c = mix(c, mid, smoothstep(0.26, 0.62, e));
	c = mix(c, pale, smoothstep(0.58, 0.95, e));
	return mix(c, vec3(1.0), smoothstep(0.92, 1.35, e));
}

float storm(vec2 p, float r, float a) {
	vec2 q = vec2(p.x * 0.42, p.y * 0.26 + t * 0.30);
	vec2 w = vec2(cloud(q * 0.9 + vec2(0.0, t * 0.11)), cloud(q * 0.9 + vec2(3.1, t * 0.05))) - 0.5;
	float f = cloud(q + w * 0.55), g = cloud(q * 1.9 + w * 0.9 + vec2(0.4, t * 0.25));
	float body = exp(-r * r * 1.7);
	float e = pow(f, 2.4) * (0.22 + 1.0 * body) + pow(g, 4.0) * 0.55 * body + body * 0.16;
	float ray = n(vec2(a * 2.0, t * 0.05 + 0.13)) * n(vec2(a * 5.0 + 0.4, 0.6 - t * 0.07));
	e += pow(ray, 1.8) * 1.1 * exp(-r * 1.3);
	return e * smoothstep(1.35, 0.30, r) * power;
}
// everything is pulled into one point: long scratches of light on black
float pull(float r, float a) {
	float e = 0.0;
	for (int i = 0; i < 2; i++) {
		float s = n(vec2(a * (9.0 + 8.0 * float(i)) + 0.3 * float(i), r * 0.10 + t * (1.5 + float(i))));
		e += pow(smoothstep(0.62, 1.0, s), 2.0) * smoothstep(0.16, 0.95, r) * 1.25;
	}
	return e + exp(-r * r * 900.0) * 2.0 + exp(-r * 14.0) * 0.5;
}
float air(vec2 p) {
	float x = p.x, w = cloud(vec2(x * 0.10 - t * 0.9, p.y * 0.35)) - 0.5;
	float s = n(vec2(x * 0.07 - t * 1.7, p.y * 0.95 + w * 0.12)), u = n(vec2(x * 0.045 - t * 2.6, p.y * 2.3 + 0.4));
	return pow(s, 3.0) * 0.55 + pow(u, 6.0) * 0.7;
}
// the blow flies by: a burning head, strands of light wound round its wake, the air it tears open
float rush(vec2 p) {
	p.x *= dir;
	p = vec2(p.x * 0.985 + p.y * 0.17, p.y * 0.985 - p.x * 0.17);
	float head = mix(-1.05, 0.42, 1.0 - pow(1.0 - k, 1.7)), s = head - p.x, back = max(s, 0.0), big = 1.0 + 1.6 * k * k;
	float wide_ = (0.035 + 0.24 * (1.0 - exp(-back * 1.9))) * big, wake = smoothstep(-0.01, 0.10, s) * exp(-back * 0.85);
	float turb = cloud(vec2(p.x * 0.35 - t * 1.4, p.y * 0.5)) - 0.5, y = p.y + turb * 0.16 * smoothstep(0.0, 0.7, back);
	float e = 0.0;
	for (int i = 0; i < 3; i++) {      // torn sheets of energy streaming off the head: ridges in moving noise, pressed together towards it
		float f = float(i), v = y / (wide_ * (0.55 + 0.30 * f));
		vec2 q = vec2(back * (0.55 - 0.10 * f) + t * (2.0 + 0.7 * f), v * 0.17 + f * 0.37 + 0.09 * sin(back * 4.0 - t * 6.0 + f * 2.1));
		float ridge = 1.0 - abs(2.0 * (n(q) * 0.72 + n(q * vec2(2.1, 2.6) + 0.41) * 0.28) - 1.0);
		e += (pow(ridge, 9.0) * 0.55 + pow(ridge, 34.0) * 0.95) * smoothstep(1.25, 0.35, abs(v)) * wake * (1.15 - 0.25 * f);
	}
	float core = exp(-pow(y / (0.018 + 0.05 * back) / big, 2.0)) * wake * (0.20 + 0.65 * n(vec2(back * 0.35 + t * 2.4, y * 1.6)));
	float veil = pow(cloud(vec2(p.x * 0.45 - t * 1.9, y * 1.1 + 0.3)), 2.0) * smoothstep(wide_ * 1.7, 0.0, abs(y)) * wake;
	float r = length(vec2(s * (s > 0.0 ? 0.55 : 1.0), p.y)) / big, shell = abs(p.y) - 0.15 * sqrt(max(s + 0.045, 0.0)) * big;
	float bow = exp(-abs(shell) * 60.0) * smoothstep(-0.045, 0.05, s) * exp(-back * 3.0) * 0.8;
	float ball = 0.0020 / (r * r + 0.0016) + 0.05 / (r * 7.0 + 0.25) * smoothstep(1.1, 0.0, r);
	e += core + veil * 1.5 + bow + ball + air(p) * 0.34;
	return 1.30 * (1.0 - exp(-e * 0.85)) * power;
}
vec4 band() {
	float y = (uv.y - strip.x - strip.z * (uv.x - 0.5)) / max(strip.y, 0.0001), x = uv.x * dir;
	float w = cloud(vec2(x * 0.30 - t * 0.35, y * 0.16 + 0.2)) - 0.5;
	float e = pow(n(vec2(x * 0.10 - t * 0.85, y * 0.26 + w * 0.10)), 3.4) * 0.85 + pow(n(vec2(x * 0.06 - t * 1.5, y * 0.80 + 0.31)), 9.0) * 1.0 + pow(cloud(vec2(x * 0.45 - t * 0.5, y * 0.24 + w * 0.5)), 2.6) * 0.34;
	vec2 f = (uv - centre) * vec2(ratio, 1.0);
	e = e * (0.42 + 0.75 * exp(-dot(f, f) * 3.0)) + exp(-dot(f, f) * 9.0) * 0.36;      // brightest behind the face, dark behind the words
	float wave = (n(vec2(x * 0.8 - t * 1.1, 0.3 + 0.2 * sign(y))) - 0.5) * 0.10, rim = abs(abs(y) - 0.97 + wave);
	float line = exp(-rim * 95.0) * (0.5 + 1.0 * n(vec2(x * 0.5 - t * 1.6, 0.77))) + exp(-rim * 13.0) * 0.34;
	float in_ = smoothstep(1.0, 0.90, abs(y) + wave);
	return vec4(heat(e) * in_ + heat(line * 1.2) * 1.05, in_ * 0.97) * power;
}
float flare(vec2 p, float r, float a) {
	float e = 0.010 / (r * r + 0.0035) + 0.10 / (r * 9.0 + 0.5) * smoothstep(1.0, 0.0, r);
	e += exp(-abs(p.y) * 230.0) * exp(-abs(p.x) * 1.5) * 1.5 + exp(-abs(p.y) * 46.0) * exp(-abs(p.x) * 2.6) * 0.5;
	float spike = pow(abs(cos(a * 18.8496 + 0.5)), 260.0) + 0.55 * pow(abs(cos(a * 12.5664 + 1.1)), 420.0);
	e += spike * exp(-r * 4.2) * 0.9;
	float R = 0.72 * (1.0 - pow(1.0 - k, 2.6));
	return e * power + (exp(-pow((r - R) / 0.010, 2.0)) * 0.9 + smoothstep(R - 0.20, R, r) * step(r, R) * 0.22) * pow(1.0 - k, 1.3);
}
float embers(vec2 p) {
	float e = 0.0;
	for (int i = 0; i < 34; i++) {
		float f = float(i), life = fract(t * (0.30 + 0.35 * hash(f)) + hash(f + 9.0)), big = 0.5 + 1.6 * hash(f + 3.0) * hash(f + 4.0);
		vec2 q = p - vec2((hash(f + 21.0) - 0.5) * 2.1 * (0.6 + 0.4 * life) + 0.05 * sin(t * 3.0 + f), 0.62 - 1.35 * life);
		q = vec2(q.x - q.y * 0.10 * sin(f), q.y * 0.34);
		e += exp(-length(q) * 330.0 / big) * sin(life * PI) * 1.7 + exp(-length(q) * 60.0 / big) * sin(life * PI) * 0.12;
	}
	return e * power;
}
// k 0 .. 0.5 light swells out of one point until it fills the picture, 0.5 .. 1 it falls back: the cut between two scenes hides in it
vec4 swell(float r, float a) {
	float q = 1.0 - abs(k * 2.0 - 1.0), ray = n(vec2(a * 3.0, 0.31 + t * 0.02)) * 0.6 + n(vec2(a * 8.0, 0.77)) * 0.4;
	float e = q * 1.75 / (1.0 + pow(r / (0.10 + 1.15 * q * q), 2.0)) * mix(1.0, 0.86 + 0.28 * ray, smoothstep(0.05, 0.55, r));
	return vec4(heat(e), clamp(e * e * 1.1, 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - centre) * vec2(ratio, 1.0);
	float r = length(p), a = atan(p.y, p.x) / 6.283185;
	if (mode == 0) COLOR = vec4(heat(mix(storm(p, r, a), pull(r, a), k)), 1.0);
	else if (mode == 1) COLOR = vec4(heat(rush(p)) * 0.98, 1.0);
	else if (mode == 2) COLOR = band();
	else if (mode == 3) COLOR = vec4(heat(flare(p, r, a)), 0.0);
	else if (mode == 4) COLOR = vec4(heat(embers(p)), 0.0);
	else COLOR = swell(r, a);
}
