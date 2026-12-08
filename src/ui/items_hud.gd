class_name ItemsHUD
extends CanvasLayer

## Items HUD UI for Caju Game.
## Displays stage collection goals below PlayerHUD
## following the design in inspirations/itens_HUD.png.

const DEFAULT_ITEM_TEXTURE = preload("res://assets/art/world/objects/bottle.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")
const FONT_NUMEROS = preload("res://assets/art/ui/PressStart2P-Regular.ttf")

@export var total_items: int = 1
@export var current_items: int = 0
@export var prompt_text: String = "Colete os seus pertences:"

var label_prompt: Label
var item_icon: TextureRect
var label_count: Label
var _is_flashing: bool = false
var _pending_item_arrivals: int = 0
var _item_pulse_tween: Tween


func _ready() -> void:
	layer = 10 # Mesma camada da PlayerHUD
	
	_build_ui()
	_connect_events()
	_update_display()

func _build_ui() -> void:
	# Se já existe o RootControl, apenas fazemos o bind e garantimos os estilos
	if get_node_or_null("RootControl"):
		_bind_existing_nodes_and_styles()
		return

	var root_control = Control.new()
	root_control.name = "RootControl"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	var margin = MarginContainer.new()
	margin.name = "MarginContainer"
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.offset_left = 6
	margin.offset_top = 34
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(margin)

	var vbox = VBoxContainer.new()
	vbox.name = "VBoxContainer"
	vbox.add_theme_constant_override("separation", 2)
	margin.add_child(vbox)

	label_prompt = Label.new()
	label_prompt.name = "LabelPrompt"
	label_prompt.text = prompt_text
	label_prompt.add_theme_font_override("font", FONT) # <--- Fonte aplicada
	label_prompt.add_theme_font_size_override("font_size", 7)
	label_prompt.add_theme_color_override("font_color", Color(0.12, 0.10, 0.08))
	vbox.add_child(label_prompt)

	var hbox = HBoxContainer.new()
	hbox.name = "ItemRow"
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	vbox.add_child(hbox)

	item_icon = TextureRect.new()
	item_icon.name = "ItemIcon"
	item_icon.texture = DEFAULT_ITEM_TEXTURE
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	item_icon.custom_minimum_size = Vector2(10, 16)
	hbox.add_child(item_icon)

	label_count = Label.new()
	label_count.name = "LabelCount"
	label_count.text = "%d / %d" % [current_items, total_items]
	label_count.add_theme_font_override("font", FONT_NUMEROS)
	label_count.add_theme_font_size_override("font_size", 5)
	label_count.add_theme_color_override("font_color", Color(0.12, 0.10, 0.08))
	hbox.add_child(label_count)

func _bind_existing_nodes_and_styles() -> void:
	label_prompt = get_node_or_null("RootControl/MarginContainer/VBoxContainer/LabelPrompt")
	item_icon = get_node_or_null("RootControl/MarginContainer/VBoxContainer/ItemRow/ItemIcon")
	label_count = get_node_or_null("RootControl/MarginContainer/VBoxContainer/ItemRow/LabelCount")
	
	# Garante que a fonte seja injetada mesmo se os nós já existiam na cena
	if label_prompt:
		label_prompt.text = prompt_text
		label_prompt.add_theme_font_override("font", FONT)
		label_prompt.add_theme_font_size_override("font_size", 7)
		label_prompt.add_theme_color_override("font_color", Color(0.12, 0.10, 0.08))
		
	if label_count:
		label_count.add_theme_font_override("font", FONT_NUMEROS)
		label_count.add_theme_font_size_override("font_size", 5)
		label_count.add_theme_color_override("font_color", Color(0.12, 0.10, 0.08))

func _connect_events() -> void:
	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.level_items_updated.is_connected(_on_level_items_updated):
			bus.level_items_updated.connect(_on_level_items_updated)

func setup(total: int, current: int = 0, custom_icon: Texture2D = null, custom_prompt: String = "", show_icon: bool = true) -> void:
	total_items = total
	current_items = current
	if label_prompt and custom_prompt != "":
		prompt_text = custom_prompt
		label_prompt.text = custom_prompt
	if item_icon:
		item_icon.visible = show_icon
		if custom_icon:
			item_icon.texture = custom_icon
	_update_display()

func set_items_count(collected: int, total: int) -> void:
	current_items = collected
	total_items = total
	_update_display()

func _update_display() -> void:
	if label_count:
		var displayed: int = maxi(0, current_items - _pending_item_arrivals)
		label_count.text = "%d / %d" % [displayed, total_items]

func play_item_collect_effect(start_screen_pos: Vector2, texture: Texture2D = null) -> void:
	var root_control: Control = get_node_or_null("RootControl") as Control
	if not root_control or not item_icon:
		return

	_pending_item_arrivals += 1

	var flying := TextureRect.new()
	flying.texture = texture if texture != null else item_icon.texture
	flying.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flying.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flying.size = Vector2(maxf(12.0, item_icon.size.x), maxf(12.0, item_icon.size.y))
	flying.pivot_offset = flying.size * 0.5
	flying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flying.z_index = 20
	root_control.add_child(flying)

	var p0: Vector2 = start_screen_pos - flying.size * 0.5
	var p2: Vector2 = item_icon.get_global_rect().get_center() - flying.size * 0.5
	var p1: Vector2 = p0.lerp(p2, 0.45) + Vector2(0.0, -18.0)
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
	, 0.0, 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(flying, "scale", Vector2(0.95, 0.95), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(flying):
			flying.queue_free()
		_pending_item_arrivals = maxi(0, _pending_item_arrivals - 1)
		_update_display()
		_pulse_item_icon()
	)

func _pulse_item_icon() -> void:
	if not item_icon:
		return
	item_icon.pivot_offset = item_icon.size * 0.5
	if _item_pulse_tween and _item_pulse_tween.is_valid():
		_item_pulse_tween.kill()
	item_icon.scale = Vector2.ONE
	item_icon.modulate = Color.WHITE

	var default_label_color := Color(0.12, 0.10, 0.08)
	var flash_yellow := Color(1.0, 0.85, 0.10)

	# Overlay aditivo amarelo sobre o ícone para destacar o brilho mesmo em gl_compatibility
	var old_overlay: Node = item_icon.get_node_or_null("FlashOverlay")
	if old_overlay:
		old_overlay.queue_free()
	var flash_overlay := TextureRect.new()
	flash_overlay.name = "FlashOverlay"
	flash_overlay.texture = item_icon.texture
	flash_overlay.stretch_mode = item_icon.stretch_mode
	flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash_overlay.material = add_mat
	flash_overlay.modulate = Color(1.0, 0.92, 0.20, 0.95)
	item_icon.add_child(flash_overlay)

	_item_pulse_tween = create_tween()
	_item_pulse_tween.set_parallel(true)
	_item_pulse_tween.tween_property(item_icon, "scale", Vector2(1.42, 1.42), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if label_count:
		_item_pulse_tween.tween_method(func(c: Color) -> void:
			label_count.add_theme_color_override("font_color", c)
		, default_label_color, flash_yellow, 0.10)
	_item_pulse_tween.chain().set_parallel(true)
	_item_pulse_tween.tween_property(item_icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_item_pulse_tween.tween_property(flash_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if label_count:
		_item_pulse_tween.tween_method(func(c: Color) -> void:
			label_count.add_theme_color_override("font_color", c)
		, flash_yellow, default_label_color, 0.22)
	_item_pulse_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(flash_overlay):
			flash_overlay.queue_free()
	)

func _on_level_items_updated(collected: int, total: int) -> void:
	set_items_count(collected, total)

func flash_warning() -> void:
	if _is_flashing or not label_prompt or not label_count:
		return
	_is_flashing = true
	var alert_color = Color(0.85, 0.15, 0.15)
	var default_color = Color(0.12, 0.10, 0.08)

	var tween = create_tween()
	tween.tween_method(func(c): label_prompt.add_theme_color_override("font_color", c), default_color, alert_color, 0.15)
	tween.parallel().tween_method(func(c): label_count.add_theme_color_override("font_color", c), default_color, alert_color, 0.15)
	tween.parallel().tween_property(item_icon, "modulate", alert_color, 0.15)
	tween.tween_method(func(c): label_prompt.add_theme_color_override("font_color", c), alert_color, default_color, 0.25)
	tween.parallel().tween_method(func(c): label_count.add_theme_color_override("font_color", c), alert_color, default_color, 0.25)
	tween.parallel().tween_property(item_icon, "modulate", Color.WHITE, 0.25)
	tween.finished.connect(func(): _is_flashing = false)
