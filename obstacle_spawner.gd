
extends Node2D

@export var obstacle_scene: PackedScene
@export var player: CharacterBody2D
@export var first_obstacle: StaticBody2D
@export var min_gap := 500.0
@export var max_gap := 900.0
@export var spawn_distance_ahead := 1400.0

var _next_spawn_x := 0.0
var _ground_y := 0.0


func _ready() -> void:
	if first_obstacle == null:
		push_error("First obstacle is not assigned!")
		return

	_ground_y = first_obstacle.global_position.y
	_next_spawn_x = first_obstacle.global_position.x + _random_gap()


func _process(_delta: float) -> void:
	if player == null or obstacle_scene == null:
		return

	_spawn_ahead()


func _spawn_ahead() -> void:
	var spawn_limit := player.global_position.x + spawn_distance_ahead

	while _next_spawn_x < spawn_limit:
		_spawn_obstacle(_next_spawn_x)
		_next_spawn_x += _random_gap()


func _spawn_obstacle(x: float) -> void:
	var obstacle := obstacle_scene.instantiate() as StaticBody2D

	if obstacle == null:
		push_error("Obstacle scene root must be StaticBody2D!")
		return

	add_child(obstacle)
	obstacle.global_position = Vector2(x, _ground_y)


func set_difficulty_gaps(new_min: float, new_max: float) -> void:
	min_gap = new_min
	max_gap = new_max


func _random_gap() -> float:
	return randf_range(min_gap, max_gap)
