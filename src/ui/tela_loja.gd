extends Control

## Tela de Loja de Skins do Caju.
## Permite comprar skins usando moedas globais (GameManager.global_coins)
## e alternar entre as skins adquiridas com persistência em user://profile.cfg.

const FUNDO_ANIMADO_SCENE = preload("res://src/ui/fundo_menu_animado.tscn")
const TEXTURE_CAIXA = preload("res://assets/art/ui/caixa_dialogo.png")
const TEXTURE_FUNDO_BOTAO = preload("res://assets/art/ui/fundo_botao.png")
const TEXTURE_VOLTAR = preload("res://assets/art/ui/botao_voltar.png")
const TEXTURE_VOLTAR_PRESSED = preload("res://assets/art/ui/pressed_voltar.png")
const TEXTURE_MOEDA = preload("res://assets/art/world/objects/moeda.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")
const SOM_COMPRA = preload("res://assets/sounds/pickup.mp3")

const CARDS_PER_VIEW: int = 3

var _coins_label: Label = null
var _cards_container: HBoxContainer = null
var _btn_prev: Button = null
var _btn_next: Button = null
var _feedback_label: Label = null
var _feedback_tween: Tween = null
var _preview_atlases: Array[AtlasTexture] = []
var _preview_timer: float = 0.0
var _preview_frame: int = 0
var _scroll_index: int = 0

func _ready() -> void:
	_build_ui()
	_refresh_shop()

	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.global_coins_updated.is_connected(_on_global_coins_updated):
			bus.global_coins_updated.connect(_on_global_coins_updated)
		if bus.has_signal("skin_changed") and not bus.skin_changed.is_connected(_on_skin_changed):
			bus.skin_changed.connect(_on_skin_changed)

func _process(delta: float) -> void:
	if _preview_atlases.is_empty():
		return
	_preview_timer += delta
	if _preview_timer >= 0.28:
		_preview_timer = 0.0
		_preview_frame = (_preview_frame + 1) % 4
		for atlas in _preview_atlases:
			if is_instance_valid(atlas) and atlas.atlas:
				var max_y: int = maxi(0, atlas.atlas.get_height() - 32)
				var frame_y: int = mini(_preview_frame * 32, max_y)
				atlas.region = Rect2(0, frame_y, 32, 32)

func _build_ui() -> void:
	# Fundo 2D animado (sem Caju caminhando para não competir com os cards)
	var bg := FUNDO_ANIMADO_SCENE.instantiate() as FundoMenuAnimado
	bg.name = "Fundo"
	bg.show_caju = false
	add_child(bg)

	# Escurecimento sutil para destacar os cards
	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.color = Color(0.08, 0.06, 0.05, 0.28)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# Título no topo com botões secretos nas letras "L" (resetar skins) e "S" (+10 moedas)
	var title_center := CenterContainer.new()
	title_center.name = "TituloCenter"
	title_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_center.offset_top = 6
	title_center.offset_bottom = 24
	title_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_center)

	var title_hbox := HBoxContainer.new()
	title_hbox.name = "TituloLoja"
	title_hbox.add_theme_constant_override("separation", 0)
	title_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	title_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_center.add_child(title_hbox)

	var btn_secret_l := _create_secret_title_letter("L")
	btn_secret_l.pressed.connect(_on_secret_reset_skins_pressed)
	title_hbox.add_child(btn_secret_l)

	var title_mid := Label.new()
	title_mid.text = "OJA DE SKIN"
	title_mid.add_theme_font_override("font", FONT)
	title_mid.add_theme_font_size_override("font_size", 11)
	title_mid.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	title_mid.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.08))
	title_mid.add_theme_constant_override("outline_size", 3)
	title_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_hbox.add_child(title_mid)

	var btn_secret_s := _create_secret_title_letter("S")
	btn_secret_s.pressed.connect(_on_secret_add_coins_pressed)
	title_hbox.add_child(btn_secret_s)

	# Contador de moedas globais no canto superior direito
	var coins_margin := MarginContainer.new()
	coins_margin.name = "GlobalCoinsMargin"
	coins_margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coins_margin.anchor_left = 1.0
	coins_margin.anchor_right = 1.0
	coins_margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins_margin.offset_left = -76
	coins_margin.offset_top = 6
	coins_margin.offset_right = -6
	coins_margin.offset_bottom = 22
	coins_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(coins_margin)

	var coins_hbox := HBoxContainer.new()
	coins_hbox.add_theme_constant_override("separation", 3)
	coins_hbox.alignment = BoxContainer.ALIGNMENT_END
	coins_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_margin.add_child(coins_hbox)

	_coins_label = Label.new()
	_coins_label.name = "GlobalCoinCountLabel"
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_override("font", FONT)
	_coins_label.add_theme_font_size_override("font_size", 8)
	_coins_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	_coins_label.add_theme_color_override("font_outline_color", Color(0.12, 0.10, 0.08))
	_coins_label.add_theme_constant_override("outline_size", 2)
	coins_hbox.add_child(_coins_label)

	var coin_icon := TextureRect.new()
	coin_icon.texture = TEXTURE_MOEDA
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(10, 10)
	coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coins_hbox.add_child(coin_icon)

	# Área central com carrossel (setas < > + 3 cards visíveis)
	var center := CenterContainer.new()
	center.name = "CardsCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 24
	center.offset_bottom = -38
	add_child(center)

	var carousel_row := HBoxContainer.new()
	carousel_row.name = "CarouselRow"
	carousel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	carousel_row.add_theme_constant_override("separation", 5)
	center.add_child(carousel_row)

	_btn_prev = _create_nav_button("<")
	_btn_prev.pressed.connect(_on_prev_pressed)
	carousel_row.add_child(_btn_prev)

	_cards_container = HBoxContainer.new()
	_cards_container.name = "CardsContainer"
	_cards_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_container.add_theme_constant_override("separation", 6)
	carousel_row.add_child(_cards_container)

	_btn_next = _create_nav_button(">")
	_btn_next.pressed.connect(_on_next_pressed)
	carousel_row.add_child(_btn_next)

	# Feedback rápido (ex: Moedas insuficientes / Skin comprada)
	_feedback_label = Label.new()
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_feedback_label.offset_top = -40
	_feedback_label.offset_bottom = -26
	_feedback_label.add_theme_font_override("font", FONT)
	_feedback_label.add_theme_font_size_override("font_size", 7)
	_feedback_label.add_theme_color_override("font_outline_color", Color(0.12, 0.10, 0.08))
	_feedback_label.add_theme_constant_override("outline_size", 2)
	_feedback_label.modulate.a = 0.0
	add_child(_feedback_label)

	# Botão Voltar no rodapé
	var footer := CenterContainer.new()
	footer.name = "FooterCenter"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -26
	footer.offset_bottom = -4
	add_child(footer)

	var btn_voltar := TextureButton.new()
	btn_voltar.name = "BotaoVoltar"
	btn_voltar.texture_normal = TEXTURE_VOLTAR
	btn_voltar.texture_pressed = TEXTURE_VOLTAR_PRESSED
	btn_voltar.texture_hover = TEXTURE_VOLTAR_PRESSED
	btn_voltar.pressed.connect(_on_voltar_pressed)
	footer.add_child(btn_voltar)

func _create_nav_button(symbol: String) -> Button:
	var btn := Button.new()
	btn.text = symbol
	btn.custom_minimum_size = Vector2(18, 28)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 9)
	btn.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10))
	btn.add_theme_color_override("font_hover_color", Color(0.14, 0.08, 0.04))
	btn.add_theme_color_override("font_pressed_color", Color(0.35, 0.22, 0.12))
	btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.30, 0.25, 0.45))
	_apply_button_style(btn)
	return btn

func _on_prev_pressed() -> void:
	_tocar_click()
	_scroll_index = maxi(0, _scroll_index - 1)
	_rebuild_cards()

func _on_next_pressed() -> void:
	_tocar_click()
	if not has_node("/root/GameManager"):
		return
	var max_start: int = maxi(0, GameManager.CAJU_SKINS.size() - CARDS_PER_VIEW)
	_scroll_index = mini(max_start, _scroll_index + 1)
	_rebuild_cards()

func _refresh_shop() -> void:
	_update_coins_label()
	_rebuild_cards()

func _update_coins_label() -> void:
	if not _coins_label:
		return
	var total: int = GameManager.global_coins if has_node("/root/GameManager") else 0
	_coins_label.text = str(maxi(0, total))

func _rebuild_cards() -> void:
	if not _cards_container:
		return
	for child in _cards_container.get_children():
		child.queue_free()
	_preview_atlases.clear()

	if not has_node("/root/GameManager"):
		return

	var total_skins: int = GameManager.CAJU_SKINS.size()
	var max_start: int = maxi(0, total_skins - CARDS_PER_VIEW)
	_scroll_index = clampi(_scroll_index, 0, max_start)

	var end_index: int = mini(total_skins, _scroll_index + CARDS_PER_VIEW)
	for i in range(_scroll_index, end_index):
		var card := _create_skin_card(GameManager.CAJU_SKINS[i])
		_cards_container.add_child(card)

	var needs_nav: bool = total_skins > CARDS_PER_VIEW
	if _btn_prev:
		_btn_prev.visible = needs_nav
		_btn_prev.disabled = _scroll_index <= 0
	if _btn_next:
		_btn_next.visible = needs_nav
		_btn_next.disabled = _scroll_index >= max_start

func _create_skin_card(skin: Dictionary) -> PanelContainer:
	var skin_id: String = str(skin.get("id", "default"))
	var skin_name: String = str(skin.get("name", "Skin"))
	var price: int = int(skin.get("price", 0))
	var is_owned: bool = GameManager.is_skin_owned(skin_id)
	var is_equipped: bool = GameManager.equipped_skin == skin_id

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(78, 98)
	var style := StyleBoxTexture.new()
	style.texture = TEXTURE_CAIXA
	style.texture_margin_left = 8
	style.texture_margin_top = 8
	style.texture_margin_right = 8
	style.texture_margin_bottom = 8
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	if is_equipped:
		style.modulate_color = Color(1.0, 0.98, 0.86)
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	# Preview animado do Caju
	var preview_rect := TextureRect.new()
	preview_rect.custom_minimum_size = Vector2(36, 36)
	preview_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var preview_path: String = str(skin.get("preview_texture", "res://assets/art/characters/caju/caju_idle.png"))
	if ResourceLoader.exists(preview_path):
		var sheet: Resource = load(preview_path)
		if sheet is Texture2D:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet as Texture2D
			atlas.region = Rect2(0, 0, 32, 32)
			preview_rect.texture = atlas
			_preview_atlases.append(atlas)
	vbox.add_child(preview_rect)

	# Nome da skin
	var name_label := Label.new()
	name_label.text = skin_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10))
	vbox.add_child(name_label)

	# Preço ou status de posse
	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 3)
	vbox.add_child(status_row)

	if is_owned:
		var owned_label := Label.new()
		owned_label.text = "Em uso" if is_equipped else "Adquirida"
		owned_label.add_theme_font_override("font", FONT)
		owned_label.add_theme_font_size_override("font_size", 6)
		owned_label.add_theme_color_override("font_color", Color(0.18, 0.48, 0.22) if is_equipped else Color(0.38, 0.30, 0.24))
		status_row.add_child(owned_label)
	else:
		var price_icon := TextureRect.new()
		price_icon.texture = TEXTURE_MOEDA
		price_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		price_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		price_icon.custom_minimum_size = Vector2(8, 8)
		price_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_row.add_child(price_icon)

		var price_label := Label.new()
		price_label.text = str(price)
		price_label.add_theme_font_override("font", FONT)
		price_label.add_theme_font_size_override("font_size", 7)
		var can_afford: bool = GameManager.global_coins >= price
		price_label.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10) if can_afford else Color(0.75, 0.18, 0.15))
		status_row.add_child(price_label)

	# Botão de ação (Comprar / Equipar / Equipado)
	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(68, 18)
	action_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	action_btn.add_theme_font_override("font", FONT)
	action_btn.add_theme_font_size_override("font_size", 7)
	action_btn.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10))
	action_btn.add_theme_color_override("font_hover_color", Color(0.14, 0.08, 0.04))
	action_btn.add_theme_color_override("font_pressed_color", Color(0.35, 0.22, 0.12))
	action_btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.30, 0.25, 0.85))
	_apply_button_style(action_btn)

	if is_equipped:
		action_btn.text = "Equipado"
		action_btn.disabled = true
	elif is_owned:
		action_btn.text = "Equipar"
		action_btn.pressed.connect(func() -> void: _on_equip_pressed(skin_id, skin_name))
	else:
		action_btn.text = "Comprar"
		action_btn.pressed.connect(func() -> void: _on_buy_pressed(skin_id, skin_name))

	vbox.add_child(action_btn)
	return panel

func _apply_button_style(btn: Button) -> void:
	var btn_normal := StyleBoxTexture.new()
	btn_normal.texture = TEXTURE_FUNDO_BOTAO
	btn_normal.texture_margin_left = 6
	btn_normal.texture_margin_top = 4
	btn_normal.texture_margin_right = 6
	btn_normal.texture_margin_bottom = 4

	var btn_hover := btn_normal.duplicate() as StyleBoxTexture
	btn_hover.modulate_color = Color(1.08, 1.05, 1.0)

	var btn_pressed := btn_normal.duplicate() as StyleBoxTexture
	btn_pressed.modulate_color = Color(0.88, 0.85, 0.82)

	var btn_disabled := btn_normal.duplicate() as StyleBoxTexture
	btn_disabled.modulate_color = Color(0.82, 0.82, 0.78, 0.85)

	btn.add_theme_stylebox_override("normal", btn_normal)
	btn.add_theme_stylebox_override("hover", btn_hover)
	btn.add_theme_stylebox_override("pressed", btn_pressed)
	btn.add_theme_stylebox_override("disabled", btn_disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _on_buy_pressed(skin_id: String, skin_name: String) -> void:
	if not has_node("/root/GameManager"):
		return
	if GameManager.buy_skin(skin_id):
		_play_sfx(SOM_COMPRA)
		_show_feedback("Skin '%s' comprada e equipada!" % skin_name, Color(0.65, 1.0, 0.65))
		_refresh_shop()
	else:
		_tocar_click()
		_show_feedback("Moedas insuficientes!", Color(1.0, 0.50, 0.45))

func _on_equip_pressed(skin_id: String, skin_name: String) -> void:
	_tocar_click()
	if has_node("/root/GameManager") and GameManager.equip_skin(skin_id):
		_show_feedback("Skin '%s' equipada!" % skin_name, Color(1.0, 0.94, 0.65))
		_refresh_shop()

func _show_feedback(msg: String, color: Color) -> void:
	if not _feedback_label:
		return
	_feedback_label.text = msg
	_feedback_label.add_theme_color_override("font_color", color)
	_feedback_label.modulate.a = 1.0
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(1.6)
	_feedback_tween.tween_property(_feedback_label, "modulate:a", 0.0, 0.35)

func _on_global_coins_updated(_total: int) -> void:
	_refresh_shop()

func _on_skin_changed(_skin_id: String) -> void:
	_rebuild_cards()

func _tocar_click() -> void:
	if has_node("/root/SettingsManager"):
		SettingsManager.play_click_sound()

func _play_sfx(stream: AudioStream) -> void:
	if not stream:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

func _on_voltar_pressed() -> void:
	_tocar_click()
	get_tree().change_scene_to_file("res://src/ui/menu_principal.tscn")

func _create_secret_title_letter(letter: String) -> Button:
	var btn := Button.new()
	btn.text = letter
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 11)
	var title_color := Color(1.0, 0.96, 0.85)
	btn.add_theme_color_override("font_color", title_color)
	btn.add_theme_color_override("font_hover_color", title_color)
	btn.add_theme_color_override("font_pressed_color", title_color)
	btn.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.08))
	btn.add_theme_constant_override("outline_size", 3)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 0
	empty.content_margin_right = 0
	empty.content_margin_top = 0
	empty.content_margin_bottom = 0
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	return btn

func _on_secret_reset_skins_pressed() -> void:
	if has_node("/root/GameManager"):
		GameManager.reset_skins()
		_tocar_click()
		_show_feedback("Skins resetadas para a Clássica!", Color(1.0, 0.85, 0.55))
		_refresh_shop()

func _on_secret_add_coins_pressed() -> void:
	if has_node("/root/GameManager"):
		GameManager.add_global_coins(10)
		_play_sfx(SOM_COMPRA)
		_show_feedback("+10 moedas adicionadas!", Color(1.0, 0.92, 0.40))
		_refresh_shop()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_voltar_pressed()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("left"):
		if _btn_prev and _btn_prev.visible and not _btn_prev.disabled:
			_on_prev_pressed()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("right"):
		if _btn_next and _btn_next.visible and not _btn_next.disabled:
			_on_next_pressed()
