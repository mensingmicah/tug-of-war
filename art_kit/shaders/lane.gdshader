shader_type spatial;
// Old highway concrete (visual only): poured panels with seams, worn painted edge lines,
// tire-darkened tracks, cracks and rain puddles that catch reflections. One material per lane
// strip; seg_a/seg_b are its ends on the ground plane.

uniform sampler2D noise_large : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec2 seg_a;
uniform vec2 seg_b;
uniform float half_width = 3.0;
uniform vec3 concrete : source_color = vec3(0.26, 0.27, 0.28);
uniform vec3 concrete_dark : source_color = vec3(0.13, 0.14, 0.15);
uniform vec3 paint : source_color = vec3(0.78, 0.76, 0.68);
uniform float panel_length = 6.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 dir = normalize(seg_b - seg_a);
	vec2 side = vec2(-dir.y, dir.x);
	float along = dot(p - seg_a, dir);
	float across = dot(p - seg_a, side);

	float big = texture(noise_large, p * 0.05).r;
	float fine = texture(noise_detail, p * 0.6).r;
	float grain = texture(noise_detail, p * 2.3).r;

	// Each panel gets its own tone.
	float panel_id = floor(along / panel_length) + (across > 0.0 ? 17.0 : 0.0);
	float panel_tone = fract(sin(panel_id * 12.9898) * 43758.5453);
	vec3 col = mix(concrete_dark, concrete, 0.45 + 0.35 * panel_tone + 0.25 * (big - 0.5));
	col *= 0.85 + 0.3 * grain;

	// Tire tracks: two darker bands per half.
	float a = abs(across);
	float tracks = smoothstep(0.5, 0.0, abs(a - half_width * 0.5)) * 0.25;
	col *= 1.0 - tracks;

	// Seams: transverse every panel, one down the middle.
	float t = abs(fract(along / panel_length + 0.5) - 0.5) * panel_length;
	float seam = 1.0 - smoothstep(0.02, 0.06, min(t, a));
	col *= 1.0 - seam * 0.6;

	// Worn painted edge lines, dashed centre line.
	float edge_line = smoothstep(0.1, 0.05, abs(a - (half_width - 0.45)));
	float dash = step(0.5, fract(along / 4.0)) * smoothstep(0.08, 0.04, abs(a - 0.35));
	float wear = smoothstep(0.35, 0.65, fine + big * 0.3);
	col = mix(col, paint, max(edge_line, dash * 0.6) * wear * 0.75);

	// Cracks.
	float crack = smoothstep(0.015, 0.0, abs(texture(noise_large, p * 0.18).r - 0.5)) * smoothstep(0.4, 0.7, big);
	col *= 1.0 - crack * 0.5;

	// Puddles.
	float puddle = smoothstep(0.73, 0.76, texture(noise_large, p * 0.11 + vec2(0.31, 0.77)).r);
	col = mix(col, col * 0.82, puddle);

	ALBEDO = col;
	ROUGHNESS = mix(0.8 + 0.15 * grain, 0.06, puddle);
	SPECULAR = 0.5;
	NORMAL_MAP = texture(detail_normal, p * 0.5).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.0, puddle);
}
