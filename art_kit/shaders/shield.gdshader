// A shield dome: nearly clear in the middle, brighter toward its outline and its foot, with slow
// bands rising through it and a ripple where a shot was stopped. No screen or depth texture, so it
// looks the same in the browser renderer.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.65, 0.1, 1.0);
uniform vec3 hit_at = vec3(0.0);
uniform float hit_age = 10.0;

varying vec3 world;
varying float up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = VERTEX.y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float foot = 1.0 - smoothstep(0.0, 0.09, up);
	float bands = smoothstep(0.86, 1.0, sin(up * 34.0 - TIME * 1.2)) * 0.07;
	float wave = distance(world, hit_at) - hit_age * 9.0;
	float ripple = exp(-wave * wave * 1.6) * exp(-hit_age * 4.0);
	ALBEDO = mix(color.rgb, vec3(1.0), ripple * 0.6);
	ALPHA = clamp(0.07 + rim * 0.4 + foot * 0.5 + bands + ripple * 0.7, 0.0, 0.9);
}
