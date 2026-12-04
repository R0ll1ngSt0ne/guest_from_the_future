shader_type canvas_item;

// Godot 4.7.2 Distance-Calibrated Multi-Frequency Anchored 2D Wind-Sway Shader.
// Strictly applied ONLY to separated transparent vegetation RGBA layers
// (zero masonry, zero balconies, zero stone pots ever included!).
// Uses normalized [pin_y_base .. pin_y_tip] UV coordinates so foreground bottom-strip plants
// (e.g. UV.y in 0.82..1.0) receive FULL calibrated tip amplitude instead of near-zero (1-UV.y)!

uniform float amp_px : hint_range(0.0, 16.0) = 2.4;
uniform float speed : hint_range(0.1, 6.0) = 1.45;
uniform float freq_x : hint_range(0.0005, 0.05) = 0.0060;
uniform float freq_y : hint_range(0.0005, 0.05) = 0.0045;
uniform float phase_offset : hint_range(0.0, 6.283185) = 0.0;
// 0 = uniform canopy ripple (distant trees), 1 = base-to-tip linear pin (fg flowers/leaves),
// 2 = top-to-bottom pin (hanging vines), 3 = dual-end arch pin (pinned at pin_y_base & pin_y_tip, full sway in middle!)
uniform int pin_mode = 0;
uniform float pin_y_base : hint_range(0.0, 1.0) = 1.0;
uniform float pin_y_tip : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px_size = TEXTURE_PIXEL_SIZE;
	vec2 px_coord = UV / px_size;
	float w_pin = 1.0;
	if (pin_mode == 1 || pin_mode == 2) {
		float denom = pin_y_tip - pin_y_base;
		float t = (abs(denom) > 0.0001) ? clamp((UV.y - pin_y_base) / denom, 0.0, 1.0) : 1.0;
		w_pin = pow(t, 1.25);
	} else if (pin_mode == 3) {
		float denom = max(0.0001, abs(pin_y_tip - pin_y_base));
		float t = clamp((UV.y - min(pin_y_base, pin_y_tip)) / denom, 0.0, 1.0);
		w_pin = sin(t * 3.14159265);
	}

	float ph = TIME * speed + phase_offset;
	float gust_x = sin(ph + px_coord.x * freq_x + px_coord.y * freq_y)
		+ 0.42 * sin(1.73 * ph - px_coord.x * (freq_x * 1.45) + 0.7);
	float gust_y = cos(ph * 0.92 + px_coord.x * (freq_x * 0.85) - px_coord.y * freq_y);

	vec2 offset_uv = vec2(amp_px * w_pin * gust_x, (amp_px * 0.28) * w_pin * gust_y) * px_size;
	vec2 uv_s = UV - offset_uv;
	if (uv_s.x < 0.0 || uv_s.x > 1.0 || uv_s.y < 0.0 || uv_s.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		COLOR = texture(TEXTURE, uv_s);
	}
}
