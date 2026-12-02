extends Control

const MUSICA_MENU = preload("res://assets/sounds/musica_inicial.mp3")

func _ready() -> void:
	if has_node("/root/MusicManager"):
		MusicManager.tocar_musica(MUSICA_MENU, -12.0)




func _on_botao_jogar_pressed() -> void:
	if has_node("/root/SettingsManager"):
		SettingsManager.play_click_sound()
	get_tree().change_scene_to_file("res://src/ui/menu_principal.tscn")
