shader_type spatial;
render_mode cull_disabled;
// Trees and grass (visual only): tinted by the MultiMesh instance color, a slow wind sway that
// grows with height, a little light through the leaves, and darker toward the ground.

uniform vec3 base_color : source_color = vec3(0.08, 0.12, 0.07);
uniform bool is_grass = false;
uniform float sway = 0.06;

varying float height;
varying vec3 tint;

void vertex() {
	height = VERTEX.y;
	tint = COLOR.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = wp.x * 0.13 + wp.z * 0.09;
	float amount = is_grass ? VERTEX.y * 0.25 : VERTEX.y * VERTEX.y * 0.0025;
	VERTEX.x += sin(TIME * 1.3 + phase) * amount * sway * 10.0;
	VERTEX.z += cos(TIME * 1.1 + phase * 1.3) * amount * sway * 6.0;
}

void fragment() {
	float shade = is_grass ? mix(0.45, 1.15, clamp(height / 0.6, 0.0, 1.0)) : mix(0.55, 1.1, clamp(height / 9.0, 0.0, 1.0));
	ALBEDO = base_color * tint * shade;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.25, 0.3, 0.12) * tint;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
