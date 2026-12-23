shader_type spatial;
// Weathered city concrete and stone (visual only, browser-safe): a photo texture mapped from three
// sides, big uneven stains, rain streaks running down walls, and wet soot rising from the street.

uniform vec3 paint : source_color = vec3(0.5);
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.3;
// How much of the photo's own color shows.
uniform float photo_color = 0.5;
uniform float streaks = 0.42;
uniform float stains = 0.45;
uniform float soot_height = 1.4;
uniform vec3 soot : source_color = vec3(0.13, 0.13, 0.135);
uniform float roughness = 0.85;

global uniform float wetness;

varying vec3 wp;
varying vec3 wn;
varying vec3 op;
varying vec3 on;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(on), vec3(6.0));
	w /= (w.x + w.y + w.z);
	vec3 s = op * detail_scale;
	vec3 t = texture(detail, s.zy).rgb * w.x + texture(detail, s.xz).rgb * w.y + texture(detail, s.xy).rgb * w.z;
	vec3 nrm = texture(detail_normal, s.zy).rgb * w.x + texture(detail_normal, s.xz).rgb * w.y + texture(detail_normal, s.xy).rgb * w.z;
	float lum = dot(t, vec3(0.333));
	vec3 col = mix(paint * mix(0.55, 1.45, lum), paint * t * 2.0, photo_color);

	// World space, so neighbouring copies of a model don't stain alike.
	float side = 1.0 - smoothstep(0.35, 0.7, abs(wn.y));
	float run = wp.x + wp.z;
	float big = texture(noise, vec2(run, wp.y + wp.x * 0.7 - wp.z * 0.3) * 0.045).r;
	float fine = texture(noise, vec2(run, wp.y * 0.6 - wp.x + wp.z) * 0.21).r;
	col *= mix(1.0, mix(0.5, 1.2, smoothstep(0.25, 0.75, big * 0.65 + fine * 0.35)), stains);
	float streak = texture(noise, vec2(run * 0.42, wp.y * 0.018)).r * 0.6 + texture(noise, vec2(run * 1.3, wp.y * 0.03 + 0.4)).r * 0.4;
	streak = smoothstep(0.47, 0.72, streak) * side;
	col = mix(col, col * vec3(0.34, 0.34, 0.35), streak * streaks);

	float d = (1.0 - smoothstep(0.0, max(soot_height, 0.001), wp.y + (fine - 0.5) * 1.2)) * side * step(0.01, soot_height);
	col = mix(col, soot * mix(0.7, 1.4, lum), d * 0.75);
	// Rain: tops and paving turn dark and slick, walls shine where water runs.
	float slick = wetness * max(1.0 - side, max(streak, 0.35) * 0.7);
	ALBEDO = col * mix(1.0, 0.62, slick);
	ROUGHNESS = mix(mix(roughness, roughness * 0.75, max(d, streak * streaks)), 0.16 + fine * 0.2, slick);
	SPECULAR = mix(0.5, 0.85, slick);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.0;
}
