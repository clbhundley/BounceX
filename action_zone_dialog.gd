extends ConfirmationDialog
## Sets up how the action zone image is drawn: how wide the zone is, the patch
## margins that keep the image's corners from being stretched, whether its edges
## stretch or tile, and whether the middle is drawn at all. The margins can be
## typed or dragged on a preview of the image. The zone shows each change as it
## is made, and the dialog places itself to one side of the zone so it can be
## seen. Cancelling puts back what was there before it opened.
##
## Its layout lives in the scene. Controls are found by unique name, so they
## can be moved around there freely.

var _texture_size: Vector2i
var _style_before: Dictionary
## Set while the dialog is changing its own values, so those changes are not
## taken for the user's.
var _updating: bool
## Whether the markers were showing before the dialog put them away, or null
## while it has not, so closing only ever undoes what opening did.
var _markers_were_visible = null

@onready var _width: SpinBox = %ZoneWidth
## Left, top, right, bottom, the same order NinePatchRect lists them in.
@onready var _margins: Array[SpinBox] = [
	%ZoneMarginLeft, %ZoneMarginTop, %ZoneMarginRight, %ZoneMarginBottom]
@onready var _link: CheckBox = %ZoneLink
@onready var _stretch_h: OptionButton = %ZoneStretchH
@onready var _stretch_v: OptionButton = %ZoneStretchV
@onready var _draw_center: CheckBox = %ZoneDrawCenter
@onready var _preview: Control = %ZonePreview


func _ready() -> void:
	# A button beside OK and Cancel can only be added from code.
	add_button("  Defaults  ", false, "defaults")
	_width.value_changed.connect(func(_value: float) -> void: _on_value_changed())
	for i in 4:
		_margins[i].value_changed.connect(_on_margin_changed.bind(i))
	_link.toggled.connect(_on_link_toggled)
	_stretch_h.item_selected.connect(func(_index: int) -> void: _on_value_changed())
	_stretch_v.item_selected.connect(func(_index: int) -> void: _on_value_changed())
	# Leaving the middle out suits an image that is only a frame, or one with
	# something in its middle that should not be stretched or repeated.
	_draw_center.toggled.connect(func(_on: bool) -> void: _on_value_changed())
	_preview.margin_dragged.connect(func(index: int, value: int) -> void:
		_margins[index].value = value)
	visibility_changed.connect(_on_visibility_changed)
	confirmed.connect(_on_confirmed)
	canceled.connect(_on_canceled)
	custom_action.connect(_on_custom_action)


## Opens on the zone image chosen now.
func edit() -> void:
	var texture: Texture2D = owner.get_node("ActionZone").texture
	_texture_size = Vector2i(texture.get_size())
	_preview.show_image(texture)
	_style_before = owner.zone_style()
	title = "Action Zone: " + (owner.custom_zone_name if owner.custom_zone_name != "" else "Default")
	_show_style(_style_before)
	reset_size()
	popup_centered()
	position.x = _x_beside_zone()


func _show_style(style: Dictionary) -> void:
	_updating = true
	var margins: Array = style["margins"]
	# Loosened first, so no value is clamped by a limit worked out from the
	# values being replaced.
	for i in 4:
		_margins[i].max_value = _texture_size.x if i % 2 == 0 else _texture_size.y
		_margins[i].value = margins[i]
	_width.min_value = 1
	_width.value = style["width"]
	_link.set_pressed_no_signal(margins.count(margins[0]) == 4)
	_stretch_h.select(style["stretch_h"])
	_stretch_v.select(style["stretch_v"])
	_draw_center.set_pressed_no_signal(style["draw_center"])
	_update_limits()
	_updating = false
	_sync_preview()


func _sync_preview() -> void:
	var style := _current_style()
	_preview.set_margins(style["margins"], style["draw_center"])


## Keeps the margins inside the image, since opposite margins that overlap
## leave nothing to stretch between them, and keeps the zone at least as wide
## as its corners, which are drawn at full size however narrow it is.
func _update_limits() -> void:
	var was_updating := _updating
	_updating = true
	if _link.button_pressed:
		var limit := int(mini(_texture_size.x, _texture_size.y) / 2.0)
		for spin_box in _margins:
			spin_box.max_value = limit
	else:
		_margins[0].max_value = _texture_size.x - _margins[2].value
		_margins[2].max_value = _texture_size.x - _margins[0].value
		_margins[1].max_value = _texture_size.y - _margins[3].value
		_margins[3].max_value = _texture_size.y - _margins[1].value
	_width.min_value = maxf(1, _margins[0].value + _margins[2].value)
	_updating = was_updating


func _current_style() -> Dictionary:
	var margins: Array = []
	for spin_box in _margins:
		margins.append(int(spin_box.value))
	return {
		"width": int(_width.value),
		"margins": margins,
		"stretch_h": _stretch_h.selected,
		"stretch_v": _stretch_v.selected,
		"draw_center": _draw_center.button_pressed}


func _on_margin_changed(value: float, index: int) -> void:
	if _updating:
		return
	if _link.button_pressed:
		_updating = true
		for i in 4:
			if i != index:
				_margins[i].value = value
		_updating = false
	_on_value_changed()


func _on_link_toggled(toggled_on: bool) -> void:
	if toggled_on:
		_update_limits()
		_on_margin_changed(_margins[0].value, 0)
	else:
		_on_value_changed()


func _on_value_changed() -> void:
	if _updating:
		return
	_update_limits()
	owner.apply_zone_style(_current_style())
	_sync_preview()


## Markers passing through the zone would hide parts of it while it is being
## shaped, so they are put away until the dialog closes, however it closes.
func _on_visibility_changed() -> void:
	var markers: Control = owner.get_node("Markers")
	if visible and _markers_were_visible == null:
		_markers_were_visible = markers.visible
		markers.hide()
	elif not visible and _markers_were_visible != null:
		markers.visible = _markers_were_visible
		_markers_were_visible = null
	owner.input_disabled = visible


func _on_confirmed() -> void:
	owner.save_zone_style(_current_style())


func _on_canceled() -> void:
	owner.apply_zone_style(_style_before)


func _on_custom_action(action: StringName) -> void:
	if action == &"defaults":
		_show_style(owner.default_zone_style())
		owner.apply_zone_style(_current_style())


## Centres the dialog in whichever side of the zone has more room, leaving out
## the menu where it is open, so the zone stays in view while it is changed.
func _x_beside_zone() -> int:
	var view_width: float = owner.get_viewport_rect().size.x
	var menu: Control = owner.get_node("Menu")
	var left_edge := maxf(0.0, menu.position.x + menu.size.x) if menu.visible else 0.0
	var zone_x: float = owner.action_zone_position()
	var zone_left: float = zone_x - owner.zone_width * 0.5
	var zone_right: float = zone_x + owner.zone_width * 0.5
	var x: float
	if zone_left - left_edge >= view_width - zone_right:
		x = left_edge + (zone_left - left_edge - size.x) * 0.5
	else:
		x = zone_right + (view_width - zone_right - size.x) * 0.5
	return int(clampf(x, 0.0, maxf(0.0, view_width - size.x)))
