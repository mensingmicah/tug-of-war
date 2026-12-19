shader_type spatial;
// Parkland ground (visual only): world-space mottled grass, dirt and moss, darker worn
// shoulders beside the lanes and trampled rings round the pads. Lane segments and pad
// centers come from GameMap through MapDressing.apply_ground().

uniform sampler2D noise_large : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 grass_dark : source_color = vec3(0.05, 0.085, 0.04);
uniform vec3 grass_light : source_color = vec3(0.12, 0.16, 0.06);
uniform vec3 grass_dry : source_color = vec3(0.17, 0.16, 0.1);
uniform vec3 dirt : source_color = vec3(0.12, 0.1, 0.085);
uniform vec3 gravel : source_color = vec3(0.2, 0.2, 0.19);
uniform vec4 lane_segs[16];
uniform int lane_count = 0;
uniform float lane_half_width = 3.0;
uniform vec4 pads[12];
uniform int pad_count = 0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 p = world_pos.xz;
	float big = texture(noise_large, p * 0.012).r;
	float mid = texture(noise_large, p * 0.045 + vec2(0.37, 0.11)).r;
	float fine = texture(noise_detail, p * 0.35).r;
	float grain = texture(noise_detail, p * 1.7).r;

	vec3 col = mix(grass_dark, grass_light, smoothstep(0.35, 0.7, mid));
	col = mix(col, grass_dry, smoothstep(0.55, 0.8, big) * 0.7);
	col = mix(col, dirt, smoothstep(0.62, 0.78, mid * 0.6 + fine * 0.4) * 0.6);
	col *= 0.85 + 0.3 * grain;

	float lane_d = 1e5;
	for (int i = 0; i < lane_count; i++) {
		lane_d = min(lane_d, seg_dist(p, lane_segs[i].xy, lane_segs[i].zw));
	}
	float edge = lane_d - lane_half_width;
	// Gravel shoulder right at the curb, then worn dirt fading into grass.
	float shoulder = 1.0 - smoothstep(0.4, 1.6 + fine * 1.2, edge);
	float worn = 1.0 - smoothstep(1.0, 5.0 + big * 3.0, edge);
	col = mix(col, dirt * (0.8 + 0.4 * fine), worn * 0.55);
	col = mix(col, gravel * (0.7 + 0.6 * grain), shoulder);

	float pad_worn = 0.0;
	for (int i = 0; i < pad_count; i++) {
		float d = length(p - pads[i].xy) - pads[i].z;
		pad_worn = max(pad_worn, 1.0 - smoothstep(0.0, 3.5 + fine * 2.0, d));
	}
	col = mix(col, dirt * (0.75 + 0.5 * fine), pad_worn * 0.7);

	// Damp patches: darker and glossier.
	float wet = smoothstep(0.66, 0.74, texture(noise_large, p * 0.03 + vec2(0.7, 0.2)).r);
	wet = max(wet, shoulder * 0.4);
	col *= 1.0 - wet * 0.15;

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.35, wet);
	SPECULAR = 0.35;
	NORMAL_MAP = texture(detail_normal, p * 0.25).rgb;
	NORMAL_MAP_DEPTH = mix(1.2, 0.4, wet);
}
