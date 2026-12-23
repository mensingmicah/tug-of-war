// Camera-facing health bar for world-space readouts (D-031). One quad: a dark frame, a dark
// back and a fill from the left. Unshaded so it reads the same under any lighting or fog.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 fill_color : source_color = vec4(1.0);
uniform vec4 back_color : source_color = vec4(0.06, 0.06, 0.07, 1.0);
// World size of the quad, so the frame is the same thickness on every bar.
uniform vec2 size = vec2(2.0, 0.25);
uniform float frame = 0.07;

void vertex() {
	// Billboard that keeps the node's scale.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Full size from the command view, smaller up close so it doesn't cover the fight.
	VERTEX *= clamp(length(MODELVIEW_MATRIX[3].xyz) / 42.0, 0.42, 1.0);
}

void fragment() {
	vec2 p = UV * size;
	bool edge = p.x < frame || p.y < frame || p.x > size.x - frame || p.y > size.y - frame;
	float inner = (p.x - frame) / max(size.x - 2.0 * frame, 0.001);
	vec3 c = back_color.rgb;
	if (edge) {
		c = vec3(0.02);
	} else if (inner <= fill) {
		c = fill_color.rgb;
	}
	ALBEDO = c;
}
