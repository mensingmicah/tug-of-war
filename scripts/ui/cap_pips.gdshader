// Camera-facing row of cap pips over a production building (D-010, D-031): one slanted segment
// per cap slot, solid for each ready unit, dark for empty slots, and the next empty slot filling
// left to right as its unit trains. Unshaded so both sides' caps read from the tactical camera.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform int cap = 5;
uniform int filled = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Full size from the command view, smaller up close so it doesn't cover the fight.
	VERTEX *= clamp(length(MODELVIEW_MATRIX[3].xyz) / 42.0, 0.42, 1.0);
}

void fragment() {
	// The quad is cap cells wide and one cell tall, so each cell is square.
	float fx = UV.x * float(cap);
	int i = int(floor(fx));
	vec2 local = vec2(fract(fx), UV.y) - 0.5;
	// Slanted bar segments, like a magazine gauge.
	float sx = abs(local.x + local.y * 0.5);
	float sy = abs(local.y);
	if (sx > 0.43 || sy > 0.24) {
		discard;
	}
	vec3 c;
	if (sx > 0.36 || sy > 0.17) {
		c = vec3(0.02); // dark outline on every segment
	} else if (i < filled) {
		c = color.rgb * 1.15;
	} else if (i == filled && (local.x + local.y * 0.5 + 0.36) / 0.72 < progress) {
		c = color.rgb * 0.5; // training fill, left to right
	} else {
		c = vec3(0.09);
	}
	ALBEDO = c;
}
