shader_type canvas_item;
render_mode blend_mul;

// Razor-crisp Sole-to-Stone Contact Crease (blend_mul):
// Adds tight physical ambient occlusion strictly along the bottom 3-4px rubber-tread crease
// where planted shoes touch the sunlit stone, keeping the main cast shadow airy and luminous!

uniform vec3 ao_mul_tint : source_color = vec3(0.54, 0.53, 0.59);
uniform float ao_strength : hint_range(0.0, 1.0) = 0.84;
uniform float blur_px : hint_range(0.0, 16.0) = 8.0;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	float h_px = max(0.0, -v_local_y);
	// Hugs BOTH planted flat soles and perspective-higher heel-strike soles (h <= 46 atlas px), fading softly to 0 on lifted swings!
	float ground_band = 1.0 - smoothstep(22.0, 48.0, h_px);
	if (ground_band <= 0.001) {
		COLOR = vec4(1.0, 1.0, 1.0, 1.0);
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE * blur_px;
		// Bias slightly upward in UV (-y) so contact AO hugs tight 0.00px under the sole and feathers softly downward!
		float a = texture(TEXTURE, UV).a * 0.34;
		a += texture(TEXTURE, UV + vec2(0.0, -px.y * 0.6)).a * 0.24;
		a += texture(TEXTURE, UV + vec2(px.x * 0.7, -px.y * 0.4)).a * 0.14;
		a += texture(TEXTURE, UV + vec2(-px.x * 0.7, -px.y * 0.4)).a * 0.14;
		a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a * 0.07;
		a += texture(TEXTURE, UV + vec2(-px.x, 0.0)).a * 0.07;
		float mask = clamp(a * ao_strength * ground_band, 0.0, 1.0);
		COLOR = vec4(mix(vec3(1.0), ao_mul_tint, mask), 1.0);
	}
}
