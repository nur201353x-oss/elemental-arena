shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
// Shared cel-shading material. One ShaderMaterial per element (base_color differs).
// Per-instance hit flash: mesh.set_instance_shader_parameter("flash", 1.0)

uniform vec4 base_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float shade_floor = 0.38;
instance uniform float flash = 0.0;

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	EMISSION = vec3(1.0) * clamp(flash, 0.0, 1.0) * 0.9;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Two hard bands: dark side and lit side.
	float band = mix(shade_floor, 1.0, step(0.08, ndl));
	band = mix(band, 1.25, step(0.58, ndl));
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION * 0.4;
}
