shader_type spatial;
// Gritty terrain (visual only, works in the browser's Compatibility renderer): Poly Haven CC0
// photo textures blended by world-space noise: dry cracked ground, rutted mud and gravel, with
// a cracked-asphalt road strip where `road_a`..`road_b` runs. Texture breakup at two scales so
// tiling doesn't show from the tactical camera.

uniform sampler2D dry_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 road_a = vec2(-60.0, 40.0);
uniform vec2 road_b = vec2(60.0, -40.0);
uniform float road_half_width = 4.0;
uniform float tile = 0.22;
uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.88);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg_dist(vec2 p, vec2 a, vec2 b, out float along) {
	vec2 ba = b - a;
	float h = clamp(dot(p - a, ba) / dot(ba, ba), 0.0, 1.0);
	along = h * length(ba);
	return length(p - a - ba * h);
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + vec2(0.3, 0.7)).r;
	vec2 uv = p * tile;
	vec2 uv2 = p * tile * 0.37 + vec2(0.17, 0.43);
	vec3 dry = mix(texture(dry_albedo, uv).rgb, texture(dry_albedo, uv2).rgb, 0.4);
	vec3 mud = mix(texture(mud_albedo, uv * 0.8).rgb, texture(mud_albedo, uv2).rgb, 0.3);
	vec3 grav = texture(gravel_albedo, uv * 1.3).rgb;
	float along;
	float d = seg_dist(p, road_a, road_b, along) - road_half_width;
	float mud_w = smoothstep(0.3, 0.85, n1 * 0.7 + n2 * 0.3 + (1.0 - smoothstep(0.0, 7.0, d)) * 0.3) * 0.75;
	float grav_w = (1.0 - smoothstep(0.0, 1.5 + n2 * 2.0, d)) * (1.0 - step(d, 0.0));
	vec3 col = mix(dry, mud, mud_w);
	vec3 nrm = mix(texture(dry_normal, uv).rgb, texture(mud_normal, uv * 0.8).rgb, mud_w);
	col = mix(col, grav, grav_w);
	nrm = mix(nrm, texture(gravel_normal, uv * 1.3).rgb, grav_w);
	float rough = 0.95;
	// Road: cracked asphalt with a broken edge.
	float edge_noise = (n2 - 0.5) * 1.2;
	float road = 1.0 - smoothstep(-0.2, 0.2, d + edge_noise);
	vec2 dir = normalize(road_b - road_a);
	vec2 ruv = vec2(dot(p - road_a, vec2(-dir.y, dir.x)), along) * 0.18;
	vec3 rcol = texture(road_albedo, ruv).rgb;
	vec3 rarm = texture(road_arm, ruv).rgb;
	// Faded painted edge line.
	float line = smoothstep(0.12, 0.06, abs(abs(dot(p - road_a, vec2(-dir.y, dir.x))) - (road_half_width - 0.5)));
	rcol = mix(rcol, vec3(0.62, 0.58, 0.48), line * smoothstep(0.35, 0.6, n2) * 0.6);
	col = mix(col, rcol, road);
	nrm = mix(nrm, texture(road_normal, ruv).rgb, road);
	rough = mix(rough, rarm.g, road);
	// Large-scale tonal variation so the field never reads as one flat swatch.
	col *= mix(0.85, 1.08, n2) * tint;
	// Pull the photo textures toward one dusty palette.
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(l), col, 0.55);
	ALBEDO = col;
	ROUGHNESS = rough;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.4;
}
