shader_type canvas_item;
// The picture of a card, with round corners and a thin line round it. While its skill plays the picture lights up and a light runs along
// the line; while it cools down a dark clock hand opens.
uniform vec4 light : source_color = vec4(1.0);
uniform vec2 size = vec2(86.0, 75.0);
uniform float edge = 4.0;     // room round the picture for the glow of the line
uniform float radius = 9.0;
uniform float run = 0.0;      // where the light is on its way round, in rounds
uniform float lift = 0.0;     // 1 while its skill plays
uniform float flash = 0.0;    // 1 at the moment it is played
uniform float wait = 0.0;     // 1 just used, 0 ready
varying vec2 p;

void vertex() { p = VERTEX - size * 0.5; }
float box(vec2 q, float r) { vec2 d = abs(q) - size * 0.5 + edge + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }

void fragment() {
	float d = box(p, radius), in_ = clamp(0.5 - d, 0.0, 1.0);
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= 1.0 + 0.14 * lift;
	c.rgb += (light.rgb * 0.5 + 0.35) * flash * (0.20 + 0.55 * dot(c.rgb, vec3(0.333)));
	float a = fract(atan(p.x, -p.y) / 6.28318 + 1.0);
	if (wait > 0.0) {
		float open = 1.0 - wait, soft = 1.2 / max(length(p), 4.0) / 6.28318, shut = smoothstep(open - soft, open + soft, a);
		float grey = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		c.rgb = mix(c.rgb, mix(vec3(grey), c.rgb, 0.45) * vec3(0.36, 0.38, 0.41), shut);
	}
	float line = clamp(1.3 - abs(d + 0.6), 0.0, 1.0);
	vec3 ivory = vec3(0.93, 0.91, 0.84);
	c.rgb = mix(c.rgb, ivory, line * mix(0.42, 0.75, lift));
	float tail = fract(run - a), head = pow(1.0 - tail, 5.0) + pow(1.0 - fract(run + 0.5 - a), 5.0);      // two lights, half a round apart
	float glow = (exp(-abs(d) * 1.1) + 0.45 * exp(-abs(d) * 0.34)) * lift;
	vec3 shine = mix(light.rgb, vec3(1.0), 0.45) * glow * (0.22 + 1.25 * head);
	COLOR = vec4(c.rgb * in_ + shine, clamp(in_ + max(shine.r, max(shine.g, shine.b)), 0.0, 1.0)) ;
	COLOR.rgb /= max(COLOR.a, 0.001);
}
