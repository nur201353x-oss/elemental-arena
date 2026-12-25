shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Flat ground marker for circular danger areas (boss slams, comets, slime hops).
// progress 0 -> 1: a fill grows to the edge, so the player sees the time left.

instance uniform vec4 tint = vec4(1.0, 0.22, 0.16, 1.0);
instance uniform float progress = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float border = smoothstep(0.84, 0.9, r);
	float fill = step(r, clamp(progress, 0.0, 1.0) * 0.94);
	float a = max(border * 0.95, fill * 0.42);
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
