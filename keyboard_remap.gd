extends "res://remap_list.gd"
## The keyboard and mouse tab of the remap dialog.
##
## Keys are bound by where they sit on the keyboard rather than by what is
## printed on them, the same as the defaults, so the QWER and ASDF easing keys
## stay in one block on any layout. Keys that type something are named by what
## the user's own layout prints there. Other keys keep their own names.

const MODIFIER_KEYS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

## Sections shown in the right hand column. The rest go on the left.
const RIGHT_COLUMN := ["Transitions", "Easings"]

## Numpad keys by their own names. Asking the layout instead gives Insert, End,
## Down and so on whenever Num Lock is off, which reads as though they clashed
## with the real Insert and End keys.
const NUMPAD_NAMES := {
	KEY_KP_0: "Num 0", KEY_KP_1: "Num 1", KEY_KP_2: "Num 2", KEY_KP_3: "Num 3",
	KEY_KP_4: "Num 4", KEY_KP_5: "Num 5", KEY_KP_6: "Num 6", KEY_KP_7: "Num 7",
	KEY_KP_8: "Num 8", KEY_KP_9: "Num 9", KEY_KP_PERIOD: "Num .",
	KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *",
	KEY_KP_DIVIDE: "Num /", KEY_KP_ENTER: "Num Enter",
}

const MOUSE_BUTTON_NAMES := {
	MOUSE_BUTTON_MIDDLE: "Middle Mouse",
	MOUSE_BUTTON_XBUTTON1: "Mouse Back",
	MOUSE_BUTTON_XBUTTON2: "Mouse Forward",
}


func _init() -> void:
	kind = Bindings.Kind.KEYBOARD


func _sections() -> Array:
	return Bindings.KEYBOARD_ACTIONS


func _column_of(section: String) -> int:
	return 1 if section in RIGHT_COLUMN else 0


func _listen_hint() -> String:
	return "Press a key…"


func _listen_prompt(label: String) -> String:
	return "Press a key, a key combination, or the middle or a side mouse button for %s. Esc cancels." % label


## A modifier held on its own is not a binding yet, since it may be the start
## of a combination, and nothing typed should reach the rest of the dialog,
## where Enter or Space would press OK.
func _swallows(event: InputEvent) -> bool:
	return event is InputEventKey


func _capture(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		if not event.pressed or event.echo or event.keycode in MODIFIER_KEYS:
			return null
		var key := InputEventKey.new()
		if event.physical_keycode != KEY_NONE:
			key.physical_keycode = event.physical_keycode
		else:
			key.keycode = event.keycode
		_copy_modifiers(event, key)
		return key
	if event is InputEventMouseButton:
		if not event.pressed or not event.button_index in Bindings.BINDABLE_MOUSE_BUTTONS:
			return null
		var mouse := InputEventMouseButton.new()
		mouse.button_index = event.button_index
		_copy_modifiers(event, mouse)
		return mouse
	return null


func _event_name(event: InputEvent) -> String:
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code in NUMPAD_NAMES:
			return _modifier_prefix(event) + NUMPAD_NAMES[code]
		var shown := InputEventKey.new()
		shown.keycode = event.keycode
		if event.physical_keycode != KEY_NONE:
			shown.keycode = _layout_keycode(event.physical_keycode)
		_copy_modifiers(event, shown)
		return shown.as_text_keycode()
	if event is InputEventMouseButton:
		var button_name: String = MOUSE_BUTTON_NAMES.get(
			event.button_index, "Mouse %d" % event.button_index)
		return _modifier_prefix(event) + button_name
	return "?"


## What the user's layout prints on a key that types something. Other keys,
## such as arrows, Home or F1, are the same on every layout and keep their own
## names, as does any key where the platform cannot say, as when running
## headless.
static func _layout_keycode(physical: Key) -> Key:
	if physical & KEY_SPECIAL or DisplayServer.get_name() == "headless":
		return physical
	var keycode := DisplayServer.keyboard_get_keycode_from_physical(physical)
	return keycode if keycode != KEY_NONE else physical


static func _copy_modifiers(from: InputEventWithModifiers, to: InputEventWithModifiers) -> void:
	to.ctrl_pressed = from.ctrl_pressed
	to.shift_pressed = from.shift_pressed
	to.alt_pressed = from.alt_pressed
	to.meta_pressed = from.meta_pressed


static func _modifier_prefix(event: InputEventWithModifiers) -> String:
	var prefix := ""
	if event.ctrl_pressed:
		prefix += "Ctrl+"
	if event.shift_pressed:
		prefix += "Shift+"
	if event.alt_pressed:
		prefix += "Alt+"
	if event.meta_pressed:
		prefix += "Meta+"
	return prefix
