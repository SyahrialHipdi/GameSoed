extends Node2D

@onready var victory_ui: CanvasLayer = $VictoryUI
@onready var enemy: CharacterBody2D = $Enemy



func _ready() -> void:
	victory_ui.visible = false
	enemy.died.connect(_on_enemy_died)


func _on_enemy_died() -> void:
	victory_ui.visible = true
	get_tree().paused = true


func _on_restart_button_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
