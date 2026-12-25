class_name InputSetup
## Registers the keyboard actions at runtime so no .godot input map edits are needed.
## move_* / attack / dodge / skill / burst / sprint / pause / restart / toggle_fps / toggle_quality

static func ensure() -> void:
	_add(&"move_left", [KEY_A, KEY_LEFT])
	_add(&"move_right", [KEY_D, KEY_RIGHT])
	_add(&"move_up", [KEY_W, KEY_UP])
	_add(&"move_down", [KEY_S, KEY_DOWN])
	_add(&"attack", [KEY_J])
	_add(&"dodge", [KEY_K])
	_add(&"skill", [KEY_L])
	_add(&"burst", [KEY_U])
	_add(&"sprint", [KEY_SHIFT])
	_add(&"pause", [KEY_ESCAPE, KEY_P])
	_add(&"restart", [KEY_R])
	_add(&"toggle_fps", [KEY_F1])
	_add(&"toggle_quality", [KEY_Q])

static func _add(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
