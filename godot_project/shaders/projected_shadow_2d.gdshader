shader_type canvas_item;
render_mode blend_mul;

// True Watercolor Glaze Projected Cast Shadow (blend_mul preserves 100% of painted stone grain & grout lines!).
// Calibrated directly to the measured sunlit stone [237,211,188] -> balustrade shadow [160,134,115] ratio
// (~0.70 warm slate-taupe wash — luminous and airy, NEVER unrealistically dark or muddy!).

uniform vec3 shadow_mul_tint : source_color = vec3(0.70, 0.67, 0.68);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.85;
uniform float soft_blur_px : hint_range(0.0, 4.0) = 1.9;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * soft_blur_px;
	float a = texture(TEXTURE, UV).a * 0.36;
	a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(px.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV + vec2(0.0, px.y)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(0.0, px.y)).a * 0.16;
	// Crisp warm glaze at ankles/legs (v_local_y ~ 0), softly diffusing into airy sunlit penumbra up toward torso/head!
	float h_frac = clamp(-v_local_y / 840.0, 0.0, 1.0);
	float dist_fade = mix(1.0, 0.56, smoothstep(0.18, 0.90, h_frac));
	float mask = clamp(a * shadow_strength * dist_fade, 0.0, 1.0);
	vec3 mul_col = mix(vec3(1.0), shadow_mul_tint, mask);
	COLOR = vec4(mul_col, 1.0);
}
