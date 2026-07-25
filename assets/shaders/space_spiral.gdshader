shader_type canvas_item;

// Spacey spiral background — slow rotating galaxy arms + twinkling stars.
// Designed to be subtle: low alpha, dark tones, very slow motion.

uniform float time_scale : hint_range(0.0, 1.0) = 0.02;
uniform float spiral_tightness : hint_range(1.0, 10.0) = 4.0;
uniform float spiral_arms : hint_range(1.0, 6.0) = 3.0;
uniform float spiral_brightness : hint_range(0.0, 0.3) = 0.08;
uniform float star_density : hint_range(0.0, 1.0) = 0.15;
uniform float star_brightness : hint_range(0.0, 0.5) = 0.12;
uniform vec3 spiral_color : source_color = vec3(0.3, 0.2, 0.5);
uniform vec3 star_color : source_color = vec3(0.8, 0.85, 1.0);

// Simple hash for pseudo-random stars
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Noise for organic spiral variation
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Rotate UV around origin by angle (radians)
vec2 rotate_uv(vec2 p, float a) {
	float s = sin(a);
	float c = cos(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

void fragment() {
	vec2 uv = UV - 0.5;
	// Correct for aspect ratio so the spiral isn't stretched
	float aspect = (1.0 / TEXTURE_PIXEL_SIZE).x / (1.0 / TEXTURE_PIXEL_SIZE).y;
	uv.x *= aspect;

	float dist = length(uv);
	float angle = atan(uv.y, uv.x);
	float t = TIME * time_scale;

	// --- Spiral arms ---
	// Logarithmic spiral: angle + dist * tightness creates the spiral shape
	float spiral = angle * spiral_arms + dist * spiral_tightness * 6.28318 - t;
	float arm = sin(spiral) * 0.5 + 0.5;
	// Fade with distance from center
	float falloff = exp(-dist * 3.0);
	// Add noise variation to make it feel organic
	float n = noise(uv * 5.0 + t * 0.3) * 0.5 + 0.5;
	float spiral_val = arm * falloff * n * spiral_brightness;

	// --- Stars layer 1 (counterclockwise) ---
	vec2 uv1 = rotate_uv(uv, TIME * 0.01);
	vec2 star_uv = uv1 * 30.0;
	vec2 star_cell = floor(star_uv);
	vec2 star_frac = fract(star_uv);
	float star = 0.0;
	float h = hash(star_cell);
	if (h > 1.0 - star_density) {
		vec2 star_pos = vec2(hash(star_cell + 1.0), hash(star_cell + 2.0));
		float d = length(star_frac - star_pos);
		float twinkle = sin(TIME * (1.0 + h * 3.0) + h * 6.28318) * 0.5 + 0.5;
		star = smoothstep(0.16, 0.0, d) * twinkle * star_brightness;
	}

	// --- Stars layer 2 (clockwise, smaller & denser) ---
	vec2 uv2 = rotate_uv(uv, -TIME * 0.015);
	vec2 star_uv2 = uv2 * 60.0;
	vec2 star_cell2 = floor(star_uv2);
	vec2 star_frac2 = fract(star_uv2);
	float h2 = hash(star_cell2 + 100.0);
	if (h2 > 1.0 - star_density * 0.6) {
		vec2 star_pos2 = vec2(hash(star_cell2 + 3.0), hash(star_cell2 + 4.0));
		float d2 = length(star_frac2 - star_pos2);
		float twinkle2 = sin(TIME * (2.0 + h2 * 4.0) + h2 * 6.28318) * 0.5 + 0.5;
		star += smoothstep(0.12, 0.0, d2) * twinkle2 * star_brightness * 0.6;
	}

	// --- Combine ---
	vec3 col = spiral_color * spiral_val + star_color * star;
	// Keep the base dark background color
	vec3 base = vec3(0.05, 0.05, 0.09);
	COLOR = vec4(base + col, 1.0);
}
