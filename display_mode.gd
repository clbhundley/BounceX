extends VBoxContainer
## The window's display mode, saved by its place in the list: 0 for windowed
## and 1 for fullscreen.
##
## Windowed opens maximized. The window keeps its title bar, and restoring it
## from there gives the smaller size set in the project. Nothing remembers the
## window between launches, so opening any smaller would leave everyone who
## chose windowed to maximize it again every time.

const WINDOWED := 0
const FULLSCREEN := 1

@onready var _button: OptionButton = $OptionButton


func _ready() -> void:
	_show_current_mode()
	# The window can also be maximized, restored or made fullscreen from
	# outside the list, so the list follows what the window does.
	get_window().size_changed.connect(_show_current_mode)


func _show_current_mode() -> void:
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_MAXIMIZED:
			_button.select(WINDOWED)
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			_button.select(FULLSCREEN)


## Applies a mode saved in the settings.
func apply_saved(mode) -> void:
	_set_mode(FULLSCREEN if mode == FULLSCREEN else WINDOWED)


func _set_mode(mode: int) -> void:
	if mode == FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	_button.select(mode)


func _on_option_button_item_selected(index: int) -> void:
	_set_mode(index)
	Data.set_config('user', 'display_mode', index)
