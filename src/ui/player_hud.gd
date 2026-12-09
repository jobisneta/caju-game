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
const TEXTURE_CAIXA = preload("res://assets/art/ui/caixa_dialogo.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")

const DISTANCE_WARNING_SHOW: float = 340.0
const DISTANCE_WARNING_HIDE: float = 300.0

@export var max_health: int = 3
var current_health: int = 3
var current_coins: int = 0

var portrait: TextureRect
var hearts_container: HBoxContainer
var heart_icons: Array[TextureRect] = []
var coin_count_label: Label
var coin_icon: TextureRect
var _pending_coin_arrivals: int = 0
var _coin_pulse_tween: Tween
var _distance_warning_panel: PanelContainer = null
var _distance_warning_label: Label = null
var _distance_warning_active: bool = false
var _distance_warning_pulse_time: float = 0.0

func _ready() -> void:
	layer = 10 # Acima do jogo e câmera, abaixo do tutorial (100)
	
	if not portrait or heart_icons.is_empty():
		_build_ui()
	_ensure_coin_hud()
	_ensure_distance_warning_hud()
	
	_connect_events()
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		set_health(gm.shared_health)
		set_coins(gm.coins)
	else:
		set_health(max_health)
		set_coins(0)

#func _process(delta: float) -> void:
	#_update_distance_warning(delta)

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
	_update_coins_display()

func _update_coins_display() -> void:
	if coin_count_label:
		var displayed: int = maxi(0, current_coins - _pending_coin_arrivals)
		coin_count_label.text = str(displayed)

func play_coin_collect_effect(start_screen_pos: Vector2, texture: Texture2D = null) -> void:
	var root_control: Control = get_node_or_null("HUDControl") as Control
	if not root_control or not coin_icon:
		return

	_pending_coin_arrivals += 1

	var flying := TextureRect.new()
	flying.texture = texture if texture != null else TEXTURE_MOEDA
	flying.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flying.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flying.size = Vector2(10, 10)
	flying.pivot_offset = flying.size * 0.5
	flying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flying.z_index = 20
	root_control.add_child(flying)

	var p0: Vector2 = start_screen_pos - flying.size * 0.5
	var p2: Vector2 = coin_icon.get_global_rect().get_center() - flying.size * 0.5
	var p1: Vector2 = p0.lerp(p2, 0.45) + Vector2(0.0, -16.0)
	flying.position = p0
	flying.scale = Vector2(1.2, 1.2)

	var tween: Tween = flying.create_tween()
	tween.set_parallel(true)
	tween.tween_method(func(t: float) -> void:
		if not is_instance_valid(flying):
			return
		var q0: Vector2 = p0.lerp(p1, t)
		var q1: Vector2 = p1.lerp(p2, t)
		flying.position = q0.lerp(q1, t)
	, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(flying, "scale", Vector2(0.95, 0.95), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(flying):
			flying.queue_free()
		_pending_coin_arrivals = maxi(0, _pending_coin_arrivals - 1)
		_update_coins_display()
		_pulse_coin_icon()
	)

func _pulse_coin_icon() -> void:
	if not coin_icon:
		return
	coin_icon.pivot_offset = coin_icon.size * 0.5
	if _coin_pulse_tween and _coin_pulse_tween.is_valid():
		_coin_pulse_tween.kill()
	coin_icon.scale = Vector2.ONE
	coin_icon.modulate = Color.WHITE

	var default_label_color := Color(1.0, 0.96, 0.85)
	var flash_yellow := Color(1.0, 0.88, 0.12)

	# Overlay aditivo amarelo sobre o ícone para destacar o brilho mesmo em gl_compatibility
	var old_overlay: Node = coin_icon.get_node_or_null("FlashOverlay")
	if old_overlay:
		old_overlay.queue_free()
	var flash_overlay := TextureRect.new()
	flash_overlay.name = "FlashOverlay"
	flash_overlay.texture = coin_icon.texture
	flash_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash_overlay.material = add_mat
	flash_overlay.modulate = Color(1.0, 0.92, 0.20, 0.95)
	coin_icon.add_child(flash_overlay)

	_coin_pulse_tween = create_tween()
	_coin_pulse_tween.set_parallel(true)
	_coin_pulse_tween.tween_property(coin_icon, "scale", Vector2(1.42, 1.42), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if coin_count_label:
		_coin_pulse_tween.tween_method(func(c: Color) -> void:
			coin_count_label.add_theme_color_override("font_color", c)
		, default_label_color, flash_yellow, 0.10)
	_coin_pulse_tween.chain().set_parallel(true)
	_coin_pulse_tween.tween_property(coin_icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_coin_pulse_tween.tween_property(flash_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if coin_count_label:
		_coin_pulse_tween.tween_method(func(c: Color) -> void:
			coin_count_label.add_theme_color_override("font_color", c)
		, flash_yellow, default_label_color, 0.22)
	_coin_pulse_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(flash_overlay):
			flash_overlay.queue_free()
	)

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
			if has_node("/root/GameManager") and GameManager.has_method("get_caju_portrait_texture"):
				set_character_portrait(GameManager.get_caju_portrait_texture())
			else:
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

func _ensure_distance_warning_hud() -> void:
	var root_control: Control = get_node_or_null("HUDControl") as Control
	if not root_control or root_control.get_node_or_null("DistanceWarningCenter"):
		return

	var center := CenterContainer.new()
	center.name = "DistanceWarningCenter"
	center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -26
	center.offset_bottom = -6
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(center)

	_distance_warning_panel = PanelContainer.new()
	_distance_warning_panel.name = "DistanceWarningPanel"
	_distance_warning_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_distance_warning_panel.visible = false
	_distance_warning_panel.modulate.a = 0.0

	var style := StyleBoxTexture.new()
	style.texture = TEXTURE_CAIXA
	style.texture_margin_left = 2
	style.texture_margin_top = 2
	style.texture_margin_right = 2
	style.texture_margin_bottom = 2
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_distance_warning_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_distance_warning_panel)

	_distance_warning_label = Label.new()
	_distance_warning_label.name = "DistanceWarningLabel"
	_distance_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_distance_warning_label.add_theme_font_override("font", FONT)
	_distance_warning_label.add_theme_font_size_override("font_size", 7)
	_distance_warning_label.add_theme_color_override("font_color", Color(0.68, 0.16, 0.10))
	_distance_warning_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_distance_warning_panel.add_child(_distance_warning_label)

func _update_distance_warning(delta: float) -> void:
	if not _distance_warning_panel or not _distance_warning_label:
		return
	if not has_node("/root/GameManager"):
		_distance_warning_panel.visible = false
		return

	var gm = get_node("/root/GameManager")
	var active: CharacterBody2D = gm.active_player
	if not is_instance_valid(active) or gm.players.size() < 2:
		_distance_warning_active = false
		_distance_warning_panel.visible = false
		return

	var farthest_dx: float = 0.0
	var farthest_companion: CharacterBody2D = null
	for p in gm.players:
		if not is_instance_valid(p) or p == active:
			continue
		var dx: float = p.global_position.x - active.global_position.x
		if absf(dx) > absf(farthest_dx):
			farthest_dx = dx
			farthest_companion = p

	var dist: float = absf(farthest_dx)
	if not _distance_warning_active and dist >= DISTANCE_WARNING_SHOW:
		_distance_warning_active = true
		_distance_warning_pulse_time = 0.0
		_distance_warning_panel.visible = true
	elif _distance_warning_active and dist <= DISTANCE_WARNING_HIDE:
		_distance_warning_active = false

	if _distance_warning_active and is_instance_valid(farthest_companion):
		var comp_name: String = "Companheiro"
		if "character_name" in farthest_companion and str(farthest_companion.character_name) != "":
			comp_name = str(farthest_companion.character_name)
		if farthest_dx < 0.0:
			_distance_warning_label.text = "← %s está longe! (TAB)" % comp_name
		else:
			_distance_warning_label.text = "%s está longe! → (TAB)" % comp_name

		_distance_warning_pulse_time += delta
		var target_alpha: float = 0.82 + sin(_distance_warning_pulse_time * 4.5) * 0.16
		_distance_warning_panel.modulate.a = move_toward(_distance_warning_panel.modulate.a, target_alpha, delta * 5.0)
	else:
		if _distance_warning_panel.visible:
			_distance_warning_panel.modulate.a = move_toward(_distance_warning_panel.modulate.a, 0.0, delta * 5.0)
			if _distance_warning_panel.modulate.a <= 0.02:
				_distance_warning_panel.visible = false
