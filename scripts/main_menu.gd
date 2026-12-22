extends Control

# Kamu bisa memilih file scene level langsung dari Inspector
@export_file("*.tscn") var level_scene: String


func _on_play_button_pressed() -> void:
	if level_scene != "":
		get_tree().paused = false
		get_tree().change_scene_to_file(level_scene)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
