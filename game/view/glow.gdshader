shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Light drawn by formula, sharp at any size: what gathers, flies, spreads on the ground and rises. p runs -1..1 over the quad, k 0..1 over its life.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int kind = 0;
uniform float k = 0.0;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float much = 1.0;          // for lights that stay: how much of them is there
uniform vec3 dark : source_color = vec3(0.1, 0.2, 0.8);
uniform vec3 mid : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 pale : source_color = vec3(0.7, 0.9, 1.0);
varying vec2 p;

void vertex() { p = UV * 2.0 - 1.0; }

float hash(float n) { return fract(sin(n * 127.1 + seed * 31.7) * 43758.5); }
vec3 heat(float e) { return mix(dark, mix(mid, mix(pale, vec3(1.0), smoothstep(0.75, 1.3, e)), smoothstep(0.35, 0.85, e)), smoothstep(0.0, 0.4, e)) * e; }

float gather(float r, float a) {
	float e = 0.0, turns = a * 3.8197;      // 24 slices
	for (int j = 0; j < 2; j++) {
		float id = floor(turns + float(j) * 0.5) + float(j) * 24.0, across = abs(fract(turns + float(j) * 0.5) - 0.5);
		float run = fract(k * (1.3 + hash(id)) + hash(id + 9.0)), at = mix(0.95, 0.06, run * run);
		e += exp(-pow((r - at) * 11.0, 2.0)) * exp(-across * (3.0 + 7.0 * r)) * smoothstep(0.0, 0.25, run) * step(0.25, hash(id + 5.0)) * 0.9;
	}
	float grow = smoothstep(0.0, 0.85, k) * (1.0 - smoothstep(0.88, 1.0, k));
	e += exp(-r * r * mix(120.0, 34.0, grow)) * 1.6 * grow + 0.018 / (r * r + 0.03) * grow * smoothstep(1.0, 0.4, r);
	e += (exp(-abs(p.y) * 60.0) * exp(-abs(p.x) * 3.2) + exp(-abs(p.x) * 60.0) * exp(-abs(p.y) * 5.0)) * grow * 1.1;
	return e + exp(-pow((r - (1.0 - k) * 0.8) * 16.0, 2.0)) * 0.35 * smoothstep(0.0, 0.3, k);
}
float bolt() {
	float x = p.x, back = clamp((0.62 - x) / 1.55, 0.0, 1.0);
	float wob = (texture(grain, vec2(x * 0.32 + age * 1.9, seed)).r - 0.5) * 0.34 * back;
	float y = p.y + wob, w = mix(0.17, 0.015, pow(back, 0.7)) * smoothstep(0.80, 0.55, x);
	float torn = texture(grain, vec2(x * 0.55 + age * 2.6, p.y * 0.55 + seed)).r;
	float e = exp(-pow(y / max(w, 0.004), 2.0)) * (1.15 - back) * smoothstep(back * 0.8 - 0.1, back * 0.8 + 0.25, torn + 0.25);
	e += exp(-pow(y / max(w * 2.8, 0.01), 2.0)) * 0.35 * (1.0 - back);
	vec2 h = vec2(x - 0.52, p.y);
	return (e + exp(-dot(h, h) * 95.0) * 1.7 + exp(-dot(h, h) * 14.0) * 0.40) * smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.97, abs(x));
}
float ring(float r, float a) {
	float R = mix(0.12, 0.90, 1.0 - pow(1.0 - k, 3.0)), out_ = pow(1.0 - k, 1.4);
	float n = texture(grain, vec2(a * 0.6366, R * 0.4 + seed)).r;
	float e = exp(-pow((r - R) / 0.028, 2.0)) * (0.5 + n) + exp(-pow((r - R * 0.82) / 0.016, 2.0)) * 0.6 * smoothstep(0.3, 0.6, n);
	return (e + smoothstep(R - 0.42, R, r) * step(r, R) * 0.34 * (0.4 + n)) * out_ * smoothstep(1.0, 0.93, r);
}
float burst(float r, float a) {
	float fade = 1.0 - k, e = exp(-r * r * mix(26.0, 90.0, k)) * 1.25 * pow(fade, 4.0);      // a spark, not a ball: the painted clip must be seen
	float spike = texture(grain, vec2(a * 1.2732 + seed, 0.37)).r, far = mix(0.25, 0.98, 1.0 - pow(1.0 - k, 4.0)) * (0.45 + 0.75 * spike);
	e += smoothstep(far, far * 0.35, r) * pow(spike, 3.0) * 1.5 * fade * fade;
	for (int i = 0; i < 16; i++) {
		float f = float(i), b = f * 0.3927 + hash(f) * 0.5, sp = mix(0.45, 0.95, hash(f + 20.0)), d = sp * (1.0 - pow(1.0 - k, 2.6));
		vec2 dir = vec2(cos(b), sin(b)), q = p - dir * d - vec2(0.0, k * k * 0.28 * hash(f + 3.0));
		float len = 0.13 * fade * sp, t = clamp(dot(q, -dir), 0.0, len);
		e += exp(-length(q + dir * t) * 90.0) * 1.5 * fade * smoothstep(0.0, 0.08, k);
	}
	return e * smoothstep(1.0, 0.86, r);
}
float rise() {
	float e = 0.0, on = smoothstep(0.0, 0.18, k) * smoothstep(1.0, 0.62, k);
	for (int i = 0; i < 14; i++) {
		float f = float(i), t = fract(k * (0.8 + 0.6 * hash(f)) + hash(f + 40.0)), x = (hash(f + 7.0) - 0.5) * 1.3 + sin(t * 6.0 + f) * 0.05;
		vec2 q = (p - vec2(x, mix(0.86, -0.85, t))) * vec2(1.0, 0.45);
		e += exp(-length(q) * 46.0) * 1.6 * sin(t * PI);
	}
	float col = exp(-pow(p.x / 0.52, 4.0)) * smoothstep(-0.9, 0.85, p.y) * smoothstep(1.0, 0.82, p.y);
	return (e + col * 0.32 * (0.5 + texture(grain, vec2(p.x * 0.5 + seed, p.y * 0.14 + age * 0.35)).r)) * on;
}
float bubble(float r, float a) {
	float n = texture(grain, p * 0.35 + vec2(age * 0.12, -age * 0.08) + seed).r, in_ = smoothstep(0.92, 0.88, r);
	float fres = pow(clamp(r / 0.90, 0.0, 1.0), 5.0), sweep = exp(-pow((p.x * 0.6 + p.y - 1.6 + k * 3.4) * 5.0, 2.0));
	return (fres * 0.75 + 0.06 + 0.24 * smoothstep(0.55, 0.75, n) + sweep * 0.5 + exp(-pow((r - 0.90) * 60.0, 2.0)) * 0.6) * in_ * mix(1.1, 0.5, smoothstep(0.0, 0.5, age)) * smoothstep(0.0, 0.15, age) * smoothstep(1.0, 0.9, k);      // bright when it closes, then thin enough to look through
}

// A sheet of ice (or a puddle of venom) under the feet, its edge ragged. x: how far inside, y: seams or foam
vec2 sheet(float r, float a) {
	float n = texture(grain, p * 0.42 + seed).r, d = r + (n - 0.5) * 0.46 + (texture(grain, p * 1.3 + seed).r - 0.5) * 0.14 + smoothstep(0.80, 1.0, r);
	return vec2((much * 0.74 - d) * 6.0, texture(grain, p * 0.75 + seed + 0.4).r);
}
vec4 ice(float r, float a) {
	vec2 s = sheet(r, a);
	float in_ = smoothstep(0.0, 0.5, s.x), rim = smoothstep(0.0, 0.35, s.x) * smoothstep(1.5, 0.3, s.x), crack = smoothstep(0.022, 0.0, abs(s.y - 0.5)) + smoothstep(0.012, 0.0, abs(s.y - 0.38)) * 0.6;
	float gleam = exp(-pow((p.x + p.y * 0.7 + 1.6 - fract(age * 0.22) * 3.4) * 6.0, 2.0));
	vec3 c = mix(dark * 0.9, mid, 0.35 + 0.65 * s.y) + pale * (crack * 0.55 + rim * 0.65 + gleam * 0.4);
	float e = in_ * (0.52 + 0.3 * rim + 0.2 * crack);
	return vec4(c * e, e * 0.9);
}
vec4 pool(float r, float a) {
	vec2 s = sheet(r, a);
	float in_ = smoothstep(0.0, 0.3, s.x), rim = in_ * smoothstep(1.1, 0.25, s.x), e = 0.0;
	for (int i = 0; i < 7; i++) {      // bubbles swell and burst
		float f = float(i), t = fract(age * (0.5 + 0.4 * hash(f)) + hash(f + 11.0)), R = 0.10 * sqrt(t) * (0.6 + 0.8 * hash(f + 2.0));
		float d = length(p - (vec2(hash(f + 5.0 + floor(age * (0.5 + 0.4 * hash(f)) + hash(f + 11.0))), hash(f + 6.0)) - 0.5) * 1.1);
		e += (exp(-pow((d - R) * 70.0, 2.0)) + 0.25 * smoothstep(R, R * 0.6, d)) * smoothstep(1.0, 0.85, t);
	}
	vec3 c = mix(dark * 0.55, mid * 0.8, s.y) + pale * (rim * 0.42 + e * 0.8);
	return vec4(c * in_ * 0.86, in_ * 0.74);
}
float snow() {
	float e = 0.0;
	for (int i = 0; i < 18; i++) {
		float f = float(i), t = fract(age * (0.24 + 0.22 * hash(f)) + hash(f + 40.0));
		vec2 q = (p - vec2((hash(f + 7.0) - 0.5) * 1.7 + sin(age * 1.3 + f) * 0.08, mix(-0.95, 0.85, t))) * vec2(1.0, 1.55);
		float z = 34.0 + 40.0 * hash(f + 13.0);
		e += (exp(-abs(q.x) * z * 1.6) * exp(-abs(q.y) * z * 0.34) + exp(-abs(q.y) * z * 1.6) * exp(-abs(q.x) * z * 0.34) + exp(-length(q) * z * 0.6)) * sin(t * PI) * 0.9;
	}
	float mist = smoothstep(0.35, 0.95, p.y) * smoothstep(1.0, 0.8, p.y) * smoothstep(1.0, 0.4, abs(p.x)) * texture(grain, vec2(p.x * 0.4 - age * 0.10, p.y * 0.3 + seed)).r;
	return e + mist * 0.7;
}
vec4 fume() {
	vec4 o = vec4(0.0);
	for (int i = 0; i < 13; i++) {
		float f = float(i), t = fract(age * (0.30 + 0.25 * hash(f)) + hash(f + 40.0)), R = 0.035 + 0.075 * hash(f + 3.0);
		vec2 q = (p - vec2((hash(f + 7.0) - 0.5) * 1.35 + sin(age * 2.0 + f * 2.0) * 0.05, mix(0.80, -0.88, t))) * vec2(1.0, 1.55);
		float d = length(q), pop = smoothstep(0.90, 1.0, t), life = smoothstep(0.0, 0.12, t) * (1.0 - pop);
		R *= 1.0 + pop * 0.8;
		float shell = exp(-pow((d - R) * 60.0, 2.0)), spot = exp(-length(q - vec2(-R, -R) * 0.42) * 70.0);
		o.rgb += (mid * smoothstep(R, 0.0, d) * 0.55 + pale * shell * 0.95 + vec3(spot)) * life;
		o.a += (smoothstep(R, R * 0.8, d) * 0.35 + shell * 0.3) * life;
	}
	return vec4(o.rgb, min(o.a, 0.8));
}

void fragment() {
	float r = length(p), a = atan(p.y, p.x), e = 0.0;
	vec4 haze = vec4(0.0);
	if (kind == 0) e = gather(r, a);
	else if (kind == 1) e = bolt();
	else if (kind == 2) e = ring(r, a);
	else if (kind == 3) e = burst(r, a);
	else if (kind == 4) e = rise();
	else if (kind == 5) e = bubble(r, a);
	else if (kind == 7) haze = ice(r, a);
	else if (kind == 8) haze = pool(r, a);
	else if (kind == 9) e = snow() * much;
	else if (kind == 10) haze = fume() * much;
	else {      // dust: the only one that hides instead of shining
		float n = texture(grain, p * 0.33 + seed + vec2(0.0, k * 0.1)).r, R = mix(0.35, 0.92, 1.0 - pow(1.0 - k, 2.0));
		float d = smoothstep(R, R * 0.4, r + (n - 0.5) * 0.5) * smoothstep(0.35, 0.75, n) * (1.0 - k) * 0.5;
		haze = vec4(mix(dark, pale, 0.45) * 0.7 * d, d);
	}
	COLOR = (haze + vec4(heat(e), clamp(e, 0.0, 1.0) * 0.30)) * COLOR.a;
}
