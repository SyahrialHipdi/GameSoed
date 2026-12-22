extends CanvasLayer

@export var heart_full: Texture2D
@export var heart_empty: Texture2D
@export var heart_size: Vector2 = Vector2(32, 32)

@onready var hearts_container: HBoxContainer = $HBoxContainer

var _hearts: Array[TextureRect] = []

func setup_hearts(max_hp: int, current_hp: int) -> void:
	for child in hearts_container.get_children():
		child.queue_free()
	_hearts.clear()

	for i in range(max_hp):
		var rect := TextureRect.new()
		rect.custom_minimum_size = heart_size
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hearts_container.add_child(rect)
		_hearts.append(rect)

	update_hearts(current_hp)

func update_hearts(current_hp: int) -> void:
	for i in range(_hearts.size()):
		var is_full := i < current_hp
		_hearts[i].texture = heart_full if is_full else heart_empty
