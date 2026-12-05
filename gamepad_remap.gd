extends "res://remap_list.gd"
## The gamepad tab of the remap dialog. Each action also has its own deadzone,
## how far a stick or trigger has to move before it counts as pressed.

const BUTTON_NAMES: Dictionary = {
	JOY_BUTTON_A:              "A",
	JOY_BUTTON_B:              "B",
	JOY_BUTTON_X:              "X",
	JOY_BUTTON_Y:              "Y",
	JOY_BUTTON_LEFT_SHOULDER:  "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK:     "L3",
	JOY_BUTTON_RIGHT_STICK:    "R3",
	JOY_BUTTON_BACK:           "Back",
	JOY_BUTTON_START:          "Start",
	JOY_BUTTON_DPAD_UP:        "D-Up",
	JOY_BUTTON_DPAD_DOWN:      "D-Down",
	JOY_BUTTON_DPAD_LEFT:      "D-Left",
	JOY_BUTTON_DPAD_RIGHT:     "D-Right",
}

const PS_BUTTON_NAMES: Dictionary = {
	JOY_BUTTON_A:              "Cross",
	JOY_BUTTON_B:              "Circle",
	JOY_BUTTON_X:              "Square",
	JOY_BUTTON_Y:              "Triangle",
	JOY_BUTTON_LEFT_SHOULDER:  "L1",
	JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_LEFT_STICK:     "L3",
	JOY_BUTTON_RIGHT_STICK:    "R3",
	JOY_BUTTON_BACK:           "Share",
	JOY_BUTTON_START:          "Options",
	JOY_BUTTON_DPAD_UP:        "D-Up",
	JOY_BUTTON_DPAD_DOWN:      "D-Down",
	JOY_BUTTON_DPAD_LEFT:      "D-Left",
	JOY_BUTTON_DPAD_RIGHT:     "D-Right",
}

const AXIS_NAMES: Dictionary = {
	JOY_AXIS_LEFT_X:        ["LS ←",  "LS →"],
	JOY_AXIS_LEFT_Y:        ["LS ↑",  "LS ↓"],
	JOY_AXIS_RIGHT_X:       ["RS ←",  "RS →"],
	JOY_AXIS_RIGHT_Y:       ["RS ↑",  "RS ↓"],
	JOY_AXIS_TRIGGER_LEFT:  ["",      "L2"],
	JOY_AXIS_TRIGGER_RIGHT: ["",      "R2"],
}

## How far a stick has to move while listening to be taken as a binding.
const CAPTURE_THRESHOLD := 0.5


func _init() -> void:
	kind = Bindings.Kind.GAMEPAD


func _ready() -> void:
	super()
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void:
		if get_window().visible:
			refresh())


func _sections() -> Array:
	return Bindings.GAMEPAD_ACTIONS


func _listen_prompt(label: String) -> String:
	return "Press a gamepad button, or push a stick or trigger, for %s. Esc cancels." % label


func _listen_hint() -> String:
	return "Press a button…"


func _build_row_extras(row: HBoxContainer, action: String) -> void:
	var tip := "How far a stick or trigger has to move before it counts as pressed."
	var label := Label.new()
	label.text = "Deadzone"
	label.theme_type_variation = &"RemapStatus"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	var deadzone := SpinBox.new()
	deadzone.tooltip_text = tip
	deadzone.min_value = 0.0
	deadzone.max_value = 1.0
	deadzone.step = 0.05
	deadzone.custom_minimum_size.x = 70
	deadzone.value = InputMap.action_get_deadzone(action)
	deadzone.value_changed.connect(_on_deadzone_changed.bind(action))
	row.add_child(deadzone)
	_rows[action]["deadzone"] = deadzone


func _refresh_row_extras(action: String) -> void:
	_rows[action]["deadzone"].set_value_no_signal(InputMap.action_get_deadzone(action))


## Kept from the rest of the dialog, where the A button would press OK.
func _swallows(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


func _capture(event: InputEvent) -> InputEvent:
	if event is InputEventJoypadButton:
		if not event.pressed:
			return null
		var button := InputEventJoypadButton.new()
		button.button_index = event.button_index
		return button
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < CAPTURE_THRESHOLD:
			return null
		var motion := InputEventJoypadMotion.new()
		motion.axis = event.axis
		motion.axis_value = signf(event.axis_value)
		return motion
	return null


func _on_deadzone_changed(value: float, action: String) -> void:
	InputMap.action_set_deadzone(action, value)
	Bindings.save(action, kind)


func _is_playstation() -> bool:
	for id in Input.get_connected_joypads():
		var joy_name := Input.get_joy_name(id).to_lower()
		if "playstation" in joy_name or "dualshock" in joy_name or "dualsense" in joy_name:
			return true
	return false


func _event_name(event: InputEvent) -> String:
	if event is InputEventJoypadButton:
		var names := PS_BUTTON_NAMES if _is_playstation() else BUTTON_NAMES
		return names.get(event.button_index, "Btn %d" % event.button_index)
	if event is InputEventJoypadMotion:
		var names: Array = AXIS_NAMES.get(event.axis, [])
		if not names.is_empty():
			return names[0] if event.axis_value < 0.0 else names[1]
		return "Axis%d%s" % [event.axis, "+" if event.axis_value > 0.0 else "-"]
	return "?"
