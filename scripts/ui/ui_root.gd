class_name UiRoot
extends Node
## Owns every screen: the one post pass (vignette + grain + brightness), the HUD, the menus.
## Screen states: title, hud, pause, map, settings, info, credits.

var game: Node = null
var post_layer: CanvasLayer
var post_rect: ColorRect
var post_mat: ShaderMaterial
var hud_layer: CanvasLayer
var hud: Hud
var menu_layer: CanvasLayer
var main_menu: MainMenu
var pause_menu: PauseMenu
var settings_menu: SettingsMenu
var full_map: FullMap
var info_panel: InfoPanel
var screen: String = "title"
var _settings_from: String = "title"
var _map_from: String = "hud"
var _info_from: String = "hud"
var _credits_from: String = "title"


func setup(g: Node) -> void:
    game = g
    process_mode = Node.PROCESS_MODE_ALWAYS
    post_layer = CanvasLayer.new()
    post_layer.name = "PostLayer"
    post_layer.layer = 5
    add_child(post_layer)
    post_rect = ColorRect.new()
    post_rect.name = "PostPass"
    post_rect.color = Color.WHITE
    post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    post_mat = ShaderMaterial.new()
    post_mat.shader = preload("res://shaders/post.gdshader")
    post_rect.material = post_mat
    post_layer.add_child(post_rect)
    post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud_layer = CanvasLayer.new()
    hud_layer.name = "HudLayer"
    hud_layer.layer = 10
    add_child(hud_layer)
    hud = Hud.new()
    hud.name = "Hud"
    hud.process_mode = Node.PROCESS_MODE_ALWAYS
    hud_layer.add_child(hud)
    hud.visible = false
    hud.set_active(false)
    menu_layer = CanvasLayer.new()
    menu_layer.name = "MenuLayer"
    menu_layer.layer = 20
    add_child(menu_layer)
    main_menu = MainMenu.new()
    main_menu.name = "MainMenu"
    menu_layer.add_child(main_menu)
    pause_menu = PauseMenu.new()
    pause_menu.name = "PauseMenu"
    menu_layer.add_child(pause_menu)
    settings_menu = SettingsMenu.new()
    settings_menu.name = "SettingsMenu"
    menu_layer.add_child(settings_menu)
    full_map = FullMap.new()
    full_map.name = "FullMap"
    menu_layer.add_child(full_map)
    info_panel = InfoPanel.new()
    info_panel.name = "InfoPanel"
    menu_layer.add_child(info_panel)
    # wiring
    main_menu.action.connect(_on_main_action)
    pause_menu.action.connect(_on_pause_action)
    settings_menu.closed.connect(_on_settings_closed)
    full_map.closed.connect(_on_map_closed)
    info_panel.closed.connect(_on_info_closed)
    hud.minimap_tapped.connect(open_map)
    hud.pause_pressed.connect(_on_hud_pause)
    hud.quality_pressed.connect(func(): Settings.cycle_quality())
    hud.fps_pressed.connect(func(): Settings.set_value("graphics/fps_counter", not bool(Settings.get_value("graphics/fps_counter"))))
    hud.camera_drag.connect(func(rel: Vector2):
        if game != null and game.has_method("on_camera_drag"):
            game.on_camera_drag(rel)
    )
    Settings.changed.connect(_on_setting_changed)
    apply_post()


func _on_setting_changed(key: String) -> void:
    if key == "graphics/brightness":
        apply_post()


func apply_post() -> void:
    var b := float(Settings.get_value("graphics/brightness"))
    post_mat.set_shader_parameter("brightness", b)
    var pal: Dictionary = World.PALETTES["town"]
    if game != null and game.has_method("current_palette"):
        pal = game.current_palette()
    # saturation/contrast follow the zone grade; keep them light so the toon colours stay clean
    post_mat.set_shader_parameter("saturation", 1.06)
    post_mat.set_shader_parameter("contrast", 1.03)
    post_mat.set_shader_parameter("vignette", 0.14)
    post_mat.set_shader_parameter("grain", 0.02)


func _hide_menus() -> void:
    main_menu.visible = false
    pause_menu.visible = false
    settings_menu.visible = false
    full_map.visible = false
    info_panel.visible = false


func show_title() -> void:
    _hide_menus()
    screen = "title"
    main_menu.refresh()
    main_menu.visible = true
    hud.visible = false
    hud.set_active(false)


func show_hud() -> void:
    _hide_menus()
    screen = "hud"
    hud.visible = true
    hud.set_active(true)


func open_pause() -> void:
    if screen != "hud":
        return
    screen = "pause"
    pause_menu.open()
    hud.set_active(false)


func open_map() -> void:
    if screen == "map" or screen == "settings" or screen == "info":
        return
    _map_from = screen
    if screen == "pause":
        pause_menu.visible = false
    if screen == "title":
        main_menu.visible = false
    _hide_menus()
    screen = "map"
    hud.set_active(false)
    full_map.open()


func open_settings(tab: int = 0) -> void:
    if settings_menu.visible:
        return
    _settings_from = screen
    _hide_menus()
    screen = "settings"
    hud.set_active(false)
    settings_menu.open(tab)


func open_info(kind: String) -> void:
    if info_panel.visible:
        return
    _info_from = screen
    _hide_menus()
    screen = "info"
    hud.set_active(false)
    info_panel.open(kind)


func open_credits() -> void:
    _credits_from = screen
    _info_from = screen
    _hide_menus()
    screen = "credits"
    info_panel.open("credits")


func _on_main_action(action: String) -> void:
    match action:
        "new":
            if game != null:
                game.start_new_adventure()
        "continue":
            if game != null:
                game.continue_game()
        "settings":
            open_settings(0)
        "credits":
            open_credits()
        "quit":
            if game != null:
                game.quit_game()


func _on_pause_action(action: String) -> void:
    match action:
        "resume":
            if game != null:
                game.resume_game()
        "map":
            open_map()
        "quests":
            open_info("quests")
        "character":
            open_info("character")
        "inventory":
            open_info("inventory")
        "settings":
            open_settings(0)
        "main_menu":
            if game != null:
                game.return_to_title()
        "quit":
            if game != null:
                game.quit_game()


func _on_settings_closed() -> void:
    if _settings_from == "pause":
        screen = "pause"
        pause_menu.visible = true
    elif _settings_from == "hud":
        show_hud()
    else:
        show_title()


func _on_map_closed() -> void:
    if _map_from == "pause":
        screen = "pause"
        pause_menu.visible = true
    elif _map_from == "title":
        show_title()
    else:
        show_hud()


func _on_info_closed() -> void:
    if _info_from == "pause":
        screen = "pause"
        pause_menu.visible = true
    elif _info_from == "title":
        if screen == "credits":
            screen = "title"
        show_title()
    else:
        show_hud()


func _on_hud_pause() -> void:
    if game != null and screen == "hud":
        game.pause_game()
