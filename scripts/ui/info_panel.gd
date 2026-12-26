class_name InfoPanel
extends Control
## One simple panel for Quests, Character, Inventory and Credits (Book 2 part 28 first pass).

signal closed()

var kind: String = "quests"
var _title: Label
var _body: RichTextLabel


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    theme = UiTheme.make_theme()
    visible = false
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.11, 0.7)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(dim)
    var panel := PanelContainer.new()
    panel.name = "InfoPanelBox"
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    panel.custom_minimum_size = Vector2(860, 560)
    add_child(panel)
    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 14)
    panel.add_child(root)
    var header := HBoxContainer.new()
    root.add_child(header)
    _title = UiTheme.title_label("", 40)
    _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(_title)
    var back := UiTheme.button("Back", "BtnInfoClose", Vector2(130, 46), 21)
    back.pressed.connect(close_panel)
    header.add_child(back)
    _body = RichTextLabel.new()
    _body.name = "InfoBody"
    _body.bbcode_enabled = true
    _body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _body.add_theme_font_override("normal_font", UiTheme.font())
    _body.add_theme_font_size_override("normal_font_size", 21)
    _body.add_theme_color_override("default_color", UiTheme.CREAM)
    _body.add_theme_font_size_override("bold_font_size", 22)
    root.add_child(_body)
    var hint := UiTheme.label("First pass for M1. Full quests, character and inventory arrive in M5.", 15, UiTheme.MUTED)
    root.add_child(hint)


func open(p_kind: String) -> void:
    kind = p_kind
    _title.text = {"quests": "Quests", "character": "Character", "inventory": "Inventory", "credits": "Credits"}.get(kind, kind.capitalize())
    _body.text = _content()
    visible = true
    Log.info("UI", "info panel opened: " + kind)


func close_panel() -> void:
    if not visible:
        return
    visible = false
    closed.emit()


func _content() -> String:
    var tables = preload("res://scripts/data/data_tables.gd")
    match kind:
        "quests":
            var out := "[b]Main quest[/b]\n%s\n[i]%s[/i]\n\n" % [str(tables.QUESTS["prologue"]["name"]), GameState.quest_text()]
            out += "[b]Quest list[/b]\n"
            for qid in tables.QUESTS.keys():
                out += "  · %s\n" % str(tables.QUESTS[qid]["name"])
            out += "\n[b]Daily tasks[/b] (3 per day, arrive in M5)\n"
            for t in tables.DAILY_TASKS:
                out += "  · %s\n" % str(t)
            return out
        "character":
            var out2 := "[b]%s[/b]\nLevel %d  ·  Lumen %d  ·  Weapon level %d\n\n" % [GameState.HERO_TITLE, GameState.level, GameState.lumen, GameState.weapon_level]
            out2 += "[b]Health[/b] %d / %d\n[b]Stamina[/b] %d / %d\n\n" % [int(GameState.hp), int(GameState.MAX_HP), int(GameState.stamina), int(GameState.MAX_STAMINA)]
            out2 += "[b]Elements[/b] (all unlocked from the start)\n"
            for e in Elements.IDS:
                out2 += "  ? %s\n" % Elements.name_of(e)
            return out2
        "inventory":
            return "[b]Lumen[/b] %d\n[b]Star Shards[/b] %d\n\nItems, dishes and key items arrive in M5." % [GameState.lumen, int(GameState.star_shards.get("total", 0))]
        _:
            var out3 := "[b]Aeloria: Fourfold Tides[/b]\nVersion %s (M1) · commit %s\n\n" % [GameState.VERSION, GameState.COMMIT]
            out3 += "A Freebuff game for Nur. Built with Godot 4.8, GLES3 Compatibility renderer.\n\n"
            out3 += "[b]Font[/b] Varela Round (SIL Open Font License)\n"
            out3 += "[b]Engine[/b] Godot Engine (MIT)\n\n"
            out3 += "World, town, zones, Wardens and story from the Aeloria master script.\n"
            return out3
