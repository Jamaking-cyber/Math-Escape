class_name MathQuestionSystem
extends CanvasLayer

enum Reward { SPEED_BOOST, SHIELD, DISTANCE_ADVANTAGE }

signal question_started
signal question_ended
signal reward_earned(reward: Reward, duration: float)
signal penalty_applied(reason: String)

const ANSWER_FONT_SIZE := 40
const ANSWER_HEIGHT := 110.0
const QUESTION_FONT_SIZE := 44
const TIMER_FONT_SIZE := 34
const RESULT_FONT_SIZE := 32
const GOOD_COLOR := Color(0.45, 1.0, 0.45)
const BAD_COLOR := Color(1.0, 0.4, 0.4)
const CORRECT_TINT := Color(0.6, 1.0, 0.6)

@export var time_limit := 5.0
@export var slow_motion_scale := 0.2
@export var result_display_time := 1.5
@export var speed_boost_duration := 5.0
@export var min_shield_duration := 5.0
@export var max_shield_duration := 10.0
@export var panel_size := Vector2(840, 480)

@onready var popup: Control = find_child("PopupContainer", true, false)
@onready var panel: Panel = popup.get_node("Panel")
@onready var content: VBoxContainer = popup.get_node("Panel/Content")
@onready var question_label: Label = popup.get_node("Panel/Content/QuestionLabel")
@onready var timer_label: Label = popup.get_node("Panel/Content/TimerLabel")
@onready var answer_container: HBoxContainer = popup.get_node("Panel/Content/AnswerButtons")
@onready var reward_label: Label = popup.get_node("Panel/Content/RewardLabel")

var _active := false
var _start_time_msec := 0
var _correct_index := 0
var _answer_buttons: Array[Button] = []


func _ready() -> void:
	for child in answer_container.get_children():
		var button := child as Button
		if button == null:
			continue
		button.pressed.connect(_on_answer_pressed.bind(_answer_buttons.size()))
		_answer_buttons.append(button)

	_setup_ui()
	popup.visible = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if not _active:
		return

	var elapsed := (Time.get_ticks_msec() - _start_time_msec) / 1000.0
	var remaining := time_limit - elapsed

	if remaining <= 0.0:
		timer_label.text = "Time: 0.0"
		_finish(false, "timeout")
		return

	timer_label.text = "Time: %.1f" % remaining


func start_question() -> void:
	if _active or popup.visible:
		return

	_active = true

	var question := _generate_question()
	var answer: int = question["answer"]
	var options := _build_options(answer)
	_correct_index = options.find(answer)

	question_label.text = question["text"]
	for i in _answer_buttons.size():
		_answer_buttons[i].text = str(options[i])
		_answer_buttons[i].disabled = false
		_answer_buttons[i].modulate = Color.WHITE

	reward_label.text = ""
	timer_label.text = "Time: %.1f" % time_limit
	popup.visible = true

	Engine.time_scale = slow_motion_scale
	_start_time_msec = Time.get_ticks_msec()
	question_started.emit()


func cancel_question() -> void:
	_active = false
	Engine.time_scale = 1.0
	popup.visible = false


func _setup_ui() -> void:
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE

	panel.custom_minimum_size = panel_size
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	content.add_theme_constant_override("separation", 20)

	answer_container.add_theme_constant_override("separation", 16)

	_style_label(question_label, QUESTION_FONT_SIZE)
	_style_label(timer_label, TIMER_FONT_SIZE)
	_style_label(reward_label, RESULT_FONT_SIZE)
	reward_label.custom_minimum_size = Vector2(0, 120)

	for button in _answer_buttons:
		button.custom_minimum_size = Vector2(0, ANSWER_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", ANSWER_FONT_SIZE)


func _style_label(label: Label, font_size: int) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)


func _generate_question() -> Dictionary:
	var a: int
	var b: int
	var answer: int
	var text: String

	match randi_range(0, 2):
		0:
			a = randi_range(2, 20)
			b = randi_range(2, 20)
			answer = a + b
			text = "%d + %d = ?" % [a, b]
		1:
			a = randi_range(10, 30)
			b = randi_range(2, a)
			answer = a - b
			text = "%d - %d = ?" % [a, b]
		_:
			a = randi_range(2, 9)
			b = randi_range(2, 9)
			answer = a * b
			text = "%d x %d = ?" % [a, b]

	return {"text": text, "answer": answer}


func _build_options(correct: int) -> Array[int]:
	var options: Array[int] = [correct]

	while options.size() < 4:
		var wrong := correct + randi_range(-10, 10)
		if wrong < 0 or options.has(wrong):
			continue
		options.append(wrong)

	options.shuffle()
	return options


func _on_answer_pressed(index: int) -> void:
	if not _active:
		return

	_finish(index == _correct_index, "wrong")


func _finish(correct: bool, reason: String) -> void:
	_active = false
	Engine.time_scale = 1.0

	for button in _answer_buttons:
		button.disabled = true
	_answer_buttons[_correct_index].modulate = CORRECT_TINT

	if correct:
		_give_reward()
	else:
		_give_penalty(reason)

	question_ended.emit()

	await get_tree().create_timer(result_display_time, true, false, true).timeout
	if not _active:
		popup.visible = false


func _give_reward() -> void:
	var reward: Reward = Reward.values().pick_random()

	match reward:
		Reward.SPEED_BOOST:
			_show_result("CORRECT!", "Reward: Speed boost for %d seconds!" % int(speed_boost_duration), GOOD_COLOR)
			reward_earned.emit(reward, speed_boost_duration)
		Reward.SHIELD:
			var duration := roundf(randf_range(min_shield_duration, max_shield_duration))
			_show_result("CORRECT!", "Reward: Shield for %d seconds!" % int(duration), GOOD_COLOR)
			reward_earned.emit(reward, duration)
		Reward.DISTANCE_ADVANTAGE:
			_show_result("CORRECT!", "Reward: Monster pushed far behind!", GOOD_COLOR)
			reward_earned.emit(reward, 0.0)


func _give_penalty(reason: String) -> void:
	var title := "WRONG ANSWER!"
	if reason == "timeout":
		title = "TIME'S UP!"

	_show_result(title, "Penalty: John slows down!", BAD_COLOR)
	penalty_applied.emit(reason)


func _show_result(title: String, detail: String, color: Color) -> void:
	reward_label.text = title + "\n" + detail
	reward_label.add_theme_color_override("font_color", color)
