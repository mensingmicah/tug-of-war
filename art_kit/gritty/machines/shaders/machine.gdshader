shader_type spatial;
// Worn machine surfaces (visual only, Compatibility-safe). One material draws a whole machine part:
// vertex color red picks the surface (paint, steel, rubber...), green varies its tone, and a baked mask
// gives ambient occlusion (r), worn edges (g) and crevices (b). A packed grunge scan breaks up the
// paint: rust patches (r), scratches (g), rain streaks (b). Dust settles on top and near the ground.
// `clean` machines (the Called's) skip the wear and dust. The global `wetness` (0 dry, 1 raining) turns
// dust to mud, darkens and glosses the paint, and runs water down upright faces.

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grunge : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grunge_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color = vec3(0.46, 0.4, 0.29);
uniform vec3 side_paint : source_color = vec3(0.36, 0.3, 0.2);
uniform vec3 mark : source_color = vec3(0.75, 0.42, 0.1);
uniform vec3 cloth : source_color = vec3(0.42, 0.36, 0.26);
uniform vec3 dust : source_color = vec3(0.56, 0.47, 0.35);
uniform vec3 rust : source_color = vec3(0.36, 0.2, 0.11);
uniform vec3 vent_color : source_color = vec3(1.0, 0.33, 0.07);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.9, 0.72);
global uniform float wetness;
uniform vec3 strip_color : source_color = vec3(1.0, 0.45, 0.08);
uniform float strip_glow = 0.0;
uniform float clean : hint_range(0.0, 1.0) = 0.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.6;
uniform float lamp_glow = 0.0;
uniform float vent_glow = 0.0;
// 0 = fresh from the depot, 1 = decades in the desert.
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float grunge_scale = 0.4;
uniform float dust_height = 1.1;
uniform float dust_top = 0.5;

varying vec3 op;
varying vec3 on;
varying vec3 wp;
varying vec3 wn;
varying flat float id;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	id = COLOR.r * 16.0;
}

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, vec2(p.z, -p.y)).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, vec2(p.x, -p.y)).rgb * w.z;
}

void fragment() {
	vec3 m = texture(mask, UV).rgb;
	vec3 w = pow(abs(on), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 g = tri(grunge, op * grunge_scale + 0.37, w);
	float scratch = g.g;
	float patches = g.r * 0.65 + texture(grunge, op.xz * 0.13 + op.y * 0.09).r * 0.35;
	float tone = COLOR.g;
	int k = int(id + 0.5);

	vec3 col = paint;
	float rough = gloss;
	float metal = 0.0;
	float wears = 1.0;
	float glow = 0.0;
	vec3 glow_col = lamp_color;
	if (k == 1) { col = side_paint; }
	else if (k == 2) { col = vec3(0.16, 0.15, 0.135); rough = 0.55; metal = 0.45; wears = 0.55; }
	else if (k == 3) { col = vec3(0.03, 0.028, 0.026); rough = 0.9; wears = 0.0; }
	else if (k == 4) { col = vec3(0.012, 0.018, 0.02); rough = 0.08; metal = 0.3; wears = 0.0; }
	else if (k == 5) { col = vec3(0.55, 0.53, 0.47); rough = 0.2; wears = 0.0; glow = lamp_glow; }
	else if (k == 6) { col = mark; rough = 0.8; }
	else if (k == 7) { col = vec3(0.05, 0.04, 0.035); rough = 0.8; wears = 0.0; glow = vent_glow; glow_col = vent_color; }
	else if (k == 8) { col = cloth; rough = 0.95; wears = 0.0; }
	else if (k == 9) { col = rust * 1.1; rough = 0.85; metal = 0.2; wears = 0.35; }

	else if (k == 10) { col = vec3(0.3, 0.235, 0.15); rough = 0.97; wears = 0.0; }

	else if (k == 11) { col = strip_color * 0.25; rough = 0.2; wears = 0.0; glow = strip_glow; glow_col = strip_color; }
	else if (k == 12) { col = vec3(0.7, 0.69, 0.66); rough = 0.6; wears *= 0.6; }
	float worn = 1.0 - clean;
	wears *= worn;

	// Each plate faded a little differently, scuffed, and bleached or stained in patches.
	col *= mix(vec3(1.0), vec3(mix(0.82, 1.12, tone) * mix(0.8, 1.14, scratch) * mix(0.84, 1.08, g.r)), mix(1.0, 0.3, clean));
	// Rain streaks of rust and soot down upright faces.
	float upright = 1.0 - smoothstep(0.4, 0.85, abs(on.y));
	float run = smoothstep(0.3, 0.04, g.b) * upright * wears * mix(0.3, 0.8, wear);
	col = mix(col, rust * 0.55, run);
	// Rust breaking through the paint in patches.
	float rot = smoothstep(wear * 0.55, wear * 0.55 - 0.1, patches + (scratch - 0.5) * 0.25) * wears;
	col = mix(col, rust * mix(0.5, 1.25, scratch), rot * 0.9);
	float crevice = 1.0 - smoothstep(0.3, 0.9, m.b);
	col = mix(col, mix(rust * 0.4, vec3(0.02), clean), crevice * max(wears, 0.4) * 0.7);
	// Paint worn off the edges: rust-stained primer, then bare metal.
	float edge = m.g * wears;
	float broken = edge + (0.5 - g.r) * 0.35 + (0.5 - scratch) * 0.25;
	float halo = smoothstep(0.42 - wear * 0.2, 0.55 - wear * 0.2, broken) * step(0.04, edge);
	float bare = smoothstep(0.6, 0.72, broken);
	col = mix(col, rust * 0.6, halo * 0.8);
	col = mix(col, vec3(0.42, 0.4, 0.37), bare * 0.8);
	metal = mix(metal, 0.7, bare);
	rough = mix(rough, 0.4, bare);
	rough = mix(rough, 0.92, max(max(run, rot), crevice) * 0.8);
	rough *= mix(1.0, mix(1.12, 0.85, scratch), mix(1.0, 0.35, clean));
	// Dust: on top where nothing brushes it off, and thick near the ground.
	float up = smoothstep(0.5, 0.95, normalize(wn).y);
	float settled = up * dust_top * mix(0.35, 1.0, patches) * (1.0 - bare * 0.7);
	float splash = 1.0 - smoothstep(0.0, dust_height, wp.y + (g.r - 0.5) * 0.7);
	float d = clamp(max(settled, splash * 0.7), 0.0, 1.0);
	d *= (k == 4 || k == 5 || k == 11) ? 0.3 : 1.0;
	d *= mix(1.0, 0.35, clean) * mix(1.0, 0.45, wetness);
	d *= 1.0 - clamp(glow, 0.0, 1.0);
	col = mix(col, dust * mix(0.75, 1.08, scratch) * mix(1.0, 0.4, wetness), d);
	rough = mix(rough, 0.96, d);
	metal *= 1.0 - d;

	// Charcoal is painted for the dark, wet city; in dry sunlight it needs to be darker to read as charcoal.
	if (k <= 1) { col *= mix(1.0, mix(0.42, 1.0, max(wetness, smoothstep(0.3, 0.6, paint.r))), clean); }
	// Rain: a film that pools on top, beads in the scratches and runs down the sides in streaks.
	float runs = smoothstep(0.35, 0.75, texture(grunge, vec2((op.x + op.z) * 1.3, op.y * 0.12 - TIME * 0.05)).g);
	float film = wetness * mix(mix(mix(0.45, 0.8, clean), 1.0, runs), mix(0.75, 1.0, g.r), up);
	film *= (k == 3 || k == 8 || k == 10) ? 0.55 : ((k == 2) ? 0.4 : 1.0);
	film *= 1.0 - bare * 0.6;
	col *= mix(1.0, mix(0.8, 0.55, rough), film);
	rough = mix(rough, 0.13, film * 0.85);

	ALBEDO = col * mix(0.5, 1.0, m.r);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	AO = m.r;
	EMISSION = glow_col * glow * ((k == 7) ? mix(0.4, 1.2, scratch) : 1.0);
	SPECULAR = mix(0.5, 0.65, film);
	NORMAL_MAP = tri(grunge_normal, op * grunge_scale + 0.37, w);
	NORMAL_MAP_DEPTH = (k == 4 || k == 5 || k == 11) ? 0.0 : 0.6 * mix(1.0, 0.25, clean) * (1.0 - 0.6 * film);
}
