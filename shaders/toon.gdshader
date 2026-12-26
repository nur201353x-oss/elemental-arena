shader_type spatial;
render_mode cull_back, specular_disabled;
// Two-tone anime cel shader (Book 1 part 3, laurentvv lighting skills):
// sharp lit/shadow edge, cool shadow tint, soft rim on the shadow side, optional flash.

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.62, 0.74, 0.95, 1.0);
uniform vec4 rim_color : source_color = vec4(0.62, 0.82, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
uniform float vertex_color_mix : hint_range(0.0, 1.0) = 0.0;
uniform float ground_pattern : hint_range(0.0, 1.0) = 0.0;
uniform float edge_soft : hint_range(0.001, 0.5) = 0.06;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float light_gain : hint_range(0.0, 2.0) = 0.85;

varying vec3 v_col;
varying vec3 v_world;

void vertex() {
    v_col = COLOR.rgb;
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 c = mix(base_color.rgb, base_color.rgb * v_col, vertex_color_mix);
    if (ground_pattern > 0.0) {
        // soft mid-frequency meadow patches (low contrast so the horizon does not band)
        float p = sin(v_world.x * 0.23) * sin(v_world.z * 0.21);
        float q = sin(v_world.x * 0.41 + v_world.z * 0.37);
        c *= mix(1.0, 0.95 + 0.05 * p + 0.03 * q, ground_pattern);
    }
    ALBEDO = c;
    EMISSION = vec3(1.0, 1.0, 1.0) * flash;
}

void light() {
    float ndl = dot(NORMAL, LIGHT);
    float lit = smoothstep(-edge_soft, edge_soft, ndl);
    vec3 shadow = ALBEDO * shade_tint.rgb * 0.35;
    DIFFUSE_LIGHT += mix(shadow, ALBEDO, lit) * LIGHT_COLOR * ATTENUATION * light_gain;
    float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
    DIFFUSE_LIGHT += rim_color.rgb * fres * rim_strength * (1.0 - lit) * LIGHT_COLOR * ATTENUATION * light_gain;
}
