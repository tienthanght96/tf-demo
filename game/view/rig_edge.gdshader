shader_type canvas_item;
render_mode unshaded;
// The same corners as rig.gdshader in one flat colour, drawn behind the rig several times to make an outline.
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D motion : filter_nearest, repeat_disable;
uniform vec3 org;
uniform vec3 now;
uniform vec3 was;
uniform float fade = 1.0;
uniform float turn = 0.0;
uniform float yaw = 0.7;
uniform float axis = 0.0;
uniform vec4 edge = vec4(1.0);
varying float show;
varying vec2 at_;

vec2 place(int col, float row) {
	vec4 d = floor(texelFetch(motion, ivec2(col, int(row)), 0) * 255.0 + 0.5);
	return vec2(d.x * 256.0 + d.y, d.z * 256.0 + d.w) / org.z + org.xy;
}
vec2 pose(int col, vec3 f) { return mix(place(col, f.x), place(col, f.y), f.z); }

void vertex() {
	int col = int(VERTEX.x + 0.5);
	show = texelFetch(motion, ivec2(int(VERTEX.y + 0.5), int(now.x)), 0).a;
	vec2 at = pose(col, now);
	if (fade < 1.0) at = mix(pose(col, was), at, fade);
	at.x += CUSTOM0.x * (cos(yaw * turn) - 1.0) + CUSTOM0.y * sin(yaw * turn) + (at.x - axis - CUSTOM0.x) * (CUSTOM0.z - 1.0) * turn;
	at_ = at;
	VERTEX = show == 0.0 ? vec2(0.0) : at;
}

void fragment() {
	// a bright stroke runs round the outline and leaves a tail
	float turn_ = fract(atan(at_.y + 330.0, at_.x - axis) / 6.283185 - TIME * 1.15), run = pow(turn_, 5.0) + pow(fract(turn_ + 0.5), 9.0) * 0.7;
	COLOR = vec4(mix(edge.rgb, vec3(1.0), clamp(run * 0.85, 0.0, 1.0)), smoothstep(0.35, 0.65, texture(atlas, UV).a) * edge.a * (0.34 + 0.66 * clamp(run * 1.4, 0.0, 1.0)));
}
