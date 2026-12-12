shader_type canvas_item;

// Masks an exact twin of OmniActor's live Sprite2D strictly to the character's
// real hand-painted curled fingers (+ their ink outlines) around `hand_uv`,
// so carried props sit cleanly INSIDE the gripping hand.
uniform vec2 hand_uv = vec2(0.5, 0.5);
uniform vec2 radius_uv = vec2(0.01, 0.01);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = (UV - hand_uv) / max(radius_uv, vec2(0.0001));
	float dist = length(d);
	if (c.a < 0.1 || dist > 1.0) {
		COLOR = vec4(0.0);
	} else {
		float radial = 1.0 - smoothstep(0.62, 1.0, dist);
		float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		float skin = smoothstep(0.14, 0.24, c.r - c.b) * smoothstep(0.42, 0.58, c.r);
		float ink = (1.0 - smoothstep(0.20, 0.34, luma)) * (1.0 - smoothstep(0.45, 0.78, dist));
		float keep = clamp(max(skin, ink), 0.0, 1.0) * radial;
		COLOR = vec4(c.rgb, c.a * keep) * COLOR;
	}
}
