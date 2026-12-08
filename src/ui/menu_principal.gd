extends Control

## Main Menu Controller for Caju Game.

const TEXTURE_MOEDA = preload("res://assets/art/world/objects/moeda.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")
const MUSICA_MENU = preload("res://assets/sounds/musica_inicial.mp3") 

@onready var botao_continuar: TextureButton = $VBoxContainer/botao_continuar

var _global_coin_label: Label = null

func _ready() -> void:
	if has_node("/root/MusicManager"):
		MusicManager.tocar_musica(MUSICA_MENU)

	# O botão de continuar só aparece se houver um save válido
	if has_node("/root/GameManager"):
		botao_continuar.visible = GameManager.has_save()
	else:
		botao_continuar.visible = false

	var botao_loja: BaseButton = get_node_or_null("VBoxContainer/botao_loja") as BaseButton
	if not botao_loja:
		botao_loja = find_child("botao_loja", true, false) as BaseButton
	if botao_loja:
		if botao_loja.pressed.is_connected(_on_botao_continuar_pressed):
			botao_loja.pressed.disconnect(_on_botao_continuar_pressed)
		if not botao_loja.pressed.is_connected(_on_botao_loja_pressed):
			botao_loja.pressed.connect(_on_botao_loja_pressed)

	_setup_global_coins_ui()
	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.global_coins_updated.is_connected(_on_global_coins_updated):
			bus.global_coins_updated.connect(_on_global_coins_updated)

func _setup_global_coins_ui() -> void:
	var coins_margin := MarginContainer.new()
	coins_margin.name = "GlobalCoinsMargin"
	coins_margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coins_margin.anchor_left = 1.0
	coins_margin.anchor_top = 0.0
	coins_margin.anchor_right = 1.0
	coins_margin.anchor_bottom = 0.0
	coins_margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins_margin.offset_left = -72
	coins_margin.offset_top = 6
	coins_margin.offset_right = -6
	coins_margin.offset_bottom = 22
	coins_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(coins_margin)

	var coins_hbox := HBoxContainer.new()
	coins_hbox.name = "GlobalCoinsHBox"
	coins_hbox.add_theme_constant_override("separation", 3)
	coins_hbox.alignment = BoxContainer.ALIGNMENT_END
	coins_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_margin.add_child(coins_hbox)

	_global_coin_label = Label.new()
	_global_coin_label.name = "GlobalCoinCountLabel"
	var initial_coins: int = GameManager.global_coins if has_node("/root/GameManager") else 0
	_global_coin_label.text = str(initial_coins)
	_global_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_global_coin_label.add_theme_font_override("font", FONT)
	_global_coin_label.add_theme_font_size_override("font_size", 8)
	_global_coin_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	_global_coin_label.add_theme_color_override("font_outline_color", Color(0.12, 0.10, 0.08))
	_global_coin_label.add_theme_constant_override("outline_size", 2)
	_global_coin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_hbox.add_child(_global_coin_label)

	var coin_icon := TextureRect.new()
	coin_icon.name = "GlobalCoinIcon"
	coin_icon.texture = TEXTURE_MOEDA
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(10, 10)
	coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_hbox.add_child(coin_icon)

func _on_global_coins_updated(total_global_coins: int) -> void:
	if _global_coin_label:
		_global_coin_label.text = str(maxi(0, total_global_coins))

func _tocar_click() -> void:
	if has_node("/root/SettingsManager"):
		SettingsManager.play_click_sound()

func _on_botao_novo_pressed() -> void:
	_tocar_click()
	if has_node("/root/MusicManager"):
		MusicManager.parar_musica()
	if has_node("/root/GameManager"):
		GameManager.start_new_game()
	else:
		get_tree().change_scene_to_file("res://src/levels/home/home_1.tscn")

func _on_botao_continuar_pressed() -> void:
	_tocar_click()
	if has_node("/root/MusicManager"):
		MusicManager.parar_musica()
	if has_node("/root/GameManager") and GameManager.has_save():
		GameManager.load_and_continue_game()
	else:
		get_tree().change_scene_to_file("res://src/levels/home/home_1.tscn")

func _on_botao_loja_pressed() -> void:
	_tocar_click()
	get_tree().change_scene_to_file("res://src/ui/tela_loja.tscn")

func _on_botao_opcoes_pressed() -> void:
	_tocar_click()
	get_tree().change_scene_to_file("res://src/ui/tela_configuracoes.tscn")
