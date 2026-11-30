class_name PlayerHUD
extends CanvasLayer

## Player HUD UI for Caju Game.
## Displays character portrait and hearts (health) in top-left corner
## following the design in inspirations/personagem_UI.png.

const TEXTURE_CORACAO_CHEIO = preload("res://assets/art/ui/coracao_cheio.png")
const TEXTURE_CORACAO_VAZIO = preload("res://assets/art/ui/coracao_vazio.png")
const TEXTURE_PORTRAIT_CAJU = preload("res://assets/art/ui/personagem_caju.png")
const TEXTURE_PORTRAIT_KIKI = preload("res://assets/art/ui/personagem_kiki.png")
const TEXTURE_PORTRAIT_TODY = preload("res://assets/art/ui/personagem_tody.png")
const TEXTURE_MOEDA = preload("res://assets/art/world/objects/moeda.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")

@export var max_health: int = 3
var current_health: int = 3
var current_coins: int = 0

var portrait: TextureRect
var hearts_container: HBoxContainer
var heart_icons: Array[TextureRect] = []
var coin_count_label: Label
var coin_icon: TextureRect

func _ready() -> void:
	layer = 10 # Acima do jogo e câmera, abaixo do tutorial (100)
	
	if not portrait or heart_icons.is_empty():
		_build_ui()
	_ensure_coin_hud()
	
	_connect_events()
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		set_health(gm.shared_health)
		set_coins(gm.coins)
	else:
		set_health(max_health)
		set_coins(0)

func _build_ui() -> void:
	if get_node_or_null("HUDControl"):
		_bind_existing_nodes()
		return
		
	var root_control = Control.new()
	root_control.name = "HUDControl"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)
	
	var margin = MarginContainer.new()
	margin.name = "MarginContainer"
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.offset_left = 6
	margin.offset_top = 6
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.name = "HBoxContainer"
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	margin.add_child(hbox)
	
	portrait = TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = TEXTURE_PORTRAIT_CAJU
	portrait.stretch_mode = TextureRect.STRETCH_KEEP
	portrait.custom_minimum_size = Vector2(25, 25)
	hbox.add_child(portrait)
	
	hearts_container = HBoxContainer.new()
	hearts_container.name = "HeartsContainer"
	hearts_container.add_theme_constant_override("separation", 2)
	hearts_container.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(hearts_container)
	
	heart_icons.clear()
	for i in range(max_health):
		var heart = TextureRect.new()
		heart.name = "Heart%d" % (i + 1)
		heart.texture = TEXTURE_CORACAO_CHEIO
		heart.stretch_mode = TextureRect.STRETCH_KEEP
		heart.custom_minimum_size = Vector2(16, 16)
		hearts_container.add_child(heart)
		heart_icons.append(heart)

func _bind_existing_nodes() -> void:
	portrait = get_node_or_null("HUDControl/MarginContainer/HBoxContainer/Portrait")
	hearts_container = get_node_or_null("HUDControl/MarginContainer/HBoxContainer/HeartsContainer")
	heart_icons.clear()
	if hearts_container:
		for child in hearts_container.get_children():
			if child is TextureRect:
				heart_icons.append(child)

func _ensure_coin_hud() -> void:
	var root_control: Control = get_node_or_null("HUDControl") as Control
	if not root_control:
		return

	var existing_label: Label = root_control.get_node_or_null("CoinsMargin/CoinsHBox/CoinCountLabel") as Label
	var existing_icon: TextureRect = root_control.get_node_or_null("CoinsMargin/CoinsHBox/CoinIcon") as TextureRect
	if existing_label and existing_icon:
		coin_count_label = existing_label
		coin_icon = existing_icon
		return

	var coins_margin := MarginContainer.new()
	coins_margin.name = "CoinsMargin"
	coins_margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coins_margin.anchor_left = 1.0
	coins_margin.anchor_top = 0.0
	coins_margin.anchor_right = 1.0
	coins_margin.anchor_bottom = 0.0
	coins_margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins_margin.offset_left = -64
	coins_margin.offset_top = 25
	coins_margin.offset_right = -6
	coins_margin.offset_bottom = 41
	coins_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(coins_margin)

	var coins_hbox := HBoxContainer.new()
	coins_hbox.name = "CoinsHBox"
	coins_hbox.add_theme_constant_override("separation", 3)
	coins_hbox.alignment = BoxContainer.ALIGNMENT_END
	coins_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_margin.add_child(coins_hbox)

	coin_count_label = Label.new()
	coin_count_label.name = "CoinCountLabel"
	coin_count_label.text = str(current_coins)
	coin_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_count_label.add_theme_font_override("font", FONT)
	coin_count_label.add_theme_font_size_override("font_size", 8)
	coin_count_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	coin_count_label.add_theme_color_override("font_outline_color", Color(0.12, 0.10, 0.08))
	coin_count_label.add_theme_constant_override("outline_size", 2)
	coin_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_hbox.add_child(coin_count_label)

	coin_icon = TextureRect.new()
	coin_icon.name = "CoinIcon"
	coin_icon.texture = TEXTURE_MOEDA
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(10, 10)
	coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_hbox.add_child(coin_icon)

func _connect_events() -> void:
	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.player_swapped.is_connected(_on_player_swapped):
			bus.player_swapped.connect(_on_player_swapped)
		if not bus.player_health_changed.is_connected(_on_player_health_changed):
			bus.player_health_changed.connect(_on_player_health_changed)
		if not bus.coins_updated.is_connected(_on_coins_updated):
			bus.coins_updated.connect(_on_coins_updated)

func set_health(val: int) -> void:
	current_health = clampi(val, 0, max_health)
	_update_hearts_display()

func set_coins(val: int) -> void:
	current_coins = maxi(0, val)
	if coin_count_label:
		coin_count_label.text = str(current_coins)

func take_damage(amount: int = 1) -> void:
	set_health(current_health - amount)

func heal(amount: int = 1) -> void:
	set_health(current_health + amount)

func set_character_portrait(texture: Texture2D) -> void:
	if portrait and texture:
		portrait.texture = texture

func update_for_player(player: CharacterBody2D) -> void:
	if not player:
		return
	if has_node("/root/GameManager"):
		set_health(get_node("/root/GameManager").shared_health)
	elif "current_health" in player:
		set_health(player.current_health)
	
	if "portrait_texture" in player and player.portrait_texture != null:
		set_character_portrait(player.portrait_texture)
	elif "character_id" in player:
		if player.character_id == "caju":
			set_character_portrait(TEXTURE_PORTRAIT_CAJU)
		elif player.character_id == "kiki":
			set_character_portrait(TEXTURE_PORTRAIT_KIKI)
		elif player.character_id == "tody":
			set_character_portrait(TEXTURE_PORTRAIT_TODY)

func _update_hearts_display() -> void:
	for i in range(heart_icons.size()):
		if i < current_health:
			heart_icons[i].texture = TEXTURE_CORACAO_CHEIO
		else:
			heart_icons[i].texture = TEXTURE_CORACAO_VAZIO

func _on_player_swapped(active_player: CharacterBody2D) -> void:
	update_for_player(active_player)

func _on_player_health_changed(_player: CharacterBody2D, new_health: int, _max_h: int) -> void:
	set_health(new_health)

func _on_coins_updated(total_coins: int) -> void:
	set_coins(total_coins)
