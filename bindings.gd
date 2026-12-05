class_name Bindings
## The actions a user can rebind, the defaults they go back to, and how
## bindings are kept in the settings file.
##
## Keyboard and mouse bindings are kept apart from gamepad bindings. Each looks
## after its own kind of event on an action and leaves the other kind alone, so
## resetting one never touches the other.

enum Kind { KEYBOARD, GAMEPAD }

const CONFIG_SECTION := {Kind.KEYBOARD: "keyboard", Kind.GAMEPAD: "gamepad"}

## The mouse buttons that can be bound. Left and right click and the wheel
## already scrub, select and open menus, and the click that starts listening
## for a binding would otherwise be taken as the binding.
const BINDABLE_MOUSE_BUTTONS := [
	MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]

## Sections of [action, label] pairs, in the order the keyboard tab lists them.
## Shift, Ctrl and Escape are left out on purpose. The first two are held to
## change what other input does rather than doing anything themselves, and
## Escape is how a rebinding is backed out of.
const KEYBOARD_ACTIONS := [
	["Playback", [
		["record", "Toggle Record"],
		["play", "Play/Pause"],
		["menu", "Toggle Menu"],
		["go_to_start", "Go to Start"],
		["go_to_end", "Go to End"],
	]],
	["Depth", [
		["depth_0", "Depth 0"], ["depth_1", "Depth 1"], ["depth_2", "Depth 2"],
		["depth_3", "Depth 3"], ["depth_4", "Depth 4"], ["depth_5", "Depth 5"],
		["depth_6", "Depth 6"], ["depth_7", "Depth 7"], ["depth_8", "Depth 8"],
		["depth_9", "Depth 9"], ["depth_10", "Depth 10"],
	]],
	["Transitions", [
		["trans_0", "Linear"], ["trans_1", "Sine"], ["trans_2", "Quint"],
		["trans_3", "Quart"], ["trans_4", "Quad"], ["trans_5", "Expo"],
		["trans_6", "Elastic"], ["trans_7", "Cubic"], ["trans_8", "Circ"],
		["trans_9", "Bounce"], ["trans_10", "Back"],
	]],
	["Easings", [
		["ease_0", "Ease Up In"], ["ease_1", "Ease Up Out"],
		["ease_2", "Ease Up In/Out"], ["ease_3", "Ease Up Out/In"],
		["ease_4", "Ease Down In"], ["ease_5", "Ease Down Out"],
		["ease_6", "Ease Down In/Out"], ["ease_7", "Ease Down Out/In"],
	]],
	["Editing", [
		["copy", "Copy"],
		["paste", "Paste"],
		["delete", "Delete Marker"],
		["insert", "Insert Marker"],
		["select_to_start", "Select to Start"],
		["select_to_end", "Select to End"],
	]],
]

const GAMEPAD_ACTIONS := [
	["Playback", [
		["record", "Toggle Record"],
		["play", "Play/Pause"],
		["menu", "Toggle Menu"],
		["go_to_start", "Go to Start"],
	]],
	["Depth", [
		["depth_0", "Depth 0"], ["depth_1", "Depth 1"], ["depth_2", "Depth 2"],
		["depth_3", "Depth 3"], ["depth_4", "Depth 4"], ["depth_5", "Depth 5"],
		["depth_6", "Depth 6"], ["depth_7", "Depth 7"], ["depth_8", "Depth 8"],
		["depth_9", "Depth 9"], ["depth_10", "Depth 10"],
	]],
]

## Gamepad bindings are not in the project's input map, so these are what a
## gamepad starts with and what resetting goes back to. An action missing here
## starts unbound.
const GAMEPAD_DEFAULTS := {
	"record":      {"deadzone": 0.5, "events": [{"type": "button", "index": 11}, {"type": "button", "index": 4}]},
	"play":        {"deadzone": 0.5, "events": [{"type": "button", "index": 14}, {"type": "button", "index": 6}]},
	"menu":        {"deadzone": 0.5, "events": [{"type": "button", "index": 12}]},
	"go_to_start": {"deadzone": 0.5, "events": [{"type": "button", "index": 13}]},
	"depth_0":     {"deadzone": 0.1, "events": [{"type": "button", "index": 9},  {"type": "motion", "axis": 3, "value": 1.0}]},
	"depth_2":     {"deadzone": 0.1, "events": [{"type": "button", "index": 2},  {"type": "motion", "axis": 4, "value": 1.0}]},
	"depth_5":     {"deadzone": 0.1, "events": [{"type": "button", "index": 0},  {"type": "motion", "axis": 3, "value": -1.0}, {"type": "motion", "axis": 1, "value": 1.0}]},
	"depth_8":     {"deadzone": 0.1, "events": [{"type": "button", "index": 1},  {"type": "motion", "axis": 5, "value": 1.0}]},
	"depth_10":    {"deadzone": 0.1, "events": [{"type": "button", "index": 10}, {"type": "motion", "axis": 1, "value": -1.0}]},
}
const GAMEPAD_DEFAULT_DEADZONE := 0.5


static func actions_of(kind: Kind) -> Array:
	var names := []
	for section in (KEYBOARD_ACTIONS if kind == Kind.KEYBOARD else GAMEPAD_ACTIONS):
		for entry in section[1]:
			names.append(entry[0])
	return names


static func label_of(kind: Kind, action: String) -> String:
	for section in (KEYBOARD_ACTIONS if kind == Kind.KEYBOARD else GAMEPAD_ACTIONS):
		for entry in section[1]:
			if entry[0] == action:
				return entry[1]
	return action


static func is_kind(event: InputEvent, kind: Kind) -> bool:
	if kind == Kind.KEYBOARD:
		return event is InputEventKey or event is InputEventMouseButton
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


## The events of one kind bound to an action.
static func events_of(action: String, kind: Kind) -> Array:
	var found := []
	for event in InputMap.action_get_events(action):
		if event and is_kind(event, kind):
			found.append(event)
	return found


## Replaces the events of one kind on an action, keeping the rest.
static func set_events(action: String, kind: Kind, events: Array) -> void:
	for event in events_of(action, kind):
		InputMap.action_erase_event(action, event)
	for event in events:
		InputMap.action_add_event(action, event)


static func default_events(action: String, kind: Kind) -> Array:
	if kind == Kind.GAMEPAD:
		var entry: Dictionary = GAMEPAD_DEFAULTS.get(action, {})
		return deserialize_all(entry.get("events", []))
	var setting = ProjectSettings.get_setting("input/" + action)
	var found := []
	if setting is Dictionary:
		for event in setting.get("events", []):
			if event and is_kind(event, kind):
				found.append(event.duplicate())
	return found


static func default_deadzone(action: String) -> float:
	return GAMEPAD_DEFAULTS.get(action, {}).get("deadzone", GAMEPAD_DEFAULT_DEADZONE)


## Puts every action of one kind back as it started. Only that kind of event is
## touched, and only that kind's saved settings are cleared.
static func reset(kind: Kind) -> void:
	for action in actions_of(kind):
		set_events(action, kind, default_events(action, kind))
		if kind == Kind.GAMEPAD:
			InputMap.action_set_deadzone(action, default_deadzone(action))
		Data.set_config(CONFIG_SECTION[kind], action, null)


## Whether two events are the same binding. Keys count as the same when they
## are the same key with the same modifiers held. Stick directions count as the
## same whatever their strength.
static func same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return _key_code(a) == _key_code(b) and modifiers(a) == modifiers(b)
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return a.button_index == b.button_index and modifiers(a) == modifiers(b)
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return false


## Whether pressing one would also set off the other. Actions are matched
## without insisting on the exact modifiers, so a key bound plainly also goes
## off when it is pressed with Shift or Ctrl held, and so would anything bound
## to that same key with fewer modifiers.
static func overlaps(a: InputEvent, b: InputEvent) -> bool:
	if not (a is InputEventKey and b is InputEventKey):
		return false
	if _key_code(a) != _key_code(b):
		return false
	var mods_a := modifiers(a)
	var mods_b := modifiers(b)
	return mods_a != mods_b and (mods_a & mods_b == mods_a or mods_a & mods_b == mods_b)


static func _key_code(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


static func modifiers(event: InputEventWithModifiers) -> int:
	return (int(event.ctrl_pressed) | int(event.shift_pressed) << 1
		| int(event.alt_pressed) << 2 | int(event.meta_pressed) << 3)


static func serialize(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {"type": "key", "physical": int(event.physical_keycode),
			"keycode": int(event.keycode), "modifiers": modifiers(event)}
	if event is InputEventMouseButton:
		return {"type": "mouse", "button": int(event.button_index),
			"modifiers": modifiers(event)}
	if event is InputEventJoypadButton:
		return {"type": "button", "index": event.button_index}
	if event is InputEventJoypadMotion:
		return {"type": "motion", "axis": event.axis, "value": event.axis_value}
	return {}


static func deserialize(data) -> InputEvent:
	if not data is Dictionary:
		return null
	match data.get("type", ""):
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = data.get("physical", 0)
			key.keycode = data.get("keycode", 0)
			_set_modifiers(key, data.get("modifiers", 0))
			return key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = data.get("button", 0)
			_set_modifiers(mouse, data.get("modifiers", 0))
			return mouse
		"button":
			var button := InputEventJoypadButton.new()
			button.button_index = data["index"]
			return button
		"motion":
			var motion := InputEventJoypadMotion.new()
			motion.axis = data["axis"]
			motion.axis_value = data["value"]
			return motion
	return null


static func deserialize_all(list: Array) -> Array:
	var events := []
	for data in list:
		var event := deserialize(data)
		if event:
			events.append(event)
	return events


static func _set_modifiers(event: InputEventWithModifiers, mods: int) -> void:
	event.ctrl_pressed = mods & 1 != 0
	event.shift_pressed = mods & 2 != 0
	event.alt_pressed = mods & 4 != 0
	event.meta_pressed = mods & 8 != 0


## Keeps an action's bindings of one kind. Keyboard bindings are only kept
## where they differ from the defaults, so a later change to a default still
## reaches everyone who never changed it. Gamepad bindings are always kept,
## with their deadzone, as they always have been.
static func save(action: String, kind: Kind) -> void:
	var events := events_of(action, kind)
	if kind == Kind.GAMEPAD:
		var serialized := []
		for event in events:
			serialized.append(serialize(event))
		Data.set_config("gamepad", action, {
			"events": serialized,
			"deadzone": InputMap.action_get_deadzone(action),
		})
		return
	var defaults := default_events(action, kind)
	var unchanged := events.size() == defaults.size()
	for event in events:
		if not defaults.any(func(d: InputEvent) -> bool: return same(d, event)):
			unchanged = false
	var serialized := []
	for event in events:
		serialized.append(serialize(event))
	Data.set_config("keyboard", action, null if unchanged else serialized)


static func load_keyboard(config: ConfigFile) -> void:
	if not config.has_section("keyboard"):
		return
	for action in config.get_section_keys("keyboard"):
		if not InputMap.has_action(action):
			continue
		var saved = config.get_value("keyboard", action)
		if saved is Array:
			set_events(action, Kind.KEYBOARD, deserialize_all(saved))


## Gamepad bindings as they have always been kept, including the older formats
## and the deadzone once kept in a section of its own. A settings file with no
## gamepad section yet is given the defaults.
static func load_gamepad(config: ConfigFile) -> void:
	if not config.has_section("gamepad"):
		for action in GAMEPAD_DEFAULTS:
			Data.set_config("gamepad", action, GAMEPAD_DEFAULTS[action])
		config.load(Data.config_path)
	for action in actions_of(Kind.GAMEPAD):
		if not config.has_section_key("gamepad", action):
			continue
		var saved = config.get_value("gamepad", action)
		if not saved:
			continue
		# The current format is {"events": [...], "deadzone": float}. Older
		# ones were an Array of events, or a single event, with no deadzone.
		var event_list: Array
		if saved is Dictionary and saved.has("events"):
			event_list = saved["events"]
			if saved.has("deadzone"):
				InputMap.action_set_deadzone(action, saved["deadzone"])
		elif saved is Array:
			event_list = saved
		else:
			event_list = [saved]
		set_events(action, Kind.GAMEPAD, deserialize_all(event_list))
		if config.has_section_key("gamepad_deadzone", action):
			var deadzone = config.get_value("gamepad_deadzone", action)
			if deadzone != null:
				InputMap.action_set_deadzone(action, deadzone)
