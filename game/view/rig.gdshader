shader_type canvas_item;
// Moves every corner of a rig from its motion table, then paints the part picture. VERTEX arrives as (corner column, tint column).
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D motion : filter_nearest, repeat_disable;
uniform vec3 org;               // table origin, steps per pixel
uniform vec3 now;               // row, next row, how far between
uniform vec3 was;               // the animation being left
uniform float fade = 1.0;       // 0 = was, 1 = now
uniform vec4 flash = vec4(1.0, 1.0, 1.0, 0.0);       // colour, amount
uniform vec4 glow = vec4(1.0, 1.0, 1.0, 0.0);        // light from above, amount
uniform float stark = 0.0;      // 1 = two flat inks, split by how bright the paint is
uniform vec4 lit = vec4(1.0);
uniform vec4 unlit = vec4(0.0, 0.0, 0.0, 1.0);
uniform float gone = 0.0;       // 0 whole, 1 burnt away
uniform vec4 ember = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec3 bowl = vec3(0.0);   // centre, radius: a portrait in a round bowl, cut below, free to rise above
uniform float turn = 0.0;       // 0 as drawn, looking three quarters to the side, 1 looking straight out of the picture
uniform float yaw = 0.7;        // the angle between the two
uniform float axis = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float tall = 600.0;     // height of the body
uniform float ice = 0.0;        // how far frost has climbed, 0..1
uniform float venom = 0.0;
varying vec4 tint;
varying vec2 at;
varying vec4 skin;              // place inside the part, how far its paint slides on the atlas

vec2 place(int col, float row) {
	vec4 d = floor(texelFetch(motion, ivec2(col, int(row)), 0) * 255.0 + 0.5);
	return vec2(d.x * 256.0 + d.y, d.z * 256.0 + d.w) / org.z + org.xy;
}
vec2 pose(int col, vec3 f) { return mix(place(col, f.x), place(col, f.y), f.z); }

void vertex() {
	int col = int(VERTEX.x + 0.5), hue = int(VERTEX.y + 0.5);
	vec4 a = texelFetch(motion, ivec2(hue, int(now.x)), 0), b = texelFetch(motion, ivec2(hue, int(now.y)), 0);
	tint = a.a == 0.0 || b.a == 0.0 ? a : mix(a, b, now.z);   // a swapped picture changes at once, it never fades
	at = pose(col, now);
	if (fade < 1.0) at = mix(pose(col, was), at, fade);
	float c = cos(yaw * turn), s = sin(yaw * turn);
	at.x += CUSTOM0.x * (c - 1.0) + CUSTOM0.y * s + (at.x - axis - CUSTOM0.x) * (CUSTOM0.z - 1.0) * turn;
	skin = vec4(CUSTOM1.xy * 2.0 - 1.0, CUSTOM0.w * turn * CUSTOM1.z * 0.5, 0.0);
	VERTEX = tint.a == 0.0 ? vec2(0.0) : at;
}

// Frost climbs from the feet: the paint pales to ice, broken into facets with bright seams.
vec3 frozen(vec3 c, float h) {
	vec2 q0 = at / tall;
	float n = texture(grain, q0 * 1.1).r, cover = smoothstep(0.0, 0.30, ice * 1.5 - h * 0.95 - (n - 0.45) * 0.8);
	vec2 g = q0 * vec2(6.5, 5.0), i = floor(g), f = fract(g), own = vec2(0.0);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y)), q = fract(sin(vec2(dot(i + o, vec2(127.1, 311.7)), dot(i + o, vec2(269.5, 183.3)))) * 43758.5);
		float d = length(o + q - f);
		if (d < a) { b = a; a = d; own = q; } else if (d < b) b = d;
	}
	float seam = smoothstep(0.11, 0.0, b - a), light = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 cold = mix(vec3(0.09, 0.27, 0.56), vec3(0.80, 0.95, 1.0), clamp(light * 0.85 + (own.x - 0.4) * 0.34, 0.0, 1.0));
	float gleam = exp(-pow((q0.x * 0.7 + q0.y + 1.3 - fract(TIME * 0.32) * 3.2) / 0.07, 2.0));
	vec3 glassy = mix(cold, c * vec3(0.62, 0.86, 1.18) + vec3(0.02, 0.09, 0.17), 0.46);      // the paint still shows through
	return mix(c, glassy + vec3(0.75, 0.93, 1.0) * (seam * 0.34 + gleam * (0.35 + 0.5 * own.y)), cover * 0.90);
}
// Venom creeps up the same way: the colours turn sick and glowing veins crawl through them.
vec3 poisoned(vec3 c, float h) {
	vec2 q = at / tall;
	float n = texture(grain, q * 0.9 + vec2(0.0, TIME * 0.035)).r, v = texture(grain, q * 0.62 + vec2(0.31, TIME * 0.03)).r;
	float cover = smoothstep(0.0, 0.32, venom * 1.4 - h * 0.85 - (n - 0.45) * 0.9), vein = smoothstep(0.022, 0.0, abs(v - 0.47)) + smoothstep(0.09, 0.0, abs(v - 0.47)) * 0.30;
	vec3 sick = mix(c * vec3(0.62, 0.66, 0.70), vec3(0.30, 0.10, 0.46), 0.38);
	return mix(c, sick, cover * 0.85) + vec3(0.52, 0.95, 0.16) * vein * cover * (0.60 + 0.30 * sin(TIME * 3.6 - h * 7.0));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float speck(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 slip = 1.0 - skin.xy * skin.xy;      // most in the middle, nothing at the outline
	slip *= slip;
	vec2 on = UV - vec2(skin.z * slip.x * slip.y, 0.0);
	vec4 c = texture(atlas, on, -0.6);
	vec3 rgb = c.rgb / max(c.a, 0.004) * tint.rgb;
	float h = clamp(-at.y / tall, 0.0, 1.0);
	if (venom > 0.0) rgb = poisoned(rgb, h);
	if (ice > 0.0) rgb = frozen(rgb, h);
	rgb += glow.rgb * glow.a * (1.0 - smoothstep(-700.0, -100.0, at.y));
	rgb = mix(rgb, mix(unlit.rgb, lit.rgb, smoothstep(0.50, 0.56, dot(rgb, vec3(0.3, 0.55, 0.15)))), stark);
	rgb = mix(rgb, rgb * 1.30 + flash.rgb * (0.16 + 0.24 * dot(rgb, vec3(0.333))), flash.a);      // lit up, not painted over: every line stays
	float a = c.a * tint.a;
	if (bowl.z > 0.0) {
		vec2 q = at - bowl.xy;
		q.y *= q.y < 0.0 ? 0.62 : 1.0;
		a *= 1.0 - smoothstep(bowl.z * 0.97, bowl.z, length(q));
	}
	if (gone > 0.0) {
		float n = speck(at / 60.0) * 0.6 + speck(at / 22.0) * 0.4 - gone * 1.1;
		a *= step(0.0, n);
		rgb = mix(ember.rgb, rgb, smoothstep(0.0, 0.09, n));
	}
	COLOR = vec4(rgb, a) * COLOR;
}
