shader_type spatial;
// Falling rain (visual only, browser-safe): each instance is one streak. The vertex shader drops it
// and wraps it round the camera, so a few thousand streaks cover the whole map with no simulation.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec3 color : source_color = vec3(0.62, 0.68, 0.72);
uniform float alpha = 0.16;
// Half the box the streaks fill round the camera.
uniform vec3 reach = vec3(22.0, 11.0, 22.0);
uniform float speed = 17.0;
uniform float streak = 0.75;
uniform float width = 0.014;
uniform vec3 slant = vec3(0.13, -1.0, 0.04);

varying float fade;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 fall = normalize(slant);
	vec3 box = reach * 2.0;
	vec3 at = seed * box + fall * TIME * speed * mix(0.8, 1.2, INSTANCE_CUSTOM.w);
	// Centred ahead of the camera, where it is looking.
	vec3 middle = CAMERA_POSITION_WORLD + CAMERA_DIRECTION_WORLD * reach.z * 0.75;
	at = middle + mod(at - middle + reach, box) - reach;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float away = length(to_eye);
	vec3 side = normalize(cross(fall, to_eye)) * max(width, away * 0.0007);
	VERTEX = at + side * VERTEX.x + fall * VERTEX.y * streak;
	fade = smoothstep(1.5, 5.0, away) * (1.0 - smoothstep(reach.z * 1.1, reach.z * 1.9, away)) * step(0.0, at.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = color * fade * alpha * (1.0 - abs(UV.y * 2.0 - 1.0));
}
