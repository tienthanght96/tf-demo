shader_type canvas_item;
// The battle field: slabs of moonstone, one per place. UV is (lane, depth), so it turns with the camera and stays sharp at any size.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(5.0, 8.0);
uniform vec3 stone_a : source_color = vec3(0.36, 0.50, 0.66);
uniform vec3 stone_b : source_color = vec3(0.31, 0.44, 0.61);
uniform vec3 home : source_color = vec3(0.50, 0.42, 0.76);
uniform vec3 line : source_color = vec3(0.45, 0.95, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }

void fragment() {
	vec2 id = floor(UV), f = fract(UV), e = min(f, 1.0 - f);
	float edge = min(e.x, e.y), px = fwidth(UV.x) + fwidth(UV.y);
	float big = texture(grain, UV * 0.11 + 0.2).r, mid = texture(grain, UV * 0.42 + hash(id) * 7.0).r, fine = texture(grain, UV * 1.7).r;
	vec3 c = mix(stone_a, stone_b, mod(id.x + id.y, 2.0));
	c = mix(c, home * (0.94 + 0.12 * mod(id.x, 2.0)), step(UV.y, 1.0));
	c *= 0.86 + 0.30 * big + 0.10 * (hash(id + 3.0) - 0.5) + 0.16 * (mid - 0.5) + 0.10 * (fine - 0.5);
	// polished veins
	float vein = abs(texture(grain, UV * 0.23 + mid * 0.05 + 0.5).r - 0.5);
	c += vec3(0.10, 0.16, 0.18) * (1.0 - smoothstep(0.0, 0.035, vein)) * 0.6;
	// a groove around every slab: lit on one side, in shade on the other
	float bevel = 1.0 - smoothstep(0.035, 0.075, edge);
	float side = step(e.x, e.y) * (step(0.5, f.x) * 2.0 - 1.0) + step(e.y, e.x) * (step(0.5, f.y) * 2.0 - 1.0);
	c *= 1.0 + bevel * side * -0.16;
	float groove = 1.0 - smoothstep(0.014, 0.014 + px * 1.2, edge);
	c = mix(c, c * 0.42, groove * 0.85);
	// moonlight kept in the lines between lanes
	float lane = min(f.x, 1.0 - f.x), run = 0.55 + 0.45 * sin(UV.y * 1.3 - TIME * 0.8 + id.x * 1.7);
	c += line * (exp(-lane * 46.0) * 0.34 + exp(-lane * 200.0) * 0.7) * run * smoothstep(0.0, 0.6, UV.y);
	c += home * 1.6 * exp(-abs(UV.y - 1.0) * 34.0) * 0.5;
	// a ring where each Axie stands
	vec2 q = UV - vec2(id.x + 0.5, 0.5);
	float r = length(q);
	c += line * 0.42 * (exp(-abs(r - 0.36) * 90.0) + 0.5 * exp(-abs(r - 0.30) * 140.0) * step(0.2, fract(atan(q.y, q.x) * 1.909 + TIME * 0.05))) * step(UV.y, 1.0);
	COLOR = vec4(c, 1.0) * COLOR;
}
