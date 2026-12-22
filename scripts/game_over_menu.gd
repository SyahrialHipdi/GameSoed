extends CanvasLayer

@export var main_menu_scene_path: String = "res://scenes/main_menu.tscn"

@onready var restart_button: Button = $Panel/VBoxContainer/RestartButton
@onready var main_menu_button: Button = $Panel/VBoxContainer/MenuButton

func _ready() -> void:
	# Pastikan menu tetap bisa diklik walau scene tree di-pause
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = true

	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	if ResourceLoader.exists(main_menu_scene_path):
		get_tree().change_scene_to_file(main_menu_scene_path)
	else:
		push_warning("Scene Main Menu tidak ditemukan di: " + main_menu_scene_path)
