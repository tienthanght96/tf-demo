shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A fighter in front of its own light: the picture of a small viewport, its edges lit from behind, light spilling round them.
uniform sampler2D who : filter_linear, repeat_disable;
uniform vec2 px = vec2(0.000625, 0.00111);       // one pixel of the picture
uniform vec2 from = vec2(-0.5, -0.85);           // where the light behind comes from
uniform float rim = 1.0;
uniform float spill = 1.0;
uniform float shade = 0.2;                       // how deep the body lies in shadow
uniform float ground = 0.0;                      // more of it lower down
uniform float power = 1.0;
uniform vec3 strip = vec3(0.5, 9.0, 0.0);        // seen only inside a band, as in aura.gdshader
uniform vec3 dark : source_color = vec3(0.1, 0.2, 0.8);
uniform vec3 mid : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 pale : source_color = vec3(0.7, 0.9, 1.0);

varying vec2 uv;

void vertex() { uv = UV; }
float seen(vec2 d) { return texture(who, uv + d * px).a; }

void fragment() {
	vec4 c = texture(who, UV);
	float a = c.a, near_ = 0.0, far = 0.0;
	for (int i = 0; i < 16; i++) {
		float b = float(i) * 0.392699;
		vec2 d = vec2(cos(b), sin(b));
		near_ += seen(d * 7.0) + seen(d * 14.0);
		far += seen(d * 30.0) + seen(d * 48.0);
	}
	near_ /= 32.0;
	far /= 32.0;
	float back = a * (1.0 - (seen(from * 4.0) + seen(from * 9.0) + seen(from * 16.0) + seen(from * 26.0)) / 4.0);
	vec2 side = vec2(-from.x, 0.35);
	float low = a * (1.0 - (seen(side * 5.0) + seen(side * 12.0) + seen(side * 22.0)) / 3.0);
	vec3 body = c.rgb * mix(vec3(1.0), dark * 0.7 + 0.06, clamp(shade + ground * smoothstep(0.35, 1.05, UV.y), 0.0, 1.0));
	body += (pale * 1.15 + 0.15) * pow(max(back, 0.0), 1.25) * rim + mid * pow(max(low, 0.0), 1.5) * 0.75 * rim;
	float glow = (1.0 - a) * (near_ * 0.75 + far * 0.55) * spill;
	float y = (UV.y - strip.x - strip.z * (UV.x - 0.5)) / strip.y, m = smoothstep(0.97, 0.90, abs(y));
	COLOR = vec4(body + mix(mid, pale, near_) * glow, a + glow * 0.35) * m * power;
}
