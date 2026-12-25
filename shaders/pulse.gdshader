shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
// Flat expanding ring used for skill, burst, reaction and death effects.
// ring = ring radius fraction (0..1), fade = opacity.

instance uniform vec4 tint = vec4(1.0, 0.6, 0.2, 1.0);
instance uniform float ring = 0.5;
instance uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = 0.2;
	float a = smoothstep(ring - w, ring, r) * (1.0 - smoothstep(ring, ring + 0.05, r));
	a *= fade * (1.0 - smoothstep(0.95, 1.0, r));
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
