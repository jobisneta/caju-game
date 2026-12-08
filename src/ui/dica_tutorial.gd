class_name DicaTutorial
extends CanvasLayer

signal dica_fechada

const FONT_PIXEL = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")
const TEX_CAIXA = preload("res://assets/art/ui/caixa_dialogo.png")
const COR_TEXTO = Color(0.20, 0.18, 0.16)

var _panel: PanelContainer
var _label: Label
var _tween: Tween
var _ativa: bool = false
var _tecla_fechar: Key = KEY_TAB

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_construir_ui()
	hide()

func _construir_ui() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxTexture.new()
	style.texture = TEX_CAIXA
	style.texture_margin_left = 6
	style.texture_margin_top = 6
	style.texture_margin_right = 6
	style.texture_margin_bottom = 6
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", style)

	_label = Label.new()
	_label.add_theme_font_override("font", FONT_PIXEL)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", COR_TEXTO)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_label)

	add_child(_panel)

func mostrar_dica(texto: String, tecla_fechar: Key = KEY_TAB, duracao_auto_fechar: float = 0.0) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	_tecla_fechar = tecla_fechar
	_label.text = texto
	_panel.scale = Vector2.ONE
	_panel.modulate = Color(1, 1, 1, 0)
	show()
	_ativa = true

	await get_tree().process_frame
	if not _ativa:
		return

	var tela: Vector2 = get_viewport().get_visible_rect().size
	var pos_inicial := Vector2((tela.x - _panel.size.x) * 0.5, 18.0)
	var escala_final: float = 0.78
	var pos_topo_centro := Vector2((tela.x - (_panel.size.x * escala_final)) * 0.5, 6.0)

	_panel.position = pos_inicial

	var tempo_centro: float = 2.5 if duracao_auto_fechar <= 0.0 else minf(2.0, duracao_auto_fechar * 0.45)

	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(tempo_centro)
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "position", pos_topo_centro, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, "scale", Vector2(escala_final, escala_final), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, "modulate:a", 0.85, 0.45)

	if duracao_auto_fechar > 0.0:
		var tempo_topo: float = maxf(0.5, duracao_auto_fechar - (0.25 + tempo_centro + 0.45))
		_tween.chain().tween_interval(tempo_topo)
		_tween.chain().tween_callback(esconder_dica)

func esconder_dica() -> void:
	if not _ativa:
		return
	_ativa = false
	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void:
		hide()
		dica_fechada.emit()
	)

func _unhandled_input(event: InputEvent) -> void:
	if not _ativa or _tecla_fechar == KEY_NONE:
		return
	if _tecla_fechar == KEY_TAB:
		if event.is_action_pressed("switch_character") or event.is_action_pressed("ui_focus_next") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
			esconder_dica()
	elif _tecla_fechar == KEY_P:
		if event.is_action_pressed("interact") or event.is_action_pressed("click_p") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P):
			esconder_dica()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == _tecla_fechar:
		esconder_dica()
