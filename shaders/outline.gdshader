shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Inverted-hull outline for the hero, enemies and big props (dark line, about 2 px).

uniform vec4 outline_color : source_color = vec4(0.09, 0.12, 0.24, 1.0);
uniform float thickness : hint_range(0.0, 0.2) = 0.02;

void vertex() {
    VERTEX += normalize(NORMAL) * thickness;
}

void fragment() {
    ALBEDO = outline_color.rgb;
}
