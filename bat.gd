
extends Area2D

signal player_hit
signal bat_finished

@export var speed := 180.0
@export var despawn_distance := 200.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	animated_sprite.play("fly")

	visible = false
	monitoring = false
	set_physics_process(false)


func activate_at(x_position: float) -> void:
	global_position.x = x_position
	visible = true
	monitoring = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	global_position.x -= speed * delta

	if global_position.x < -despawn_distance:
		deactivate()


func deactivate() -> void:
	set_deferred("monitoring", false)
	visible = false
	set_physics_process(false)
	bat_finished.emit()


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("stop_running"):
		return

	if body.is_in_group("shielded"):
		return

	deactivate()
	player_hit.emit()
