shader_type canvas_item;
render_mode blend_add;

// Pure radial glow — no texture needed. Apply to a Sprite2D with any
// texture (we only use UV). The modulate color tints the glow.
// blend_add multiplies src by src alpha, so we keep alpha high and let
// `glow` shape the color directly, otherwise the halo is invisible.
// The smoothstep mask forces the glow to zero at the quad edge so the
// halo is a perfect circle with no visible square boundary.

uniform float intensity : hint_range(0.0, 2.0) = 0.9;
uniform float falloff : hint_range(1.0, 6.0) = 2.0;
uniform float pulse_speed : hint_range(0.0, 5.0) = 2.0;
uniform float pulse_amount : hint_range(0.0, 0.3) = 0.08;

void fragment() {
	float dist = length(UV - 0.5) * 2.0; // 0 center → 1 edge, ~1.41 corners
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	float glow = exp(-dist * falloff) * intensity * pulse;
	// Radial mask: 1.0 in the middle, 0.0 at the quad edge — kills the square.
	glow *= 1.0 - smoothstep(0.6, 1.0, dist);
	// Respect modulate alpha so code can dim the halo (e.g. dormant cores).
	glow *= COLOR.a;
	COLOR = vec4(COLOR.rgb * glow, 1.0);
}
