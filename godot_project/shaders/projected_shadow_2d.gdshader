shader_type canvas_item;
render_mode blend_mul;

// Hand-Painted Watercolor Glaze Projected Cast Shadow (blend_mul preserves 100% of painted stone grain!):
// Color-matched directly to the measured sunlit stone [241,208,177] -> balustrade shadow [164,139,128] ratio:
// vec3(0.680, 0.669, 0.721) cool sky-lit lavender-slate wash with soft 9-tap penumbra & subtle paper granulation.

uniform vec3 shadow_root_tint : source_color = vec3(0.57, 0.56, 0.63);
uniform vec3 shadow_mul_tint : source_color = vec3(0.675, 0.665, 0.718);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.92;
uniform float soft_blur_px : hint_range(0.0, 6.0) = 3.2;

varying float v_local_y;
varying vec2 v_world_pos;

float _paper_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_local_y = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Match the painted balustrade's ~1.1px crispness along the planted sole/ankle/lower calf (h < 0.24),
	// then feather softly to 3.2px airy watercolor penumbra up across the torso & head!
	float h_frac = clamp((-v_local_y - 10.0) / 840.0, 0.0, 1.0);
	float blur_r = mix(1.05, soft_blur_px, smoothstep(0.14, 0.58, h_frac));
	vec2 px = TEXTURE_PIXEL_SIZE * blur_r;
	// Smooth 9-tap Gaussian-weighted penumbra kernel (ZERO hard graphic polygon edges!)
	float a = texture(TEXTURE, UV).a * 0.24;
	a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a * 0.12;
	a += texture(TEXTURE, UV - vec2(px.x, 0.0)).a * 0.12;
	a += texture(TEXTURE, UV + vec2(0.0, px.y)).a * 0.12;
	a += texture(TEXTURE, UV - vec2(0.0, px.y)).a * 0.12;
	a += texture(TEXTURE, UV + vec2(px.x, px.y) * 0.72).a * 0.07;
	a += texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.72).a * 0.07;
	a += texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.72).a * 0.07;
	a += texture(TEXTURE, UV + vec2(-px.x, -px.y) * 0.72).a * 0.07;
	// Subtle cold-press watercolor paper granulation so shadow integrates organically with hand-painted limestone!
	float g1 = _paper_hash(floor(v_world_pos * 0.35));
	float g2 = _paper_hash(floor(v_world_pos * 0.14) + vec2(17.3, 9.1));
	float paper_mod = mix(0.92, 1.06, g1 * 0.55 + g2 * 0.45);
	float root_zone = 1.0 - smoothstep(0.04, 0.24, h_frac);
	vec3 tint = mix(shadow_mul_tint, shadow_root_tint, root_zone);
	float dist_fade = mix(1.0, 0.60, smoothstep(0.20, 0.90, h_frac));
	float mask = clamp(a * shadow_strength * dist_fade * paper_mod, 0.0, 1.0);
	vec3 mul_col = mix(vec3(1.0), tint, mask);
	COLOR = vec4(mul_col, 1.0);
}
