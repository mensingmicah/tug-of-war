shader_type spatial;
// Backdrop towers (visual only): dark concrete faces with recessed window bands, a few windows
// lit cold white or sodium, fading into the fog. Object-space so each tower keeps its grid.

uniform float seed = 0.0;
uniform float lit_ratio = 0.12;
uniform vec3 concrete : source_color = vec3(0.27, 0.29, 0.31);
uniform vec3 glass : source_color = vec3(0.04, 0.05, 0.06);

varying vec3 obj_pos;
varying vec3 obj_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(obj_normal);
	vec2 uv = n.x > 0.5 ? obj_pos.zy : obj_pos.xy;
	if (n.y > 0.5) {
		ALBEDO = concrete * 0.7;
		ROUGHNESS = 0.9;
	} else {
		vec2 cell = vec2(2.2, 3.6);
		vec2 id = floor(uv / cell);
		vec2 f = fract(uv / cell);
		float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.3, f.y) * step(f.y, 0.78);
		// Every few floors a solid concrete band.
		float band = step(0.82, fract(id.y / 5.0));
		win *= 1.0 - band;
		float r = hash(id + vec2(n.x, 0.0));
		float lit = step(1.0 - lit_ratio, r) * win;
		vec3 lamp = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.75, 0.45), step(0.5, hash(id * 1.7)));
		ALBEDO = mix(concrete * (0.8 + 0.2 * hash(vec2(id.y, 3.0))), glass, win);
		ROUGHNESS = mix(0.9, 0.15, win);
		METALLIC = win * 0.3;
		EMISSION = lamp * lit * 2.2;
	}
}
