shader_type spatial;
// Desert battlefield ground (visual only, browser-safe). Poly Haven CC0 photo textures: dry
// cracked earth broken up by sandy gravel, rutted vehicle tracks worn along the routes between
// sites, and packed gravel round each pad and base. Two texture scales hide tiling.

uniform sampler2D dry_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D track_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D track_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Routes as (ax, az, bx, bz) and sites as (x, z, radius, 0).
uniform vec4 tracks[16];
uniform int track_count = 0;
uniform vec4 sites[12];
uniform int site_count = 0;
uniform float track_half_width = 2.6;
uniform float tile = 0.22;
uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.88);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ba = b - a;
	float h = clamp(dot(p - a, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(p - a - ba * h);
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + vec2(0.3, 0.7)).r;
	float n3 = texture(noise, p * 0.2 + vec2(0.6, 0.1)).r;
	vec2 uv = p * tile;
	vec2 uv2 = p * tile * 0.37 + vec2(0.17, 0.43);
	vec3 col = mix(texture(dry_albedo, uv).rgb, texture(dry_albedo, uv2).rgb, 0.4);
	vec3 nrm = texture(dry_normal, uv).rgb;
	// Drifts of sandy gravel.
	float sand_w = smoothstep(0.45, 0.75, n1 * 0.75 + n2 * 0.25) * 0.8;
	col = mix(col, texture(sand_albedo, uv * 0.9).rgb, sand_w);
	nrm = mix(nrm, texture(sand_normal, uv * 0.9).rgb, sand_w);
	// Worn tracks along the routes, with ragged edges.
	float td = 1e5;
	for (int i = 0; i < track_count; i++) {
		td = min(td, seg_dist(p, tracks[i].xy, tracks[i].zw));
	}
	float track_w = (1.0 - smoothstep(track_half_width * 0.5, track_half_width + 1.0, td + (n3 - 0.5) * 2.0)) * mix(0.55, 0.9, n2);
	col = mix(col, texture(track_albedo, uv * 0.8).rgb, track_w);
	nrm = mix(nrm, texture(track_normal, uv * 0.8).rgb, track_w);
	// Packed gravel round sites.
	float sd = 1e5;
	for (int i = 0; i < site_count; i++) {
		sd = min(sd, length(p - sites[i].xy) - sites[i].z);
	}
	float grav_w = 1.0 - smoothstep(-1.0, 2.5, sd + (n3 - 0.5) * 2.5);
	col = mix(col, texture(gravel_albedo, uv * 1.3).rgb, grav_w * 0.85);
	nrm = mix(nrm, texture(gravel_normal, uv * 1.3).rgb, grav_w * 0.85);
	col *= mix(0.86, 1.07, n2) * tint;
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(l), col, 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.4;
}
