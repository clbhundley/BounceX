extends VBoxContainer
## One tab of the remap dialog: a row for each action, its bindings shown as
## chips with × to take one off, and + after the last chip to listen for a new
## one. While listening, the row lights up and the + becomes the prompt. The
## keyboard and gamepad tabs extend this, each saying which kind of input is
## theirs and how it is captured and named.
##
## A binding that another action in the same tab already has is moved rather
## than shared, since one press setting off two actions is never what anyone
## wants, and the line at the foot of the tab says what moved.
##
## Expects, in the scene: Scroll/Margin/Columns/Left and Right for the
## sections, Footer/Status for messages and Footer/ResetAll. The look comes
## from type variations in theme_basic.tres: RemapRow, RemapRowHover and
## RemapRowListening for rows; BindingChip, BindingChipLabel and
## BindingChipClear for bindings; BindingAdd for +; BindingListening for the
## prompt shown while listening.

const SECTION_HEADING := preload("res://font/default_small_bold.tres")
const NAME_WIDTH := 165.0

var kind: Bindings.Kind

var _listening_action := ""
var _hovered_action := ""
## action -> {"panel": PanelContainer, "chips": HFlowContainer}, plus whatever
## a tab adds.
var _rows := {}

@onready var _columns: Array[VBoxContainer] = [
	$Scroll/Margin/Columns/Left, $Scroll/Margin/Columns/Right]
@onready var _status: Label = $Footer/Status


func _ready() -> void:
	_build_rows()
	$Footer/ResetAll.pressed.connect(_on_reset_pressed)
	# A tab put away mid-listen stops listening, as does the dialog closing.
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_cancel_listening())
	var window := get_window()
	window.about_to_popup.connect(refresh)
	window.visibility_changed.connect(func() -> void:
		if not window.visible:
			_cancel_listening()
			_status.text = "")


## Things a tab can change.

## The actions shown, as sections of [action, label] pairs.
func _sections() -> Array:
	return []

## Which column a section goes in: 0 for the left, 1 for the right.
func _column_of(_section: String) -> int:
	return 0

## Adds a tab's own controls to the end of an action's row.
func _build_row_extras(_row: HBoxContainer, _action: String) -> void:
	pass

func _refresh_row_extras(_action: String) -> void:
	pass

## Turns input into the binding it asks for, or null if it is not one.
func _capture(_event: InputEvent) -> InputEvent:
	return null

## Whether input should be kept from the rest of the dialog while listening,
## even when it is not a binding, such as a modifier held on its own.
func _swallows(_event: InputEvent) -> bool:
	return false

func _event_name(_event: InputEvent) -> String:
	return "?"

## Shown in the row while listening.
func _listen_hint() -> String:
	return "Press a key…"

## Shown at the foot of the tab while listening.
func _listen_prompt(label: String) -> String:
	return "Press the new binding for %s. Esc cancels." % label


## Shows the bindings as they stand.
func refresh() -> void:
	_cancel_listening()
	for action in _rows:
		_rebuild_chips(action)
		_refresh_row_extras(action)


func _build_rows() -> void:
	for section in _sections():
		var column: VBoxContainer = _columns[_column_of(section[0])]
		var heading := Label.new()
		heading.text = section[0]
		heading.label_settings = SECTION_HEADING
		if column.get_child_count() > 0:
			heading.custom_minimum_size.y = 46
			heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		column.add_child(heading)
		for entry in section[1]:
			_build_row(column, entry[0], entry[1])
	for column in _columns:
		column.visible = column.get_child_count() > 0


func _build_row(column: VBoxContainer, action: String, label_text: String) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RemapRow"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.mouse_entered.connect(_on_row_hover.bind(action, true))
	panel.mouse_exited.connect(_on_row_hover.bind(action, false))

	var row := HBoxContainer.new()
	row.add_theme_constant_override('separation', 12)
	panel.add_child(row)

	var name_label := Label.new()
	name_label.text = label_text
	name_label.custom_minimum_size.x = NAME_WIDTH
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)

	# Flowing, so an action with many bindings wraps onto a second line rather
	# than pushing the column wider.
	var chips := HFlowContainer.new()
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips.add_theme_constant_override('h_separation', 6)
	chips.add_theme_constant_override('v_separation', 4)
	row.add_child(chips)

	_rows[action] = {"panel": panel, "chips": chips}
	_build_row_extras(row, action)
	column.add_child(panel)


func _on_row_hover(action: String, entered: bool) -> void:
	var panel: PanelContainer = _rows[action]["panel"]
	if entered:
		_hovered_action = action
	elif _hovered_action == action:
		# Moving onto a chip or button inside the row can count as leaving
		# it, so it is only left once the pointer is really outside.
		if panel.get_global_rect().has_point(panel.get_global_mouse_position()):
			return
		_hovered_action = ""
	_style_row(action)


func _style_row(action: String) -> void:
	var panel: PanelContainer = _rows[action]["panel"]
	if action == _listening_action:
		panel.theme_type_variation = &"RemapRowListening"
	elif action == _hovered_action:
		panel.theme_type_variation = &"RemapRowHover"
	else:
		panel.theme_type_variation = &"RemapRow"


func _rebuild_chips(action: String) -> void:
	var chips: HFlowContainer = _rows[action]["chips"]
	for child in chips.get_children():
		chips.remove_child(child)
		child.queue_free()
	var events := Bindings.events_of(action, kind)
	var listening := action == _listening_action
	if events.is_empty() and not listening:
		var unbound := Label.new()
		unbound.text = "Unbound"
		unbound.theme_type_variation = &"BindingChipLabel"
		unbound.modulate.a = 0.45
		chips.add_child(unbound)
	for event in events:
		chips.add_child(_make_chip(action, event))
	# Buttons here take their presses deferred, since what they do rebuilds
	# the row they sit in.
	if listening:
		var prompt := Button.new()
		prompt.text = _listen_hint()
		prompt.tooltip_text = "Esc or click to cancel"
		prompt.theme_type_variation = &"BindingListening"
		prompt.focus_mode = Control.FOCUS_NONE
		prompt.pressed.connect(_on_prompt_pressed, CONNECT_DEFERRED)
		chips.add_child(prompt)
	else:
		var add := Button.new()
		add.text = "+"
		add.tooltip_text = "Add a binding"
		add.theme_type_variation = &"BindingAdd"
		add.focus_mode = Control.FOCUS_NONE
		add.pressed.connect(_start_listening.bind(action), CONNECT_DEFERRED)
		chips.add_child(add)
	_style_row(action)


func _make_chip(action: String, event: InputEvent) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"BindingChip"
	var box := HBoxContainer.new()
	box.add_theme_constant_override('separation', 2)
	chip.add_child(box)
	var label := Label.new()
	label.text = _event_name(event)
	label.theme_type_variation = &"BindingChipLabel"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(label)
	var clear := Button.new()
	clear.text = "×"
	clear.tooltip_text = "Remove"
	clear.theme_type_variation = &"BindingChipClear"
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(_on_clear_pressed.bind(action, event), CONNECT_DEFERRED)
	box.add_child(clear)
	return chip


func _on_prompt_pressed() -> void:
	_cancel_listening()
	_status.text = ""


func _start_listening(action: String) -> void:
	_cancel_listening()
	_listening_action = action
	_rebuild_chips(action)
	_status.text = _listen_prompt(Bindings.label_of(kind, action))
	# Escape is needed to stop listening, so it must not close the dialog.
	var dialog := get_window() as AcceptDialog
	if dialog:
		dialog.dialog_close_on_escape = false


func _cancel_listening() -> void:
	var was_listening := _listening_action
	_listening_action = ""
	if was_listening != "" and _rows.has(was_listening):
		_rebuild_chips(was_listening)
	var dialog := get_window() as AcceptDialog
	if dialog:
		dialog.dialog_close_on_escape = true


func _input(event: InputEvent) -> void:
	if _listening_action == "":
		return
	if event is InputEventKey and event.pressed and (
			event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		_cancel_listening()
		_status.text = ""
		get_viewport().set_input_as_handled()
		return
	var binding := _capture(event)
	if binding or _swallows(event):
		get_viewport().set_input_as_handled()
	if binding:
		var action := _listening_action
		_cancel_listening()
		_bind(action, binding)


func _bind(action: String, binding: InputEvent) -> void:
	var label := Bindings.label_of(kind, action)
	var binding_name := _event_name(binding)
	for existing in Bindings.events_of(action, kind):
		if Bindings.same(existing, binding):
			_status.text = "%s is already bound to %s." % [binding_name, label]
			return
	var message := ""
	for other in _rows:
		if other == action:
			continue
		for existing in Bindings.events_of(other, kind):
			if Bindings.same(existing, binding):
				InputMap.action_erase_event(other, existing)
				Bindings.save(other, kind)
				_rebuild_chips(other)
				message = "Moved %s from %s to %s." % [
					binding_name, Bindings.label_of(kind, other), label]
	if message == "":
		message = "Bound %s to %s." % [binding_name, label]
	InputMap.action_add_event(action, binding)
	Bindings.save(action, kind)
	_rebuild_chips(action)
	for other in _rows:
		if other == action:
			continue
		for existing in Bindings.events_of(other, kind):
			if Bindings.overlaps(existing, binding):
				message += " Pressing %s will also set off %s (%s)." % [
					_longer_name(existing, binding), Bindings.label_of(kind, other),
					_event_name(existing)]
	_status.text = message


## Of two overlapping bindings, the one with more modifiers held: pressing
## that one is what sets off both. Its modifiers include all of the other's,
## so its mask is the larger.
func _longer_name(a: InputEvent, b: InputEvent) -> String:
	return _event_name(a if Bindings.modifiers(a) > Bindings.modifiers(b) else b)


func _on_clear_pressed(action: String, event: InputEvent) -> void:
	InputMap.action_erase_event(action, event)
	Bindings.save(action, kind)
	_rebuild_chips(action)
	_status.text = "Removed %s from %s." % [_event_name(event), Bindings.label_of(kind, action)]


func _on_reset_pressed() -> void:
	Bindings.reset(kind)
	refresh()
	_status.text = "Back to the default bindings."
