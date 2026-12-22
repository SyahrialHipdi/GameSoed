extends Area2D

@export var game_over_menu_scene: PackedScene
@export var slow_mo_scale: float = 0.5

@onready var timer: Timer = $Timer

var _is_triggered: bool = false

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if timer != null and not timer.timeout.is_connected(_on_timer_timeout):
		timer.timeout.connect(_on_timer_timeout)

func _on_body_entered(body: Node2D) -> void:
	if _is_triggered:
		return
	if not body.is_in_group("player"):
		return

	_is_triggered = true
	print("DIED")

	Engine.time_scale = slow_mo_scale

	var shape := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)

	# Sinkronkan status mati di player jika method-nya ada
	if "is_dead" in body:
		body.is_dead = true
	if "velocity" in body:
		body.velocity = Vector2.ZERO

	if timer != null:
		timer.start()
	else:
		_on_timer_timeout()

func _on_timer_timeout() -> void:
	Engine.time_scale = 1.0

	if game_over_menu_scene == null:
		push_warning("game_over_menu_scene belum diisi di Inspector Killzone!")
		return

	# Cegah memunculkan menu dua kali jika player sudah memunculkannya
	if get_tree().current_scene.find_child("GameOverMenu", true, false) != null:
		get_tree().paused = true
		return

	var menu := game_over_menu_scene.instantiate()
	get_tree().current_scene.add_child(menu)
	get_tree().paused = true
