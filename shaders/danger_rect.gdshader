shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Flat ground marker for line danger areas (dashes, shard lines, boss fan shots).
// The fill grows along the length (V) with progress.

instance uniform vec4 tint = vec4(1.0, 0.22, 0.16, 1.0);
instance uniform float progress = 0.0;

void fragment() {
	float edge_x = max(step(UV.x, 0.045) + step(0.955, UV.x), 0.0);
	float head = step(UV.y, clamp(progress, 0.0, 1.0));
	float front = smoothstep(0.86, 0.95, UV.y / max(clamp(progress, 0.0, 1.0), 0.02)) * head;
	float border = clamp(edge_x + front, 0.0, 1.0);
	float lead = step(abs(UV.y - clamp(progress, 0.0, 1.0)), 0.04);
	float a = max(border * 0.9, max(head * 0.38, lead * 0.9));
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
