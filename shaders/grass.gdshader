shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Grass wind (laurentvv godot-vegetation-shaders): roots stay planted, tips bend.
// Vertex colour: R = bend weight (0 root, 1 tip), G = per-blade variation.

uniform vec4 base_color : source_color = vec4(0.17, 0.36, 0.16, 1.0);
uniform vec4 tip_color : source_color = vec4(0.36, 0.62, 0.26, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.62, 0.74, 0.95, 1.0);
uniform float wind_strength : hint_range(0.0, 1.0) = 0.22;
uniform float wind_speed : hint_range(0.0, 6.0) = 1.6;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float light_gain : hint_range(0.0, 2.0) = 0.62;

varying float v_weight;

void vertex() {
    float w = COLOR.r;
    v_weight = w;
    vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float gust = sin(wp.x * 0.35 + TIME * wind_speed) * 0.5 + sin(wp.z * 0.52 + TIME * wind_speed * 1.7) * 0.5;
    float bend = wind_strength * w * w * (0.65 + 0.35 * gust);
    VERTEX.x += wind_dir.x * bend;
    VERTEX.z += wind_dir.y * bend;
    VERTEX.y -= abs(bend) * 0.18;
    vec3 col = mix(base_color.rgb, tip_color.rgb, w) * (0.86 + 0.28 * COLOR.g);
    COLOR = vec4(col, 1.0);
}

void fragment() {
    ALBEDO = COLOR.rgb;
}

void light() {
    float ndl = dot(NORMAL, LIGHT);
    float lit = smoothstep(-0.1, 0.25, ndl);
    vec3 shadow = ALBEDO * shade_tint.rgb * 0.5;
    DIFFUSE_LIGHT += mix(shadow, ALBEDO, lit) * LIGHT_COLOR * ATTENUATION * light_gain;
}
