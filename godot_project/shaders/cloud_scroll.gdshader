shader_type canvas_item;

// Smooth 60FPS Multi-Layer Hand-Painted Parallax Cloud Shader
// Supports 3 instant-switch presets (1 = Subtle Wisps, 2 = Dual-Parallax [DEFAULT], 3 = Rich 3-Layer, 0 = Clear)
// Scrolls cleanly inside a scene's `sky_mask` behind buildings, trees, and skyline structures,
// with configurable tint for sunlit daytime, orbital twilight, or alien skies.

uniform sampler2D sky_mask : filter_linear;
uniform sampler2D clouds_far : filter_linear, repeat_enable;
uniform sampler2D clouds_near : filter_linear, repeat_enable;
uniform sampler2D clouds_wisps : filter_linear, repeat_enable;

uniform int cloud_preset = 2; // 0=Clear, 1=Subtle Wisps, 2=Dual-Parallax, 3=Rich 3-Layer
uniform vec3 cloud_tint = vec3(1.0, 0.99, 0.96);
uniform float time_sec = 0.0;
uniform float cloud_opacity = 0.78;
uniform float max_sky_v = 0.62;

vec4 sample_band(sampler2D tex, float u, float v) {
	if (v < 0.0 || v > 1.0) {
		return vec4(0.0);
	}
	vec4 c = texture(tex, vec2(fract(u), clamp(v, 0.0, 1.0)));
	float ef = smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.86, v);
	return vec4(c.rgb, c.a * ef);
}

void over_blend(inout vec3 acc_rgb, inout float acc_a, vec4 layer) {
	float out_a = layer.a + acc_a * (1.0 - layer.a);
	if (out_a > 0.0001) {
		acc_rgb = (layer.rgb * layer.a + acc_rgb * (acc_a * (1.0 - layer.a))) / out_a;
	}
	acc_a = out_a;
}

void fragment() {
	float sm = texture(sky_mask, UV).r;
	if (cloud_preset <= 0 || sm < 0.005 || UV.y > max_sky_v) {
		COLOR = vec4(0.0);
	} else {
		vec3 acc_rgb = vec3(0.0);
		float acc_a = 0.0;
		float preset_op = cloud_opacity;

		if (cloud_preset == 1) {
			vec4 w1 = sample_band(clouds_wisps, UV.x - time_sec * 0.008 + 0.12, (UV.y - 0.03) / 0.34);
			vec4 w2 = sample_band(clouds_wisps, UV.x - time_sec * 0.015 + 0.61, (UV.y - 0.15) / 0.36);
			w1.a *= 0.44;
			w2.a *= 0.36;
			over_blend(acc_rgb, acc_a, w1);
			over_blend(acc_rgb, acc_a, w2);
		} else if (cloud_preset == 2) {
			vec4 far_c = sample_band(clouds_far, UV.x - time_sec * 0.009 + 0.22, (UV.y - 0.16) / 0.30);
			vec4 wisp_c = sample_band(clouds_wisps, UV.x - time_sec * 0.017 + 0.08, (UV.y - 0.01) / 0.34);
			far_c.a *= 0.60;
			wisp_c.a *= 0.52;
			over_blend(acc_rgb, acc_a, far_c);
			over_blend(acc_rgb, acc_a, wisp_c);
		} else {
			vec4 far_c = sample_band(clouds_far, UV.x - time_sec * 0.007 + 0.18, (UV.y - 0.18) / 0.30);
			vec4 mid_c = sample_band(clouds_near, UV.x - time_sec * 0.014 + 0.52, (UV.y - 0.08) / 0.33);
			vec4 hi_c = sample_band(clouds_wisps, UV.x - time_sec * 0.022 + 0.05, (UV.y - 0.00) / 0.30);
			far_c.a *= 0.66;
			mid_c.a *= 0.56;
			hi_c.a *= 0.48;
			over_blend(acc_rgb, acc_a, far_c);
			over_blend(acc_rgb, acc_a, mid_c);
			over_blend(acc_rgb, acc_a, hi_c);
			preset_op = cloud_opacity * 1.05;
		}

		vec3 lit_rgb = clamp(acc_rgb * cloud_tint, 0.0, 1.0);
		COLOR = vec4(lit_rgb, clamp(acc_a * sm * preset_op, 0.0, 0.85));
	}
}
