shader_type canvas_item;
// Trees and stones at night. They lean a little in the wind; the stars on them and the pink crystals give light of their own.
uniform float wind = 1.0;
varying vec2 at;
varying float beat_;
void vertex() {
	float beat = TIME * 1.4 + MODEL_MATRIX[3].x * 0.013 + MODEL_MATRIX[3].y * 0.007;
	at = VERTEX;
	beat_ = MODEL_MATRIX[3].x;
	VERTEX.x += (sin(beat) + 0.4 * sin(beat * 2.7)) * 0.014 * min(VERTEX.y, 0.0) * wind;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float star = smoothstep(0.80, 0.95, c.r) * smoothstep(0.62, 0.80, c.g) * smoothstep(0.80, 0.55, c.b) * smoothstep(0.08, 0.22, c.g - c.b);
	float gem = smoothstep(0.80, 0.95, c.r) * smoothstep(0.42, 0.18, c.g) * smoothstep(0.35, 0.5, c.b);
	float moon = smoothstep(-20.0, -200.0, at.y) * 0.24;      // the crown catches the moon
	c.rgb *= 1.0 + moon;
	c.rgb += vec3(1.3, 0.95, 0.45) * star * (0.75 + 0.25 * sin(TIME * 2.3 + beat_)) + vec3(1.0, 0.12, 0.45) * gem * 0.7;
	COLOR = c * COLOR;
}
