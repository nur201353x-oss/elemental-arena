class_name PauseMenu
extends Control
## Pause menu (Book 2 part 28): Resume, Map, Quests, Character, Settings,
## Return to Main Menu, Quit. Game time stops while it is open.

signal action(name: String)

var btn_resume: Button
var _box: VBoxContainer


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    theme = UiTheme.make_theme()
    visible = false
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.11, 0.62)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(dim)
    var panel := PanelContainer.new()
    panel.name = "PausePanel"
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    add_child(panel)
    _box = VBoxContainer.new()
    _box.add_theme_constant_override("separation", 10)
    panel.add_child(_box)
    var title := UiTheme.title_label("Paused", 44)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _box.add_child(title)
    var zone := UiTheme.label("", 17, UiTheme.MUTED)
    zone.name = "PauseZone"
    zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _box.add_child(zone)
    var items := [["Resume", "resume", "BtnResume"], ["Map", "map", "BtnPauseMap"], ["Quests", "quests", "BtnQuests"], ["Character", "character", "BtnCharacter"], ["Inventory", "inventory", "BtnInventory"], ["Settings", "settings", "BtnPauseSettings"], ["Return to Main Menu", "main_menu", "BtnMainMenu"], ["Quit", "quit", "BtnPauseQuit"]]
    for it in items:
        var b := UiTheme.button(it[0], it[2], Vector2(400, 50), 22)
        var key: String = it[1]
        b.pressed.connect(func(): action.emit(key))
        _box.add_child(b)
        if it[1] == "resume":
            btn_resume = b


func open() -> void:
    var zl := find_child("PauseZone", true, false) as Label
    if zl != null:
        zl.text = "%s  ·  %s" % [GameState.zone_name(), GameState.quest_stage]
    visible = true
