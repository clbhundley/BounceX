@tool
extends Control
## Shows the action zone image with its four patch margins laid over it as
## guides that can be dragged, so a margin is seen where it falls on the image
## rather than only read as a number. Margins are in the image's own pixels, as
## NinePatchRect takes them.
##
## Dragging only reports the margin asked for. Whoever owns the preview decides
## what that becomes, since it knows the limits, and hands the result back with
## set_margins(), so the guides and the numbers can never disagree.
##
## It draws in the editor too, so its look can be tuned there. The image and
## margins set in the scene are only for that: the dialog replaces them with
## the real ones whenever it opens.

signal margin_dragged(index: int, value: int)

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Left, top, right, bottom.
@export var margins: Array = [0, 0, 0, 0]:
	set(value):
		margins = value
		queue_redraw()
@export var draw_center := true:
	set(value):
		draw_center = value
		queue_redraw()

@export_group("Look")
## Space kept clear around the image.
@export var padding := 14.0:
	set(value):
		padding = value
		queue_redraw()
## How near the pointer has to be to a guide to take hold of it.
@export var grab_distance := 6.0
@export var checker_size := 8.0:
	set(value):
		checker_size = maxf(value, 1.0)
		queue_redraw()
@export var checker_dark := Color(0.13, 0.13, 0.15):
	set(value):
		checker_dark = value
		queue_redraw()
@export var checker_light := Color(0.18, 0.18, 0.21):
	set(value):
		checker_light = value
		queue_redraw()
@export var outline_color := Color(1, 1, 1, 0.3):
	set(value):
		outline_color = value
		queue_redraw()
@export var guide_color := Color(1, 1, 1, 0.85):
	set(value):
		guide_color = value
		queue_redraw()
@export var guide_active_color := Color(1.0, 0.62, 0.4):
	set(value):
		guide_active_color = value
		queue_redraw()
## Laid under each guide, so it shows over white parts of an image as well as
## over dark ones.
@export var guide_shadow := Color(0, 0, 0, 0.55):
	set(value):
		guide_shadow = value
		queue_redraw()
@export var guide_width := 1.5:
	set(value):
		guide_width = value
		queue_redraw()
@export var guide_dash := 6.0:
	set(value):
		guide_dash = value
		queue_redraw()
## Laid over the middle when it is not drawn, to show it is left out.
@export var skipped_center := Color(0, 0, 0, 0.6):
	set(value):
		skipped_center = value
		queue_redraw()

var _hovered := -1
var _dragging := -1


func show_image(image: Texture2D) -> void:
	texture = image
	# Small images are drawn larger than they are, and blurring them would hide
	# exactly the pixels the margins are being lined up against.
	var room := custom_minimum_size - Vector2(padding, padding) * 2
	var fits := image.get_size().x <= room.x and image.get_size().y <= room.y
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if fits else CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


func set_margins(new_margins: Array, center: bool) -> void:
	margins = new_margins.duplicate()
	draw_center = center
	queue_redraw()


## Where the image is drawn: as large as fits, kept in proportion, centred.
func _image_rect() -> Rect2:
	var image_size := texture.get_size()
	var room := size - Vector2(padding, padding) * 2
	var image_scale := minf(room.x / image_size.x, room.y / image_size.y)
	var drawn_size := image_size * image_scale
	return Rect2((size - drawn_size) * 0.5, drawn_size)


## Where each guide sits in the preview: left and right across it, top and
## bottom down it.
func _guide_positions() -> Array[float]:
	var rect := _image_rect()
	var image_scale: float = rect.size.x / texture.get_size().x
	return [
		rect.position.x + margins[0] * image_scale,
		rect.position.y + margins[1] * image_scale,
		rect.end.x - margins[2] * image_scale,
		rect.end.y - margins[3] * image_scale]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), checker_dark)
	for y in ceili(size.y / checker_size):
		for x in ceili(size.x / checker_size):
			if (x + y) % 2 == 1:
				draw_rect(Rect2(x * checker_size, y * checker_size,
					checker_size, checker_size), checker_light)
	if texture == null or size.x <= padding * 2 or size.y <= padding * 2:
		return
	var rect := _image_rect()
	draw_texture_rect(texture, rect, false)
	var guides := _guide_positions()
	if not draw_center:
		draw_rect(Rect2(guides[0], guides[1],
			guides[2] - guides[0], guides[3] - guides[1]), skipped_center)
	draw_rect(rect, outline_color, false, 1.0)
	for i in 4:
		var from: Vector2
		var to: Vector2
		if i % 2 == 0:
			from = Vector2(guides[i], 0)
			to = Vector2(guides[i], size.y)
		else:
			from = Vector2(0, guides[i])
			to = Vector2(size.x, guides[i])
		var active := i == _hovered or i == _dragging
		var width := guide_width + (0.5 if active else 0.0)
		draw_line(from, to, guide_shadow, width + 1.5)
		draw_dashed_line(from, to, guide_active_color if active else guide_color,
			width, guide_dash)


func _gui_input(event: InputEvent) -> void:
	if texture == null or Engine.is_editor_hint():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _hovered != -1:
			_dragging = _hovered
			accept_event()
		elif not event.pressed and _dragging != -1:
			_dragging = -1
			_update_hover(event.position)
			accept_event()
		queue_redraw()
	elif event is InputEventMouseMotion:
		if _dragging != -1:
			margin_dragged.emit(_dragging, _margin_at(_dragging, event.position))
			accept_event()
		else:
			_update_hover(event.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _dragging == -1 and _hovered != -1:
		_hovered = -1
		queue_redraw()


## The margin a guide would have with the pointer where it is, in image pixels.
func _margin_at(index: int, pointer: Vector2) -> int:
	var rect := _image_rect()
	var image_scale: float = rect.size.x / texture.get_size().x
	var pixels: float
	match index:
		0: pixels = pointer.x - rect.position.x
		1: pixels = pointer.y - rect.position.y
		2: pixels = rect.end.x - pointer.x
		_: pixels = rect.end.y - pointer.y
	return maxi(0, roundi(pixels / image_scale))


## Takes the nearest guide in reach. Where two lie on top of each other, which
## happens when opposite margins meet, it takes the one that can move toward
## the pointer, so they can always be pulled apart again.
func _update_hover(pointer: Vector2) -> void:
	var guides := _guide_positions()
	var nearest := -1
	var nearest_distance := grab_distance + 1.0
	for i in 4:
		var along: float = pointer.x if i % 2 == 0 else pointer.y
		var distance := absf(along - guides[i])
		if distance > grab_distance:
			continue
		var on_own_side := along <= guides[i] if i < 2 else along >= guides[i]
		if not on_own_side:
			distance += 0.01
		if distance < nearest_distance:
			nearest = i
			nearest_distance = distance
	if nearest == _hovered:
		return
	_hovered = nearest
	match nearest:
		0, 2: mouse_default_cursor_shape = Control.CURSOR_HSIZE
		1, 3: mouse_default_cursor_shape = Control.CURSOR_VSIZE
		_: mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()
