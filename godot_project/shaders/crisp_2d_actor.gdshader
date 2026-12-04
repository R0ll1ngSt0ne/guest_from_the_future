shader_type canvas_item;

// AAA 2D Hand-Painted Actor Crispness Shader
// Solves BOTH problems simultaneously on downscaled High-DPI 840x990 atlases:
//   1. Negative mipmap LOD bias (-0.82) stops GPU trilinear Mip-1 blurring at ~0.5x display scale
//      while STILL smoothly using hardware mipmaps at tiny scales (zero pixelation shimmer!).
//   2. Interior-only AMD CAS Contrast-Adaptive Sharpening + charcoal ink reinforcement restores crisp
//      fountain-pen lines matching 1:1 painted backgrounds WITHOUT alpha edge halos!

uniform float lod_bias : hint_range(-1.5, 0.5) = -0.82;
uniform float sharpen_strength : hint_range(0.0, 1.0) = 0.56;
uniform float ink_darken : hint_range(0.0, 0.35) = 0.14;
uniform float edge_tighten : hint_range(0.0, 1.0) = 0.15;

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV, lod_bias);
	if (c.a < 0.01) {
		COLOR = vec4(0.0);
	} else {
		// 4-neighbor Contrast-Adaptive Sharpening strictly on opaque interior pixels (never halos alpha edges!)
		vec2 px = TEXTURE_PIXEL_SIZE * 1.15;
		vec4 n = texture(TEXTURE, UV + vec2(0.0, -px.y), lod_bias);
		vec4 s = texture(TEXTURE, UV + vec2(0.0,  px.y), lod_bias);
		vec4 e = texture(TEXTURE, UV + vec2( px.x, 0.0), lod_bias);
		vec4 w = texture(TEXTURE, UV + vec2(-px.x, 0.0), lod_bias);

		float min_a = min(c.a, min(min(n.a, s.a), min(e.a, w.a)));
		float interior = smoothstep(0.65, 0.98, min_a);

		vec3 avg = 0.25 * (n.rgb + s.rgb + e.rgb + w.rgb);
		vec3 min_rgb = min(c.rgb, min(min(n.rgb, s.rgb), min(e.rgb, w.rgb)));
		vec3 max_rgb = max(c.rgb, max(max(n.rgb, s.rgb), max(e.rgb, w.rgb)));

		vec3 amp = clamp(min(min_rgb, 1.0 - max_rgb) / max(max_rgb, vec3(0.001)), 0.0, 1.0);
		float cas_w = (amp.r + amp.g + amp.b) * 0.3333;
		vec3 sharp_rgb = clamp(c.rgb + (c.rgb - avg) * (sharpen_strength * (0.65 + 0.75 * cas_w) * interior), 0.0, 1.0);

		// Subtle warm-charcoal ink reinforcement matching 1:1 painted background line weight
		float luma = dot(sharp_rgb, vec3(0.299, 0.587, 0.114));
		float ink_mask = (1.0 - smoothstep(0.14, 0.34, luma)) * interior;
		sharp_rgb *= (1.0 - ink_darken * ink_mask);

		// Clean silhouette alpha edge for chroma actors (edge_tighten=1.0), preserve soft feather on in-scene overlays (0.0)
		float crisp_a = mix(c.a, smoothstep(0.06, 0.94, c.a), edge_tighten);

		COLOR = vec4(sharp_rgb, crisp_a) * v_mod;
	}
}
