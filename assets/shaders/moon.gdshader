shader_type canvas_item;

// Planet look for cores: shaded sphere with darker craters and soft limb
// darkening. Neutral cores use the grey moon palette; owned cores set
// `use_tint` and `tint` (the faction color) so the same crater/sphere
// shading shows through their red/blue.

uniform vec3 base_color : source_color = vec3(0.72, 0.73, 0.75);
uniform vec3 crater_color : source_color = vec3(0.45, 0.46, 0.5);
uniform float limb_darkening : hint_range(0.0, 1.0) = 0.35;
uniform bool use_tint = false;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);

// A few fixed crater centers (UV space) and radii.
const int CRATER_COUNT = 6;
const vec2 CRATERS[CRATER_COUNT] = {
	vec2(0.38, 0.34), vec2(0.62, 0.30), vec2(0.55, 0.58),
	vec2(0.34, 0.62), vec2(0.70, 0.52), vec2(0.48, 0.44)
};
const float CRATER_R[CRATER_COUNT] = { 0.09, 0.06, 0.11, 0.05, 0.07, 0.04 };

void fragment() {
	vec2 p = UV - 0.5;
	float dist = length(p) * 2.0; // 0 center → 1 edge

	// Start from the texture alpha so the planet keeps the sprite's round shape.
	float tex_a = texture(TEXTURE, UV).a;

	vec3 col = base_color;

	// Darker craters with soft edges.
	for (int i = 0; i < CRATER_COUNT; i++) {
		float d = length(UV - CRATERS[i]);
		float c = 1.0 - smoothstep(CRATER_R[i] * 0.6, CRATER_R[i], d);
		col = mix(col, crater_color, c * 0.8);
	}

	// Fake sphere shading: darker toward the limb, slight top-left light.
	float light = clamp(0.6 - p.x * 0.8 - p.y * 0.8, 0.0, 1.0);
	col *= 1.0 - limb_darkening * dist * dist;
	col += base_color * light * 0.15;

	// Owned cores: re-tint the shaded grey toward the faction color while
	// keeping the crater/limb contrast.
	if (use_tint) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = tint * (lum * 1.4);
	}

	COLOR = vec4(col, tex_a);
}
