shader_type spatial;
// Worn painted metal or fabric (visual only, Compatibility-safe): a base paint color broken up
// by a triplanar photo texture, chipped toward a darker under-layer, and caked with dust that
// rises from the ground (world height), so vehicles and troops sit in the terrain.

uniform vec3 paint : source_color = vec3(0.34, 0.31, 0.24);
uniform vec3 underlayer : source_color = vec3(0.12, 0.1, 0.08);
uniform vec3 dust : source_color = vec3(0.45, 0.4, 0.32);
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.6;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength = 0.0;
// How much the photo texture's own color shows through (0 = paint color only, broken by its light and dark).
uniform float photo_color = 0.0;
// Darkens creases: lower parts and faces pointing down get grime.
uniform float grime = 0.35;
uniform float chip = 0.35;
uniform float dust_height = 1.1;
uniform float roughness = 0.75;
uniform float metallic = 0.2;

varying vec3 wp;
varying vec3 wn;
varying vec3 op;
varying vec3 on;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	op = VERTEX;
	on = NORMAL;
}

vec3 tri(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(detail, p.yz * detail_scale).rgb * w.x + texture(detail, p.xz * detail_scale).rgb * w.y + texture(detail, p.xy * detail_scale).rgb * w.z;
}

vec3 tri_n(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(detail_normal, p.yz * detail_scale).rgb * w.x + texture(detail_normal, p.xz * detail_scale).rgb * w.y + texture(detail_normal, p.xy * detail_scale).rgb * w.z;
}

void fragment() {
	vec3 t = tri(op, on);
	float lum = dot(t, vec3(0.333));
	vec3 col = mix(paint * mix(0.75, 1.15, lum), paint * t * 2.2, photo_color);
	col *= mix(1.0, 0.55, grime * clamp(-on.y, 0.0, 1.0));
	float chipped = smoothstep(chip, chip - 0.08, lum);
	col = mix(col, underlayer * (0.6 + lum), chipped);
	float d = 1.0 - smoothstep(0.0, dust_height, wp.y);
	col = mix(col, dust * mix(0.85, 1.1, lum), d * 0.75);
	ALBEDO = col;
	ROUGHNESS = mix(roughness, 0.95, d);
	METALLIC = metallic * (1.0 - d) * (1.0 - chipped * 0.5);
	if (normal_strength > 0.0) {
		NORMAL_MAP = tri_n(op, on);
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
