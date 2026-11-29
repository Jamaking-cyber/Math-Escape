extends Node2D

const BOOST_SPEED_BONUS := 100.0
const PENALTY_SPEED_LOSS := 75.0
const PENALTY_DURATION := 5.0
const MONSTER_PUSH_DISTANCE := 500.0
const SHIELD_GROUP := "shielded"
const SHIELD_TINT := Color(0.6, 0.85, 1.0)
const SHIELD_COLLISION_LAYER := 2

const BAT_ACTIVATION_DISTANCE := 500.0
const BAT_SPAWN_DISTANCE := 1400.0
const BAT_MIN_INTERVAL := 10.0
const BAT_MAX_INTERVAL := 15.0

const HUD_MARGIN := 32
const HUD_FONT_SIZE := 40
const HUD_OUTLINE_SIZE := 8
const DISTANCE_COLOR := Color(1.0, 1.0, 1.0)
const BEST_COLOR := Color(1.0, 0.85, 0.3)
const HUD_OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.9)

const SAVE_PATH := "user://save.cfg"
const SAVE_SECTION := "score"
const SAVE_KEY := "best_distance"

const RESULTS_MARGIN := 120
const RESULTS_SEPARATION := 14
const RESULT_DISTANCE_SIZE := 52
const RESULT_BEST_SIZE := 44
const RESULT_RECORD_SIZE := 60
const RECORD_COLOR := Color(0.4, 1.0, 0.5)
const RESULTS_GAP := 45.0
const RESULTS_FALLBACK_RATIO := 0.30
const GAMEOVER_TOP_RATIO := 0.3
const GAMEOVER_TITLE_GAP := 40.0
const GAMEOVER_BUTTON_GAP := 56.0
const GAMEOVER_BUTTON_SIZE := Vector2(240.0, 64.0)

const SILENT_DB := -60.0

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const PAUSE_PANEL_SIZE := Vector2(520.0, 470.0)
const PAUSE_PANEL_PADDING := 40
const PAUSE_BUTTON_SIZE := Vector2(0.0, 80.0)
const PAUSE_SEPARATION := 20
const PAUSE_TITLE_SIZE := 56
const PAUSE_BUTTON_FONT_SIZE := 36
const PAUSE_OVERLAY_COLOR := Color(0.0, 0.0, 0.0, 0.65)
const PAUSE_PANEL_COLOR := Color(0.1, 0.1, 0.14, 0.95)

@export var min_question_interval := 7.0
@export var max_question_interval := 10.0
@export var pixels_per_meter := 50.0

@export var growl_max_distance := 1000.0
@export var growl_min_distance := 350.0
@export var growl_loudest_db := 0.0
@export var growl_quietest_db := -30.0
@export var growl_fade_db_per_second := 50.0
@export var growl_curve := 1.0

@onready var math_system: MathQuestionSystem = $MathQuestionSystem
@onready var player: CharacterBody2D = $Player
@onready var monster: Area2D = $Monster
@onready var bat: Area2D = $Bat
@onready var obstacle_spawner: Node = $ObstacleSpawner
@onready var reward_audio: AudioStreamPlayer = $RewardAudio
@onready var wrong_answer_audio: AudioStreamPlayer = $WrongAnswerAudio
@onready var game_over_audio: AudioStreamPlayer = $GameOverAudio
@onready var button_click_audio: AudioStreamPlayer = $ButtonClickAudio
@onready var monster_growl_audio: AudioStreamPlayer = $MonsterGrowlAudio
@onready var footsteps_audio: AudioStreamPlayer = $FootstepsAudio
@onready var game_over_ui: Control = $CanvasLayer/Control
@onready var restart_button: Button = $CanvasLayer/Control/Button
@onready var results_box: VBoxContainer = $CanvasLayer/Control/ResultsBox
@onready var final_distance_label: Label = $CanvasLayer/Control/ResultsBox/FinalDistanceLabel
@onready var final_best_label: Label = $CanvasLayer/Control/ResultsBox/FinalBestLabel
@onready var new_record_label: Label = $CanvasLayer/Control/ResultsBox/NewRecordLabel
@onready var score_ui: Control = $CanvasLayer/ScoreUI
@onready var score_container: Container = $CanvasLayer/ScoreUI/ScoreContainer
@onready var distance_label: Label = $CanvasLayer/ScoreUI/ScoreContainer/DistanceLabel
@onready var best_label: Label = $CanvasLayer/ScoreUI/ScoreContainer/BestScoreLabel
@onready var ground: StaticBody2D = $Ground
@onready var ground2: StaticBody2D = $Ground2
@onready var canvas_layer: CanvasLayer = $CanvasLayer
@onready var pause_menu: Control = $CanvasLayer/PauseMenu
@onready var pause_panel: Panel = $CanvasLayer/PauseMenu/Panel
@onready var pause_box: VBoxContainer = $CanvasLayer/PauseMenu/Panel/VBoxContainer
@onready var pause_title: Label = $CanvasLayer/PauseMenu/Panel/VBoxContainer/TitleLabel
@onready var resume_button: Button = $CanvasLayer/PauseMenu/Panel/VBoxContainer/ResumeButton
@onready var quit_button: Button = $CanvasLayer/PauseMenu/Panel/VBoxContainer/QuitButton

var _game_over := false
var _restarting := false

var _growl_wanted := false
var _footsteps_wanted := false

var _bat_activated := false
var _bat_waiting := false
var _bat_spawn_timer := 0.0

var _game_time := 0.0
var _difficulty_level := -1
var _difficulty_base_speed := 250.0

var _boost_time_left := 0.0
var _boost_applied := 0.0
var _slow_time_left := 0.0
var _slow_applied := 0.0
var _shield_time_left := 0.0

var _next_question_in := 0.0
var _question_running := false

var _start_x := 0.0
var _distance := 0
var _best_distance := 0
var _new_record := false


func _ready() -> void:
	_setup_pause()

	if game_over_ui:
		game_over_ui.hide()
	else:
		push_error("Game Over UI not found!")

	player.set_collision_mask_value(SHIELD_COLLISION_LAYER, true)

	monster.caught_player.connect(_on_caught_player)
	bat.connect("player_hit", _on_bat_hit)
	bat.connect("bat_finished", _on_bat_finished)
	restart_button.pressed.connect(_on_restart_pressed)

	math_system.reward_earned.connect(_on_reward_earned)
	math_system.penalty_applied.connect(_on_penalty_applied)

	if monster_growl_audio:
		monster_growl_audio.finished.connect(_on_growl_finished)

	if footsteps_audio:
		footsteps_audio.finished.connect(_on_footsteps_finished)

	_load_best()
	_setup_hud()
	_setup_results()
	_align_ground()

	_start_x = player.global_position.x
	_difficulty_base_speed = player.run_speed

	_apply_difficulty(0)

	_show_distance()
	_show_best()
	_schedule_next_question()


func _process(delta: float) -> void:
	if _game_over or get_tree().paused:
		return

	_update_infinite_ground()
	_update_distance()
	_tick_difficulty(delta)
	_tick_boost(delta)
	_tick_penalty(delta)
	_tick_shield(delta)
	_tick_auto_question(delta)
	_tick_bat_spawning(delta)
	_tick_growl(delta)
	_tick_footsteps()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_if_record()


func _play_sound(audio: AudioStreamPlayer) -> void:
	if audio == null or audio.stream == null:
		return

	audio.play()


func _tick_growl(delta: float) -> void:
	if monster_growl_audio == null or monster_growl_audio.stream == null:
		return

	var distance := absf(player.global_position.x - monster.global_position.x)
	var in_range := distance < growl_max_distance
	var target_db := SILENT_DB

	if in_range:
		var closeness := clampf(
			inverse_lerp(growl_max_distance, growl_min_distance, distance),
			0.0,
			1.0
		)
		target_db = lerpf(growl_quietest_db, growl_loudest_db, pow(closeness, growl_curve))

	_growl_wanted = in_range

	if in_range and not monster_growl_audio.playing:
		monster_growl_audio.volume_db = SILENT_DB
		monster_growl_audio.play()

	if not monster_growl_audio.playing:
		return

	monster_growl_audio.volume_db = move_toward(
		monster_growl_audio.volume_db,
		target_db,
		growl_fade_db_per_second * delta
	)

	if not in_range and monster_growl_audio.volume_db <= SILENT_DB:
		monster_growl_audio.stop()


func _tick_footsteps() -> void:
	if footsteps_audio == null or footsteps_audio.stream == null:
		return

	var should_play: bool = (
		player.is_on_floor()
		and not player.is_crouching
		and not player.is_stopped
		and player.velocity.x > 0.0
	)

	_footsteps_wanted = should_play

	if should_play and not footsteps_audio.playing:
		footsteps_audio.play()
	elif not should_play and footsteps_audio.playing:
		footsteps_audio.stop()


func _stop_loop_audio() -> void:
	_growl_wanted = false
	_footsteps_wanted = false

	if monster_growl_audio:
		monster_growl_audio.stop()

	if footsteps_audio:
		footsteps_audio.stop()


func _on_growl_finished() -> void:
	if _growl_wanted and not _game_over:
		monster_growl_audio.play()


func _on_footsteps_finished() -> void:
	if _footsteps_wanted and not _game_over:
		footsteps_audio.play()


func _load_best() -> void:
	var config := ConfigFile.new()

	if config.load(SAVE_PATH) == OK:
		_best_distance = int(config.get_value(SAVE_SECTION, SAVE_KEY, 0))


func _save_if_record() -> void:
	if not _new_record:
		return

	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value(SAVE_SECTION, SAVE_KEY, _best_distance)
	config.save(SAVE_PATH)


func _setup_hud() -> void:
	if not score_container is HBoxContainer:
		push_warning("ScoreContainer should be an HBoxContainer for the HUD layout to work.")

	score_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	score_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	score_container.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT,
		Control.PRESET_MODE_MINSIZE,
		HUD_MARGIN
	)
	score_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_style_hud_label(distance_label, HORIZONTAL_ALIGNMENT_LEFT, DISTANCE_COLOR)
	_style_hud_label(best_label, HORIZONTAL_ALIGNMENT_RIGHT, BEST_COLOR)


func _style_hud_label(
	label: Label,
	alignment: HorizontalAlignment,
	color: Color
) -> void:
	var bold_font := FontVariation.new()
	bold_font.base_font = label.get_theme_default_font()
	bold_font.variation_embolden = 0.8

	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_override("font", bold_font)
	label.add_theme_font_size_override("font_size", HUD_FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", HUD_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", HUD_OUTLINE_SIZE)


func _setup_results() -> void:
	results_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	results_box.add_theme_constant_override("separation", RESULTS_SEPARATION)

	_style_result_label(final_distance_label, RESULT_DISTANCE_SIZE, DISTANCE_COLOR)
	_style_result_label(final_best_label, RESULT_BEST_SIZE, BEST_COLOR)
	_style_result_label(new_record_label, RESULT_RECORD_SIZE, RECORD_COLOR)

	new_record_label.hide()


func _style_result_label(label: Label, font_size: int, color: Color) -> void:
	var bold_font := FontVariation.new()
	bold_font.base_font = label.get_theme_default_font()
	bold_font.variation_embolden = 0.8

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_override("font", bold_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", HUD_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", HUD_OUTLINE_SIZE)


func _find_heading() -> Label:
	for node in game_over_ui.find_children("*", "Label", true, false):
		var label := node as Label

		if label == null or results_box.is_ancestor_of(label):
			continue

		if label.text.to_upper().contains("GAME OVER"):
			return label

	return null


func _place_results() -> void:
	var heading := _find_heading()
	var movable := heading != null and heading.get_parent() == game_over_ui

	restart_button.custom_minimum_size = GAMEOVER_BUTTON_SIZE

	var results_height := results_box.get_combined_minimum_size().y
	var button_height := maxf(restart_button.size.y, GAMEOVER_BUTTON_SIZE.y)
	var heading_height := 0.0

	if movable:
		heading_height = heading.get_combined_minimum_size().y
	else:
		push_warning("GAME OVER label is missing or not a direct child of the Game Over screen.")

	var block_height := results_height + GAMEOVER_BUTTON_GAP + button_height

	if movable:
		block_height += heading_height + GAMEOVER_TITLE_GAP

	var top := maxf((game_over_ui.size.y - block_height) * GAMEOVER_TOP_RATIO, 24.0)
	var results_top := top

	if movable:
		heading.anchor_left = 0.0
		heading.anchor_right = 1.0
		heading.anchor_top = 0.0
		heading.anchor_bottom = 0.0
		heading.offset_left = 0.0
		heading.offset_right = 0.0
		heading.offset_top = top
		heading.offset_bottom = top + heading_height
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		results_top = top + heading_height + GAMEOVER_TITLE_GAP
	elif heading:
		var heading_bottom := heading.global_position.y + heading.size.y
		results_top = heading_bottom - game_over_ui.global_position.y + RESULTS_GAP

	results_box.anchor_left = 0.0
	results_box.anchor_right = 1.0
	results_box.anchor_top = 0.0
	results_box.anchor_bottom = 0.0
	results_box.offset_left = RESULTS_MARGIN
	results_box.offset_right = -RESULTS_MARGIN
	results_box.offset_top = results_top
	results_box.offset_bottom = results_top + results_height

	var button_top := results_top + results_height + GAMEOVER_BUTTON_GAP
	var half_width := GAMEOVER_BUTTON_SIZE.x * 0.5

	restart_button.anchor_left = 0.5
	restart_button.anchor_right = 0.5
	restart_button.anchor_top = 0.0
	restart_button.anchor_bottom = 0.0
	restart_button.offset_left = -half_width
	restart_button.offset_right = half_width
	restart_button.offset_top = button_top
	restart_button.offset_bottom = button_top + button_height

	if button_top + button_height > game_over_ui.size.y:
		push_warning("Game Over layout is taller than the screen.")


func _find_shape(body: StaticBody2D) -> CollisionShape2D:
	for child in body.get_children():
		if child is CollisionShape2D:
			return child

	return null


func _ground_edges(body: StaticBody2D) -> Vector2:
	var shape_node := _find_shape(body)
	var rect := shape_node.shape as RectangleShape2D
	var half_width := rect.size.x * absf(shape_node.global_scale.x) * 0.5
	var center := shape_node.global_position.x

	return Vector2(center - half_width, center + half_width)


func _align_ground() -> void:
	var gap := _ground_edges(ground).y - _ground_edges(ground2).x
	ground2.global_position.x += gap


func _update_infinite_ground() -> void:
	var first := _ground_edges(ground)
	var second := _ground_edges(ground2)

	if first.x < second.x:
		if player.global_position.x > first.y:
			ground.global_position.x += second.y - first.x
	else:
		if player.global_position.x > second.y:
			ground2.global_position.x += first.y - second.x


func _update_distance() -> void:
	if _game_over:
		return

	var travelled := maxf(player.global_position.x - _start_x, 0.0)
	var meters := int(travelled / pixels_per_meter)

	if meters == _distance:
		return

	_distance = meters
	_show_distance()

	if _distance > _best_distance:
		_best_distance = _distance
		_new_record = true
		_show_best()


func _show_distance() -> void:
	distance_label.text = "DISTANCE: %s m" % _format_number(_distance)


func _show_best() -> void:
	best_label.text = "BEST: %s m" % _format_number(_best_distance)


func _show_results() -> void:
	final_distance_label.text = "FINAL DISTANCE: %s m" % _format_number(_distance)
	final_best_label.text = "BEST: %s m" % _format_number(_best_distance)
	new_record_label.text = "NEW RECORD!"
	new_record_label.visible = _new_record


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


func _input(event: InputEvent) -> void:
	if _game_over:
		return

	var key := event as InputEventKey

	if key == null or not key.pressed or key.echo:
		return

	if key.keycode == KEY_ESCAPE:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_Q and not get_tree().paused:
		math_system.start_question()


func _setup_pause() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for child in get_children():
		child.process_mode = Node.PROCESS_MODE_PAUSABLE

	canvas_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_pause_menu()
	pause_menu.hide()


func _setup_pause_menu() -> void:
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_menu.modulate = Color.WHITE
	pause_menu.self_modulate = Color.WHITE

	var overlay := ColorRect.new()
	overlay.name = "Overlay"
	overlay.color = PAUSE_OVERLAY_COLOR
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu.add_child(overlay)
	pause_menu.move_child(overlay, 0)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var half := PAUSE_PANEL_SIZE * 0.5
	pause_panel.anchor_left = 0.5
	pause_panel.anchor_right = 0.5
	pause_panel.anchor_top = 0.5
	pause_panel.anchor_bottom = 0.5
	pause_panel.offset_left = -half.x
	pause_panel.offset_right = half.x
	pause_panel.offset_top = -half.y
	pause_panel.offset_bottom = half.y
	pause_panel.modulate = Color.WHITE
	pause_panel.self_modulate = Color.WHITE

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PAUSE_PANEL_COLOR
	panel_style.set_corner_radius_all(16)
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(1.0, 1.0, 1.0, 0.25)
	pause_panel.add_theme_stylebox_override("panel", panel_style)

	pause_box.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT,
		Control.PRESET_MODE_MINSIZE,
		PAUSE_PANEL_PADDING
	)
	pause_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_box.add_theme_constant_override("separation", PAUSE_SEPARATION)

	pause_title.text = "PAUSED"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", PAUSE_TITLE_SIZE)
	pause_title.add_theme_color_override("font_color", Color.WHITE)
	pause_title.add_theme_color_override("font_outline_color", HUD_OUTLINE_COLOR)
	pause_title.add_theme_constant_override("outline_size", HUD_OUTLINE_SIZE)

	var pause_restart_button := Button.new()
	pause_restart_button.name = "RestartButton"
	pause_box.add_child(pause_restart_button)
	pause_box.move_child(pause_restart_button, quit_button.get_index())
	pause_restart_button.pressed.connect(_on_pause_restart_pressed)

	_style_pause_button(resume_button, "Resume")
	_style_pause_button(pause_restart_button, "Restart")
	_style_pause_button(quit_button, "Quit")


func _style_pause_button(button: Button, text: String) -> void:
	button.text = text
	button.custom_minimum_size = PAUSE_BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", PAUSE_BUTTON_FONT_SIZE)


func _can_pause() -> bool:
	return not _game_over and not _restarting and not math_system.popup.visible


func _toggle_pause() -> void:
	if get_tree().paused:
		_resume_game()
	elif _can_pause():
		_pause_game()


func _pause_game() -> void:
	get_tree().paused = true
	pause_menu.show()


func _resume_game() -> void:
	get_tree().paused = false
	pause_menu.hide()


func _on_resume_button_pressed() -> void:
	if get_tree().paused:
		_resume_game()


func _on_pause_restart_pressed() -> void:
	if _restarting:
		return

	_restarting = true
	_save_if_record()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_quit_button_pressed() -> void:
	_save_if_record()
	get_tree().paused = false

	if ResourceLoader.exists(MAIN_MENU_SCENE):
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	else:
		get_tree().quit()


func _schedule_next_question() -> void:
	_next_question_in = randf_range(min_question_interval, max_question_interval)


func _tick_auto_question(delta: float) -> void:
	if _game_over:
		return

	if math_system.popup.visible:
		_question_running = true
		return

	if _question_running:
		_question_running = false
		_schedule_next_question()
		return

	_next_question_in -= delta

	if _next_question_in <= 0.0:
		_question_running = true
		math_system.start_question()


func _tick_bat_spawning(delta: float) -> void:
	if _game_over:
		return

	if not _bat_activated:
		var travelled := player.global_position.x - _start_x

		if travelled >= BAT_ACTIVATION_DISTANCE:
			_bat_activated = true
			_spawn_bat()

		return

	if _bat_waiting:
		_bat_spawn_timer -= delta

		if _bat_spawn_timer <= 0.0:
			_bat_waiting = false
			_spawn_bat()


func _spawn_bat() -> void:
	if _game_over:
		return

	bat.call(
		"activate_at",
		player.global_position.x + BAT_SPAWN_DISTANCE
	)


func _on_bat_finished() -> void:
	if _game_over:
		return

	_bat_waiting = true
	_bat_spawn_timer = randf_range(
		BAT_MIN_INTERVAL,
		BAT_MAX_INTERVAL
	)


func _on_bat_hit() -> void:
	if _game_over:
		return

	_on_caught_player()


func _on_caught_player() -> void:
	if _game_over:
		return

	_update_distance()
	_game_over = true

	math_system.cancel_question()
	player.set_physics_process(false)

	_stop_loop_audio()
	reward_audio.stop()
	wrong_answer_audio.stop()
	_play_sound(game_over_audio)

	_save_if_record()
	_show_results()

	results_box.hide()
	game_over_ui.show()

	await get_tree().process_frame

	_place_results()
	results_box.show()


func _on_restart_pressed() -> void:
	if _restarting:
		return

	_restarting = true

	if button_click_audio.stream != null:
		button_click_audio.play()
		await get_tree().create_timer(button_click_audio.stream.get_length(), true, false, true).timeout

	get_tree().reload_current_scene()


func _on_reward_earned(reward: int, duration: float) -> void:
	wrong_answer_audio.stop()
	_play_sound(reward_audio)

	match reward:
		MathQuestionSystem.Reward.SPEED_BOOST:
			_start_boost(duration)

		MathQuestionSystem.Reward.SHIELD:
			_start_shield(duration)

		MathQuestionSystem.Reward.DISTANCE_ADVANTAGE:
			_push_monster_back()


func _on_penalty_applied(_reason: String) -> void:
	reward_audio.stop()
	_play_sound(wrong_answer_audio)
	_start_penalty(PENALTY_DURATION)


func _start_boost(duration: float) -> void:
	if _boost_time_left <= 0.0:
		var speed_before: float = player.run_speed
		player.change_run_speed(BOOST_SPEED_BONUS)
		_boost_applied = player.run_speed - speed_before

	_boost_time_left = maxf(_boost_time_left, duration)


func _tick_boost(delta: float) -> void:
	if _boost_time_left <= 0.0:
		return

	_boost_time_left -= delta

	if _boost_time_left <= 0.0:
		player.change_run_speed(-_boost_applied)
		_boost_applied = 0.0
		_boost_time_left = 0.0


func _start_penalty(duration: float) -> void:
	if _slow_time_left <= 0.0:
		var speed_before: float = player.run_speed
		player.change_run_speed(-PENALTY_SPEED_LOSS)
		_slow_applied = speed_before - player.run_speed

	_slow_time_left = maxf(_slow_time_left, duration)


func _tick_penalty(delta: float) -> void:
	if _slow_time_left <= 0.0:
		return

	_slow_time_left -= delta

	if _slow_time_left <= 0.0:
		player.change_run_speed(_slow_applied)
		_slow_applied = 0.0
		_slow_time_left = 0.0


func _start_shield(duration: float) -> void:
	_shield_time_left = maxf(_shield_time_left, duration)

	player.set_collision_mask_value(SHIELD_COLLISION_LAYER, false)

	player.add_to_group(SHIELD_GROUP)
	player.modulate = SHIELD_TINT


func _tick_shield(delta: float) -> void:
	if _shield_time_left <= 0.0:
		return

	_shield_time_left -= delta

	if _shield_time_left <= 0.0:
		_shield_time_left = 0.0

		player.set_collision_mask_value(SHIELD_COLLISION_LAYER, true)

		player.remove_from_group(SHIELD_GROUP)
		player.modulate = Color.WHITE


func _push_monster_back() -> void:
	monster.global_position.x -= MONSTER_PUSH_DISTANCE


func _tick_difficulty(delta: float) -> void:
	_game_time += delta

	var new_level := 0

	if _game_time >= 60.0:
		new_level = 4
	elif _game_time >= 45.0:
		new_level = 3
	elif _game_time >= 25.0:
		new_level = 2
	elif _game_time >= 15.0:
		new_level = 1

	if new_level != _difficulty_level:
		_apply_difficulty(new_level)


func _apply_difficulty(level: int) -> void:
	var target_speed := 250.0
	var min_gap := 500.0
	var max_gap := 900.0
	var target_bat_speed := 180.0

	match level:
		0:
			target_speed = 250.0
			min_gap = 500.0
			max_gap = 900.0
			target_bat_speed = 180.0

		1:
			target_speed = 275.0
			min_gap = 450.0
			max_gap = 800.0
			target_bat_speed = 210.0

		2:
			target_speed = 310.0
			min_gap = 400.0
			max_gap = 700.0
			target_bat_speed = 240.0

		3:
			target_speed = 350.0
			min_gap = 350.0
			max_gap = 600.0
			target_bat_speed = 270.0

		4:
			target_speed = 400.0
			min_gap = 300.0
			max_gap = 500.0
			target_bat_speed = 310.0

	player.change_run_speed(target_speed - _difficulty_base_speed)
	_difficulty_base_speed = target_speed

	obstacle_spawner.call("set_difficulty_gaps", min_gap, max_gap)
	bat.set("speed", target_bat_speed)

	_difficulty_level = level
