shader_type canvas_item;
// One cheap screen pass for Compatibility (Book 1 part 3 scene grade):
// brightness, saturation, contrast, light vignette, fine grain. No other post-processing.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float brightness : hint_range(0.5, 1.6) = 1.0;
uniform float saturation : hint_range(0.5, 2.0) = 1.06;
uniform float contrast : hint_range(0.8, 1.4) = 1.03;
uniform float vignette : hint_range(0.0, 0.6) = 0.14;
uniform float grain : hint_range(0.0, 0.1) = 0.02;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    vec3 col = texture(screen_tex, SCREEN_UV).rgb * brightness;
    float l = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(vec3(l), col, saturation);
    col = (col - 0.5) * contrast + 0.5;
    vec2 uv = SCREEN_UV - 0.5;
    float v = smoothstep(0.28, 0.85, length(uv));
    col *= 1.0 - vignette * v;
    col += (hash(floor(SCREEN_UV * vec2(960.0, 540.0)) + floor(TIME * 24.0)) - 0.5) * grain;
    COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
