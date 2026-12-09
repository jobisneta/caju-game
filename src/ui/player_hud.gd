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
const DicaTutorialClass = preload("res://src/ui/dica_tutorial.gd")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")

@export_group("Limite de Distância")
@export var distancia_aviso_amigo: float = 480.0
@export var pixels_apos_aviso: float = 250.0
@export var histerese_aviso_amigo: float = 30.0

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
var _dica_distancia: DicaTutorial = null
var _aviso_distancia_ativo: bool = false
var _distancia_max_permitida: float = 0.0

func _ready() -> void:
	layer = 10 # Acima do jogo e câmera, abaixo do tutorial (100)
	# Executa _physics_process após os personagens para travar o movimento sem trepidação
	process_physics_priority = 10
	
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

func _physics_process(_delta: float) -> void:
	_controlar_distancia_personagens()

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
	if _dica_distancia and is_instance_valid(_dica_distancia):
		return
	_dica_distancia = DicaTutorialClass.new()
	_dica_distancia.name = "DicaDistanciaAmigo"
	_dica_distancia.layer = 92
	add_child(_dica_distancia)

func _is_dialogue_or_ending_active() -> bool:
	var scene: Node = get_tree().current_scene if get_tree() else null
	if not scene:
		return false
	if "_completed" in scene and scene._completed:
		return true
	if "_queda_final_iniciada" in scene and scene._queda_final_iniciada:
		return true
	var caixa: Node = scene.get_node_or_null("CaixaDialogo")
	if not caixa:
		caixa = scene.find_child("CaixaDialogo", true, false)
	if caixa and "visible" in caixa and caixa.visible:
		return true
	return false

func _controlar_distancia_personagens() -> void:
	if not has_node("/root/GameManager"):
		return
	if _is_dialogue_or_ending_active():
		if _aviso_distancia_ativo:
			_aviso_distancia_ativo = false
			if is_instance_valid(_dica_distancia):
				_dica_distancia.esconder_dica()
		return

	var gm = get_node("/root/GameManager")
	var ativo: CharacterBody2D = gm.active_player
	if not is_instance_valid(ativo) or gm.players.size() < 2:
		if _aviso_distancia_ativo:
			_aviso_distancia_ativo = false
			if is_instance_valid(_dica_distancia):
				_dica_distancia.esconder_dica()
		return

	var outro: CharacterBody2D = null
	var dx: float = 0.0
	for p in gm.players:
		if not is_instance_valid(p) or p == ativo:
			continue
		var candidate_dx: float = ativo.global_position.x - p.global_position.x
		if outro == null or absf(candidate_dx) > absf(dx):
			outro = p
			dx = candidate_dx

	if not is_instance_valid(outro):
		return

	var dist_x: float = absf(dx)

	if not _aviso_distancia_ativo:
		if dist_x >= distancia_aviso_amigo:
			_aviso_distancia_ativo = true
			_distancia_max_permitida = dist_x + pixels_apos_aviso
			if is_instance_valid(_dica_distancia):
				_dica_distancia.mostrar_dica("Ei, não deixe seu amigo para trás!", KEY_NONE)
	else:
		if dist_x <= maxf(0.0, distancia_aviso_amigo - histerese_aviso_amigo):
			_aviso_distancia_ativo = false
			if is_instance_valid(_dica_distancia):
				_dica_distancia.esconder_dica()
			return

		if dist_x > _distancia_max_permitida:
			var direcao_afastamento: float = signf(dx)
			# Impede afastar além do limite permitido após o aviso aparecer
			if dist_x <= _distancia_max_permitida + 20.0:
				ativo.global_position.x = outro.global_position.x + direcao_afastamento * _distancia_max_permitida
			if signf(ativo.velocity.x) == direcao_afastamento:
				ativo.velocity.x = 0.0

func ativar_aviso_amigo_area() -> void:
	if _aviso_distancia_ativo or not has_node("/root/GameManager"):
		return
	var gm = get_node("/root/GameManager")
	var ativo: CharacterBody2D = gm.active_player
	if not is_instance_valid(ativo) or gm.players.size() < 2:
		return
	var outro: CharacterBody2D = null
	for p in gm.players:
		if is_instance_valid(p) and p != ativo:
			outro = p
			break
	if not is_instance_valid(outro):
		return
	_aviso_distancia_ativo = true
	var dist_atual: float = absf(ativo.global_position.x - outro.global_position.x)
	_distancia_max_permitida = dist_atual + pixels_apos_aviso
	if is_instance_valid(_dica_distancia):
		_dica_distancia.mostrar_dica("Ei, não deixe seu amigo para trás!", KEY_NONE)
