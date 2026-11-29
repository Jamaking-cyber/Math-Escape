
extends Control

const GAME_SCENE := "res://Math Escape.tscn"
const SAVE_PATH := "user://save.cfg"
const SAVE_SECTION := "score"
const SAVE_KEY := "best_distance"

@onready var background: ColorRect = $Background
@onready var ui: VBoxContainer = $Background/UI
@onready var play_button: Button = $Background/UI/PlayButton
@onready var best_label: Label = $Background/UI/BestScoreLabel
@onready var quit_button: Button = $Background/UI/QuitButton
@onready var click_audio: AudioStreamPlayer = $ButtonClickAudio

var _busy := false


func _ready() -> void:
	_setup_layout()
	_show_best()

	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	play_button.grab_focus()


func _setup_layout() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	ui.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui.alignment = BoxContainer.ALIGNMENT_CENTER


func _show_best() -> void:
	var best := 0
	var config := ConfigFile.new()

	if config.load(SAVE_PATH) == OK:
		best = int(config.get_value(SAVE_SECTION, SAVE_KEY, 0))

	best_label.text = "BEST: %s m" % _format_number(best)


func _format_number(value: int) -> String:
	var digits := str(value)
	var result := ""
	var count := 0

	for i in range(digits.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			result = "," + result

		result = digits[i] + result
		count += 1

	return result


func _play_click() -> void:
	if click_audio.stream == null:
		return

	_busy = true
	play_button.disabled = true
	quit_button.disabled = true

	click_audio.play()
	await get_tree().create_timer(click_audio.stream.get_length()).timeout


func _on_play_pressed() -> void:
	if _busy:
		return

	if not ResourceLoader.exists(GAME_SCENE):
		push_error("Game scene not found at " + GAME_SCENE)
		return

	await _play_click()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_quit_pressed() -> void:
	if _busy:
		return

	await _play_click()
	get_tree().quit()
