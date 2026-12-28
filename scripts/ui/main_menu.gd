class_name MainMenu
extends Control
## Main menu (Book 2 part 28): title over the live world,
## buttons New Adventure, Continue, Settings, Credits, Quit.

signal action(name: String)

var btn_new: Button
var btn_continue: Button
var btn_settings: Button
var btn_credits: Button
var btn_quit: Button


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    theme = UiTheme.make_theme()
    # soft dark gradient veil on the left so the title reads over the live world
    var grad := Gradient.new()
    grad.set_color(0, Color(0.04, 0.07, 0.15, 0.72))
    grad.set_color(1, Color(0.04, 0.07, 0.15, 0.0))
    grad.add_point(0.62, Color(0.04, 0.07, 0.15, 0.62))
    var gtex := GradientTexture2D.new()
    gtex.gradient = grad
    gtex.width = 256
    gtex.height = 4
    gtex.fill_from = Vector2(0, 0)
    gtex.fill_to = Vector2(1, 0)
    var veil := TextureRect.new()
    veil.name = "Veil"
    veil.texture = gtex
    veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    veil.stretch_mode = TextureRect.STRETCH_SCALE
    veil.anchor_left = 0.0
    veil.anchor_right = 0.0
    veil.anchor_top = 0.0
    veil.anchor_bottom = 1.0
    veil.offset_right = 360
    veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(veil)
    var box := VBoxContainer.new()
    box.name = "MenuBox"
    box.anchor_left = 0.0
    box.anchor_right = 0.0
    box.anchor_top = 0.0
    box.anchor_bottom = 0.0
    box.offset_left = 16
    box.offset_right = 16 + 328
    box.offset_top = 40
    box.offset_bottom = 40 + 560
    box.add_theme_constant_override("separation", 8)
    add_child(box)
    # Twin-star logo as TextureRect (replaces old "Aeloria:" / "Fourfold Tides" text block)
    var logo := TextureRect.new()
    logo.name = "Logo"
    logo.texture = load("res://assets/twin_star_logo.png")
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.custom_minimum_size = Vector2(280, 280)
    logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    box.add_child(logo)
    var sub := UiTheme.label("A world of four tides", 14, UiTheme.MUTED)
    box.add_child(sub)
    var sp := Control.new()
    sp.custom_minimum_size = Vector2(0, 12)
    box.add_child(sp)
    btn_new = UiTheme.button("New Adventure", "BtnNew", Vector2(300, 44), 18)
    btn_new.pressed.connect(func(): action.emit("new"))
    box.add_child(btn_new)
    btn_continue = UiTheme.button("Continue", "BtnContinue", Vector2(300, 44), 18)
    btn_continue.pressed.connect(func(): action.emit("continue"))
    box.add_child(btn_continue)
    btn_settings = UiTheme.button("Settings", "BtnSettings", Vector2(300, 44), 18)
    btn_settings.pressed.connect(func(): action.emit("settings"))
    box.add_child(btn_settings)
    btn_credits = UiTheme.button("Credits", "BtnCredits", Vector2(300, 44), 18)
    btn_credits.pressed.connect(func(): action.emit("credits"))
    box.add_child(btn_credits)
    btn_quit = UiTheme.button("Quit", "BtnQuit", Vector2(300, 44), 18)
    btn_quit.pressed.connect(func(): action.emit("quit"))
    box.add_child(btn_quit)
    var ver := UiTheme.label("v%s M1  ·  Solmere  ·  Godot 4.8" % GameState.VERSION, 12, Color(1, 1, 1, 0.6))
    ver.anchor_left = 0.0
    ver.anchor_top = 1.0
    ver.anchor_bottom = 1.0
    ver.offset_left = 16
    ver.offset_top = -24
    add_child(ver)


func refresh() -> void:
    btn_continue.disabled = not Save.has_save()
    btn_continue.text = "Continue" if Save.has_save() else "Continue (no save yet)"
