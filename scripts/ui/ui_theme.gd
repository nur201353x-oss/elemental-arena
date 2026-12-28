class_name UiTheme
extends RefCounted
## One style for every screen (Book 2 part 28): rounded dark blue panels, cream text,
## element colour accents, the same font (Varela Round, OFL).

const BG := Color("#0E1729")
const PANEL := Color("#16233F")
const PANEL_2 := Color("#1E3054")
const PANEL_HOVER := Color("#2A4470")
const PANEL_PRESS := Color("#3A5D96")
const CREAM := Color("#FFF4DC")
const MUTED := Color("#AFC0DD")
const ACCENT := Color("#6FE3FF")
const GOLD := Color("#FFE07A")
const DANGER := Color("#E0554A")
const OK := Color("#7BD98A")

static var _font: Font = null
static var _theme: Theme = null


static func font() -> Font:
    if _font == null:
        var f = load("res://assets/fonts/VarelaRound-Regular.ttf")
        # Validate the font can actually draw letters (has_char(65) == 'A').
        # An empty exported FontFile is still a Font but draws no glyphs.
        if f is Font and (f as Font).has_char(65):
            _font = f
        else:
            _font = ThemeDB.fallback_font
    return _font


static func panel_style(bg: Color = PANEL, radius: int = 18, border: Color = Color(1, 1, 1, 0.09)) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.set_corner_radius_all(radius)
    sb.set_border_width_all(2)
    sb.border_color = border
    sb.content_margin_left = 22
    sb.content_margin_right = 22
    sb.content_margin_top = 16
    sb.content_margin_bottom = 16
    sb.shadow_color = Color(0, 0, 0, 0.35)
    sb.shadow_size = 10
    return sb


static func btn_style(bg: Color, border: Color = Color(1, 1, 1, 0.1)) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.set_corner_radius_all(14)
    sb.set_border_width_all(2)
    sb.border_color = border
    sb.content_margin_left = 44
    sb.content_margin_right = 44
    sb.content_margin_top = 10
    sb.content_margin_bottom = 10
    return sb


static func make_theme() -> Theme:
    if _theme != null:
        return _theme
    var t := Theme.new()
    t.default_font = font()
    t.default_font_size = 20
    t.set_color("font_color", "Label", CREAM)
    t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
    t.set_constant("shadow_offset_x", "Label", 1)
    t.set_constant("shadow_offset_y", "Label", 2)
    # Buttons
    for cls in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
        t.set_color("font_color", cls, CREAM)
        t.set_color("font_hover_color", cls, Color.WHITE)
        t.set_color("font_pressed_color", cls, GOLD)
        t.set_color("font_focus_color", cls, CREAM)
        t.set_color("font_disabled_color", cls, Color(MUTED.r, MUTED.g, MUTED.b, 0.45))
        t.set_font_size("font_size", cls, 21)
    for cls in ["Button", "OptionButton"]:
        t.set_stylebox("normal", cls, btn_style(PANEL_2))
        t.set_stylebox("hover", cls, btn_style(PANEL_HOVER, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.45)))
        t.set_stylebox("pressed", cls, btn_style(PANEL_PRESS, ACCENT))
        t.set_stylebox("disabled", cls, btn_style(Color("#1A2740"), Color(1, 1, 1, 0.04)))
        t.set_stylebox("focus", cls, btn_style(Color(0, 0, 0, 0), ACCENT))
    # Panels
    t.set_stylebox("panel", "PanelContainer", panel_style())
    t.set_stylebox("panel", "Panel", panel_style())
    t.set_stylebox("panel", "PopupMenu", panel_style(PANEL_2, 12))
    t.set_color("font_color", "PopupMenu", CREAM)
    t.set_color("font_hover_color", "PopupMenu", GOLD)
    t.set_font_size("font_size", "PopupMenu", 20)
    # Text input
    t.set_stylebox("normal", "LineEdit", btn_style(Color("#0F1A30")))
    t.set_stylebox("focus", "LineEdit", btn_style(Color("#0F1A30"), ACCENT))
    t.set_color("font_color", "LineEdit", CREAM)
    t.set_color("font_placeholder_color", "LineEdit", MUTED)
    # Sliders
    var slider_bg := StyleBoxFlat.new()
    slider_bg.bg_color = Color("#0F1A30")
    slider_bg.set_corner_radius_all(5)
    slider_bg.content_margin_top = 5
    slider_bg.content_margin_bottom = 5
    var slider_fill := StyleBoxFlat.new()
    slider_fill.bg_color = ACCENT
    slider_fill.set_corner_radius_all(5)
    slider_fill.content_margin_top = 5
    slider_fill.content_margin_bottom = 5
    t.set_stylebox("slider", "HSlider", slider_bg)
    t.set_stylebox("grabber_area", "HSlider", slider_fill)
    t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
    t.set_constant("separation", "VBoxContainer", 12)
    t.set_constant("separation", "HBoxContainer", 12)
    _theme = t
    return t


static func title_label(text: String, size: int = 56, color: Color = GOLD) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_outline_color", Color("#0A1226"))
    l.add_theme_constant_override("outline_size", maxi(4, size / 7))
    return l


static func label(text: String, size: int = 20, color: Color = CREAM) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l


static func button(text: String, node_name: String, min_size: Vector2 = Vector2(360, 56), size: int = 23) -> Button:
    var b := Button.new()
    b.text = text
    b.name = node_name
    b.custom_minimum_size = min_size
    b.add_theme_font_size_override("font_size", size)
    b.focus_mode = Control.FOCUS_NONE
    return b
