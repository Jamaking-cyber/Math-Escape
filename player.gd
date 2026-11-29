extends CharacterBody2D

const JUMP_VELOCITY := -650.0
const GRAVITY := 1200.0
const CROUCH_SCALE := 0.5
const MIN_RUN_SPEED := 100.0
const AIR_SPEED_MULTIPLIER := 1.25

@export var run_speed := 250.0

@onready var animated_sprite: AnimatedSprite2D = _find_animated_sprite()
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var camera: Camera2D = get_node_or_null("Camera2D")

var is_crouching := false
var is_stopped := false

var _jump_requested := false
var _camera_y := 0.0
var _shape: RectangleShape2D
var _standing_height: float
var _standing_shape_y: float


func _ready() -> void:
	var old_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if old_sprite:
		old_sprite.hide()

	if animated_sprite == null:
		push_error("Player has no AnimatedSprite2D child.")

	_shape = (collision_shape.shape as RectangleShape2D).duplicate()
	collision_shape.shape = _shape

	_standing_height = _shape.size.y
	_standing_shape_y = collision_shape.position.y

	if camera:
		_camera_y = camera.global_position.y
		camera.top_level = true
		camera.global_position = Vector2(global_position.x, _camera_y)

	_update_animation()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_jump_requested = true


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	apply_running()
	handle_jump()
	handle_crouch()

	move_and_slide()

	update_camera()
	_update_animation()


func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0


func apply_running() -> void:
	if is_stopped:
		velocity.x = 0.0
	elif is_on_floor():
		velocity.x = run_speed
	else:
		velocity.x = run_speed * AIR_SPEED_MULTIPLIER


func set_run_speed(value: float) -> void:
	run_speed = maxf(value, MIN_RUN_SPEED)


func change_run_speed(amount: float) -> void:
	set_run_speed(run_speed + amount)


func stop_running() -> void:
	is_stopped = true


func handle_jump() -> void:
	if _jump_requested and is_on_floor() and not is_stopped:
		velocity.y = JUMP_VELOCITY

	_jump_requested = false


func handle_crouch() -> void:
	var wants_to_crouch := Input.is_action_pressed("ui_down")

	if wants_to_crouch != is_crouching:
		set_crouching(wants_to_crouch)


func set_crouching(value: bool) -> void:
	is_crouching = value

	var scale_factor := CROUCH_SCALE if value else 1.0
	var new_height := _standing_height * scale_factor
	var offset := (_standing_height - new_height) / 2.0

	_shape.size.y = new_height
	collision_shape.position.y = _standing_shape_y + offset


func update_camera() -> void:
	if camera:
		camera.global_position = Vector2(global_position.x, _camera_y)


func set_shield_active(active: bool) -> void:
	if active:
		set_collision_mask_value(2, false)
	else:
		set_collision_mask_value(2, true)


func _find_animated_sprite() -> AnimatedSprite2D:
	for node in find_children("*", "AnimatedSprite2D", true, false):
		return node as AnimatedSprite2D

	return null


func _update_animation() -> void:
	if animated_sprite == null:
		return

	if not is_on_floor():
		if velocity.y < 0.0:
			_play("jump")
		else:
			_play("fall")
	elif is_crouching:
		_play("crouch")
	elif is_stopped or velocity.x == 0.0:
		_play("idle")
	else:
		_play("run")


func _play(animation_name: StringName) -> void:
	if animated_sprite.sprite_frames == null:
		return

	if not animated_sprite.sprite_frames.has_animation(animation_name):
		return

	if animated_sprite.animation != animation_name or not animated_sprite.is_playing():
		animated_sprite.play(animation_name)
