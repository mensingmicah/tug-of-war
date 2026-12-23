shader_type spatial;
// Wet city streets (visual only, browser-safe): cracked asphalt at two scales, drifts of concrete
// grit, and standing puddles that mirror the sky. Kept darker than troops so they stay readable.

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Pads and bases as (x, z, radius, 0): swept dry, so markers and buildings stay clear.
uniform vec4 sites[12];
uniform int site_count = 0;
uniform float tile = 0.2;
uniform vec3 tint : source_color = vec3(0.98, 0.99, 1.0);
uniform float puddles = 0.54;
// Cast slabs, in metres: joints every slab, each slab a slightly different grey.
uniform vec2 slab = vec2(4.5, 7.5);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(noise, p * 0.011).r;
	float n2 = texture(noise, p * 0.045 + vec2(0.3, 0.7)).r;
	float n3 = texture(noise, p * 0.19 + vec2(0.6, 0.1)).r;
	vec2 uv = p * tile;
	vec3 col = mix(texture(asphalt_albedo, uv).rgb, texture(asphalt_albedo, uv.yx * 0.43 + 0.3).rgb, 0.45);
	vec3 nrm = texture(asphalt_normal, uv).rgb;
	float grit = smoothstep(0.52, 0.72, n2 * 0.6 + n3 * 0.4) * 0.55;
	col = mix(col, vec3(dot(texture(grit_albedo, uv * 1.6).rgb, vec3(0.333))) * 0.6, grit);
	nrm = mix(nrm, texture(grit_normal, uv * 1.6).rgb, grit);
	// Patched and oil-stained slabs.
	col *= mix(0.72, 1.12, n1) * mix(0.85, 1.08, n3);
	vec2 cell = p / slab;
	vec2 id = floor(cell);
	col *= mix(0.86, 1.1, fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5));
	vec2 edge = min(fract(cell), 1.0 - fract(cell)) * slab;
	float joint = 1.0 - smoothstep(0.02, 0.07, min(edge.x, edge.y));
	col = mix(col, col * 0.35, joint * 0.8);
	// Tyre-dark wheel tracks up the lanes.
	col *= mix(1.0, 0.82, smoothstep(0.55, 0.95, abs(sin(p.x * 1.4))) * n2);
	float sd = 1e5;
	for (int i = 0; i < site_count; i++) {
		sd = min(sd, length(p - sites[i].xy) - sites[i].z);
	}
	float wet = smoothstep(1.0 - puddles, 1.04 - puddles, n2 * 0.7 + n1 * 0.3 + (n3 - 0.5) * 0.12) * (1.0 - grit) * smoothstep(-1.0, 2.0, sd);
	float damp = smoothstep(0.86 - puddles, 1.02 - puddles, n2 * 0.7 + n1 * 0.3);
	col *= tint * mix(1.0, 0.78, damp);
	col = mix(vec3(dot(col, vec3(0.333))), col, 0.5) * 1.35;
	ALBEDO = mix(col, col * 0.5, wet);
	ROUGHNESS = mix(mix(0.92, 0.6, damp), 0.04, wet);
	SPECULAR = mix(0.4, 0.8, wet);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), wet);
	NORMAL_MAP_DEPTH = 1.1;
}
