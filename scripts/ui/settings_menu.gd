class_name SettingsMenu
extends Control
## Settings screen (Book 2 part 28): tabs Graphics, Controls, Audio, Game.
## Every change applies at once and is saved.

signal closed()

const TABS := ["Graphics", "Controls", "Sound", "Game"]
const QUALITY_LABELS := ["Low", "Medium", "High"]
const QUALITY_IDS := ["low", "medium", "high"]

var current_tab: int = 0
var content: VBoxContainer
var status_label: Label
var tab_buttons: Array[Button] = []
var _building: bool = false
var _value_labels: Dictionary = {}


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
    panel.name = "SettingsPanel"
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    panel.custom_minimum_size = Vector2(340, 600)
    add_child(panel)
    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 14)
    panel.add_child(root)
    var header := HBoxContainer.new()
    root.add_child(header)
    var title := UiTheme.title_label("Settings", 20)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var back := UiTheme.button("Back", "BtnSettingsBack", Vector2(90, 36), 14)
    back.pressed.connect(close_menu)
    header.add_child(back)
    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 8)
    root.add_child(tabs)
    for i in TABS.size():
        var tb := UiTheme.button(TABS[i], "Tab" + TABS[i], Vector2(78, 34), 12)
        tb.pressed.connect(select_tab.bind(i))
        tabs.add_child(tb)
        tab_buttons.append(tb)
    content = VBoxContainer.new()
    content.name = "SettingsContent"
    content.add_theme_constant_override("separation", 16)
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.custom_minimum_size = Vector2(320, 380)
    root.add_child(content)
    status_label = UiTheme.label("Changes are saved automatically", 16, UiTheme.MUTED)
    status_label.name = "SettingsStatus"
    root.add_child(status_label)
    Settings.changed.connect(_on_settings_changed)


func open(tab: int = 0) -> void:
    visible = true
    select_tab(tab)


func _refresh_watchdog_info() -> void:
    var lbl := find_child("WatchdogInfo", true, false)
    if lbl == null:
        return
    var info := ""
    if has_node("/root/Watchdog"):
        info = get_node("/root/Watchdog").last_restart_info()
    if info == "":
        info = "No restarts recorded."
    lbl.text = info

func close_menu() -> void:
    visible = false
    closed.emit()


func select_tab(i: int) -> void:
    current_tab = clampi(i, 0, TABS.size() - 1)
    for k in tab_buttons.size():
        tab_buttons[k].add_theme_color_override("font_color", UiTheme.GOLD if k == current_tab else UiTheme.CREAM)
        tab_buttons[k].modulate = Color(1, 1, 1, 1.0 if k == current_tab else 0.8)
    _build_tab()


func _clear_content() -> void:
    for ch in content.get_children():
        content.remove_child(ch)
        ch.queue_free()
    _value_labels.clear()


func _build_tab() -> void:
    _building = true
    _clear_content()
    match current_tab:
        0:
            _add_option("Quality", "graphics/quality", QUALITY_LABELS, QUALITY_IDS)
            var dev_lbl := UiTheme.label(Settings.device_line(), 14, UiTheme.MUTED)
            dev_lbl.name = "DeviceLine"
            dev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            content.add_child(dev_lbl)
            var best_btn := UiTheme.button("Best for my device", "BtnBestForDevice", Vector2(220, 40), 14)
            best_btn.pressed.connect(func():
                Settings.apply_preset(Settings.detect_preset())
                _build_tab()
                _flash_saved()
            )
            content.add_child(best_btn)
            var preset_lbl := UiTheme.label("Current preset: " + Settings.quality_id().capitalize(), 14, UiTheme.ACCENT)
            preset_lbl.name = "PresetName"
            content.add_child(preset_lbl)
            _add_check("FPS counter", "graphics/fps_counter")
            _add_slider("Brightness", "graphics/brightness", 0.6, 1.4, 0.05, "x%.2f")
            _add_check("Shadows", "graphics/shadows")
            _add_slider("Resolution scale", "graphics/resolution_scale", 75, 100, 5, "%d%%")
            _add_note("Quality sets shadows, shadow size, MSAA, view distance and grass density.\nLow and Medium turn MSAA off. High uses MSAA 2x and a 2048 shadow atlas.")
        1:
            _add_slider("Stick size", "controls/stick_size", 0.7, 1.4, 0.05, "x%.2f")
            _add_slider("Button size", "controls/button_size", 0.7, 1.4, 0.05, "x%.2f")
            _add_slider("Button opacity", "controls/button_opacity", 0.4, 1.0, 0.05, "x%.2f")
            _add_check("Left-handed layout", "controls/left_handed")
            _add_slider("Camera sensitivity", "controls/camera_sensitivity", 0.5, 2.0, 0.05, "x%.2f")
        2:
            _add_slider("Master volume", "audio/master", 0, 100, 1, "%d")
            _add_slider("Music volume", "audio/music", 0, 100, 1, "%d")
            _add_slider("Effects volume", "audio/effects", 0, 100, 1, "%d")
            _add_slider("Voice volume", "audio/voice", 0, 100, 1, "%d")
            _add_check("Mute all", "audio/mute")
        3:
            _add_check("Show damage numbers", "game/damage_numbers")
            _add_check("Show minimap", "game/show_minimap")
            _add_option("Language", "game/language", ["English"], ["en"])
            var row := HBoxContainer.new()
            var l := UiTheme.label("Save data", 14)
            l.custom_minimum_size = Vector2(200, 0)
            row.add_child(l)
            var del := UiTheme.button("Delete save", "BtnDeleteSave", Vector2(160, 36), 12)
            del.add_theme_color_override("font_color", UiTheme.DANGER)
            del.pressed.connect(_on_delete_save)
            row.add_child(del)
            content.add_child(row)
            _add_note("Delete save removes user://aeloria_save.json and the backup copy.")
            # Watchdog info
            var wrow := HBoxContainer.new()
            var wl := UiTheme.label("Watchdog", 14)
            wl.custom_minimum_size = Vector2(200, 0)
            wrow.add_child(wl)
            var winfo := UiTheme.label("", 12, UiTheme.MUTED)
            winfo.name = "WatchdogInfo"
            winfo.custom_minimum_size = Vector2(120, 0)
            wrow.add_child(winfo)
            var wclear := UiTheme.button("Clear logs", "BtnClearLogs", Vector2(120, 36), 12)
            wclear.pressed.connect(func():
                if has_node("/root/Watchdog"):
                    get_node("/root/Watchdog").clear_logs()
                _refresh_watchdog_info()
            )
            wrow.add_child(wclear)
            content.add_child(wrow)
            _refresh_watchdog_info()
    _building = false


func _row(name_text: String) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    var l := UiTheme.label(name_text, 21)
    l.custom_minimum_size = Vector2(200, 0)
    row.add_child(l)
    content.add_child(row)
    return row


func _add_option(label_text: String, key: String, labels: Array, ids: Array) -> void:
    var row := _row(label_text)
    var ob := OptionButton.new()
    ob.name = "Opt_" + key.replace("/", "_")
    ob.custom_minimum_size = Vector2(240, 44)
    for t in labels:
        ob.add_item(str(t))
    var cur := str(Settings.get_value(key))
    var idx := ids.find(cur)
    ob.selected = maxi(idx, 0)
    ob.item_selected.connect(func(i: int):
        if _building:
            return
        Settings.set_value(key, ids[i])
        _flash_saved()
    )
    row.add_child(ob)


func _add_check(label_text: String, key: String) -> void:
    var row := _row(label_text)
    var cb := CheckButton.new()
    cb.name = "Chk_" + key.replace("/", "_")
    cb.button_pressed = bool(Settings.get_value(key))
    cb.text = "On" if cb.button_pressed else "Off"
    cb.toggled.connect(func(on: bool):
        if _building:
            return
        cb.text = "On" if on else "Off"
        Settings.set_value(key, on)
        _flash_saved()
    )
    row.add_child(cb)


func _add_slider(label_text: String, key: String, minv: float, maxv: float, step: float, fmt: String) -> void:
    var row := _row(label_text)
    var sl := HSlider.new()
    sl.name = "Sld_" + key.replace("/", "_")
    sl.min_value = minv
    sl.max_value = maxv
    sl.step = step
    sl.value = float(Settings.get_value(key))
    sl.custom_minimum_size = Vector2(340, 40)
    sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(sl)
    var vl := UiTheme.label(fmt % sl.value, 20, UiTheme.ACCENT)
    vl.custom_minimum_size = Vector2(96, 0)
    vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(vl)
    _value_labels[key] = [vl, fmt]
    sl.value_changed.connect(func(v: float):
        if _building:
            return
        vl.text = fmt % v
        Settings.set_value(key, v)
        _flash_saved(true)
    )


func _add_note(text: String) -> void:
    var n := UiTheme.label(text, 16, UiTheme.MUTED)
    n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(n)


func _flash_saved(silent: bool = false) -> void:
    status_label.text = "Saved  ·  changes apply at once" if not silent else "Saved"
    status_label.add_theme_color_override("font_color", UiTheme.OK)


func _on_delete_save() -> void:
    Save.delete_all()
    status_label.text = "Save deleted"
    status_label.add_theme_color_override("font_color", UiTheme.DANGER)


func _on_settings_changed(key: String) -> void:
    # External changes (F2, debug `quality`) refresh the visible controls.
    if not visible or _building:
        return
    if key == "graphics/quality" and current_tab == 0:
        _build_tab()
    elif _value_labels.has(key):
        var pair: Array = _value_labels[key]
        var fmt: String = pair[1]
        (pair[0] as Label).text = fmt % float(Settings.get_value(key))
