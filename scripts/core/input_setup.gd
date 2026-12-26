class_name InputSetup
extends RefCounted
## Registers the input actions at runtime. Keyboard is only for desktop checks;
## touch is the default on a phone (the HUD reads touches directly).

const ACTIONS := {
    "move_forward": [KEY_W, KEY_UP],
    "move_back": [KEY_S, KEY_DOWN],
    "move_left": [KEY_A, KEY_LEFT],
    "move_right": [KEY_D, KEY_RIGHT],
    "jump": [KEY_SPACE],
    "sprint": [KEY_SHIFT],
    "dodge": [KEY_Q],
    "attack": [KEY_J],
    "skill": [KEY_K],
    "burst": [KEY_L],
    "cycle_element": [KEY_TAB],
    "map": [KEY_M],
    "pause": [KEY_ESCAPE, KEY_P],
    "toggle_fps": [KEY_F1],
    "toggle_quality": [KEY_F2],
    "toggle_debug": [KEY_F3],
    "interact": [KEY_E],
}

const ACTION_LABELS := {
    "move_forward": "Move forward",
    "move_back": "Move back",
    "move_left": "Move left",
    "move_right": "Move right",
    "jump": "Jump / hold to glide",
    "sprint": "Sprint",
    "dodge": "Dodge",
    "attack": "Attack",
    "skill": "Elemental skill",
    "burst": "Elemental burst",
    "cycle_element": "Cycle element",
    "map": "Open map",
    "pause": "Pause",
    "toggle_fps": "FPS counter",
    "toggle_quality": "Cycle quality",
    "toggle_debug": "Debug overlay",
    "interact": "Interact",
}


static func ensure() -> void:
    for action in ACTIONS.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action, 0.2)
        for code in ACTIONS[action]:
            var ev := InputEventKey.new()
            ev.physical_keycode = code
            if not InputMap.action_has_event(action, ev):
                InputMap.action_add_event(action, ev)


static func key_label(action: String) -> String:
    var codes: Array = ACTIONS.get(action, [])
    if codes.is_empty():
        return "?"
    return OS.get_keycode_string(codes[0])


static func all_actions_registered() -> bool:
    for action in ACTIONS.keys():
        if not InputMap.has_action(action):
            return false
    return true
