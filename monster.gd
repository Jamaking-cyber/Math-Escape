
extends Area2D

signal caught_player

@onready var player: CharacterBody2D = get_parent().get_node("Player")
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

@export var normal_speed := 250.0

var _game_over := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	animated_sprite.play("run")


func _physics_process(delta: float) -> void:
	if _game_over or player == null:
		return

	global_position.x += normal_speed * delta


func _on_body_entered(body: Node2D) -> void:
	if _game_over or body != player:
		return

	_game_over = true
	caught_player.emit()
