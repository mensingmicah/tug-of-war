// Camera-facing row of cap pips over a production building (D-010, D-031): one dot per cap
// slot, solid for each ready unit, hollow for empty slots, and the next empty slot filling from
// the bottom as its unit trains. Unshaded so both sides' caps read from the tactical camera.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform int cap = 5;
uniform int filled = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	// The quad is cap cells wide and one cell tall, so each cell is square.
	float fx = UV.x * float(cap);
	int i = int(floor(fx));
	vec2 local = vec2(fract(fx), UV.y) - 0.5;
	float r = length(local);
	if (r > 0.42) {
		discard;
	}
	vec3 c;
	if (r > 0.34) {
		c = vec3(0.02); // dark outline on every pip
	} else if (i < filled) {
		c = color.rgb;
	} else if (r > 0.26) {
		c = color.rgb * 0.55; // ring of an empty slot
	} else if (i == filled && (1.0 - UV.y) < progress) {
		c = color.rgb * 0.5; // training fill
	} else {
		c = vec3(0.07);
	}
	ALBEDO = c;
}
