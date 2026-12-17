shader_type sky;
// Neon Rush sky: night gradient + magenta horizon haze, procedural stars and a
// soft moon. Everything is computed, so there are no sky textures to ship.

uniform vec3 top_color : source_color = vec3(0.016, 0.012, 0.062);
uniform vec3 horizon_color : source_color = vec3(0.28, 0.05, 0.40);
uniform vec3 ground_color : source_color = vec3(0.008, 0.008, 0.028);
uniform vec3 haze_color : source_color = vec3(0.95, 0.18, 0.72);
uniform vec3 moon_color : source_color = vec3(1.0, 0.94, 0.99);
uniform vec3 moon_direction = vec3(0.38, 0.30, -0.87);
uniform float horizon_power : hint_range(0.1, 2.0) = 0.48;
uniform float star_threshold : hint_range(0.9, 1.0) = 0.9955;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;

	vec3 col = mix(horizon_color, top_color, clamp(pow(max(h, 0.0), horizon_power), 0.0, 1.0));
	col = mix(col, ground_color, clamp(-h * 3.0, 0.0, 1.0));

	// Magenta haze hugging the horizon line, like a city glow.
	col += haze_color * exp(-abs(h) * 8.0) * 0.55;

	// Stars (twinkling, only above the horizon).
	if (h > 0.015) {
		vec3 cell = floor(dir * 128.0);
		float r = hash31(cell);
		if (r > star_threshold) {
			float brightness = (r - star_threshold) / max(1.0 - star_threshold, 0.0001);
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.4 + r * 240.0);
			col += vec3(0.72, 0.84, 1.0) * brightness * twinkle * 3.5;
		}
	}

	// Moon: tight disc plus a wide halo.
	float md = distance(dir, normalize(moon_direction));
	col += moon_color * exp(-md * 520.0) * 5.0;
	col += moon_color * smoothstep(0.085, 0.02, md) * 0.22;

	COLOR = col;
}
