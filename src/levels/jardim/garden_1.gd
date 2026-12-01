class_name LevelJardim
extends Node2D

## Garden level controller for Caju Game (garden_1.tscn).
## Environment: Garden / Day (Caju & Tody Co-op).
## Features pushable crate puzzles and character switching.
## Transitions back to Main Menu upon completion.

const TutorialPopupClass = preload("res://src/ui/tutorial_popup.gd")
const PlayerHUDClass = preload("res://src/ui/player_hud.gd")
const CaixaDialogoClass = preload("res://src/ui/caixa_dialogo.tscn")
const PushableBoxScene: PackedScene = preload("res://src/entities/items/box/pushable_box.tscn")
const DicaTutorialClass = preload("res://src/ui/dica_tutorial.gd")
const BRIGHTEN_SHADER: Shader = preload("res://src/shaders/brighten_sprite.gdshader")

const CAMERA_LIMIT_RIGHT: int = 2898

@export var caju: CharacterBody2D
@export var tody: CharacterBody2D

var current_player: CharacterBody2D
var _completed: bool = false
var tody_preso: bool = true
var _caixa_dialogo: CaixaDialogo = null
var _dica_tutorial: DicaTutorial = null
var _corrente_sprite: Node2D = null
var _muro: StaticBody2D = null

func _ready() -> void:
	_muro = get_node_or_null("Muro") as StaticBody2D

	# Localiza o personagem na cena
	if has_node("Caju"):
		caju = get_node("Caju")
		caju.set_camera_limits(0, CAMERA_LIMIT_RIGHT, 0, 180)
	else:
		push_error("LevelJardim: Caju não foi encontrado!")
	
	if has_node("Tody"):
		tody = get_node("Tody")
		tody.set_camera_limits(0, CAMERA_LIMIT_RIGHT, 0, 180)
		if tody.anim:
			tody.anim.flip_h = true
	else:
		push_error("LevelJardim: Tody não foi encontrado!")

	# Define o Caju como ativo inicial
	current_player = caju
	if caju and caju.has_method("make_active"):
		caju.make_active()
	
	if tody and tody.has_method("make_inactive"):
		tody.make_inactive()
		
	# Tody começa preso até o diálogo inicial soltá-lo
	if has_node("/root/GameManager") and tody:
		GameManager.players.erase(tody)
		GameManager.clean_invalid_players()
		
	# Instancia o popup de tutorial e HUD
	_setup_tutorial_popup()
	_setup_player_hud()
	_dica_tutorial = DicaTutorialClass.new()
	add_child(_dica_tutorial)
	_setup_dialogo()
	_setup_crate_link()
	
	# Dispara o diálogo no início da fase do quintal
	call_deferred("iniciar_dialogo_inicial")

func _setup_crate_link() -> void:
	var caixa1: Node = get_node_or_null("Plataformas/CaixaPos1")
	var caixa2: StaticBody2D = get_node_or_null("Plataformas/CaixaPos2") as StaticBody2D
	if caixa1 and caixa2:
		if "target_box" in caixa1:
			caixa1.target_box = caixa2
		if "requires_right_side" in caixa1:
			caixa1.requires_right_side = false
		if "requires_left_side" in caixa1:
			caixa1.requires_left_side = true
		if "allowed_character_id" in caixa1:
			caixa1.allowed_character_id = "caju"
		if "spawn_scene_on_land" in caixa1:
			caixa1.spawn_scene_on_land = PushableBoxScene

	var caixa3: Node = get_node_or_null("Plataformas/CaixaPos3")
	var caixa4: StaticBody2D = get_node_or_null("Plataformas/CaixaPos4") as StaticBody2D
	var caixa5: StaticBody2D = get_node_or_null("Plataformas/CaixaPos5") as StaticBody2D
	if caixa3 and caixa4:
		if "target_box" in caixa3:
			caixa3.target_box = caixa4
		if "requires_right_side" in caixa3:
			caixa3.requires_right_side = false
		if "requires_left_side" in caixa3:
			caixa3.requires_left_side = true
		if "allowed_character_id" in caixa3:
			caixa3.allowed_character_id = "caju"
		if "spawn_scene_on_land" in caixa3:
			caixa3.spawn_scene_on_land = null

	if caixa4 and caixa5:
		if "target_box" in caixa4:
			caixa4.target_box = caixa5
		if "requires_right_side" in caixa4:
			caixa4.requires_right_side = true
		if "requires_left_side" in caixa4:
			caixa4.requires_left_side = false
		if "allowed_character_id" in caixa4:
			caixa4.allowed_character_id = "caju"
		if "spawn_scene_on_land" in caixa4:
			caixa4.spawn_scene_on_land = PushableBoxScene

func _setup_dialogo() -> void:
	if not has_node("CaixaDialogo"):
		_caixa_dialogo = CaixaDialogoClass.instantiate()
		_caixa_dialogo.name = "CaixaDialogo"
		add_child(_caixa_dialogo)
	else:
		_caixa_dialogo = get_node("CaixaDialogo")

## Diálogo automático no início do quintal entre Tody e Caju
func iniciar_dialogo_inicial() -> void:
	var falas: Array[Dictionary] = [
		{
			"personagem": "tody",
			"texto": "Au au! Caju! Que bom que você acordou! Você desmaiou por muito tempo..."
		},
		{
			"personagem": "caju",
			"texto": "Aíi..."
		},
		{
			"personagem": "caju",
			"texto": "Tody! O que aconteceu com você? Por que você está preso nessa corrente?!"
		},
		{
			"personagem": "tody",
			"texto": "O humano me acorrentou aqui fora... Não consigo sair daqui..."
		},
		{
			"personagem": "caju",
			"texto": "Não se preocupe, amigão! Minhas garras conseguem soltar o fecho dessa corrente num instante."
		},
		{
			"personagem": "tody",
			"texto": "Muito obrigado, Caju!"
		},
		{
			"personagem": "caju",
			"texto": "Vamos logo! achar uma saída daqui!"
		},
		{
			"personagem": "tody",
			"texto": "Certo! Esse quintal tem muitas caixas, posso te ajudar a empurra-las!"
		}
	]
	
	if _caixa_dialogo:
		_caixa_dialogo.iniciar_dialogo(falas)
		_caixa_dialogo.dialogo_finalizado.connect(func():
			tody_preso = false
			if is_instance_valid(_corrente_sprite):
				_corrente_sprite.queue_free()
			if has_node("/root/GameManager") and is_instance_valid(tody):
				GameManager.register_player(tody)
			if _dica_tutorial:
				_dica_tutorial.mostrar_dica("Aperte TAB para trocar de personagem")
		, CONNECT_ONE_SHOT)

func _setup_tutorial_popup() -> void:
	if not has_node("TutorialPopup"):
		var popup = TutorialPopupClass.new()
		popup.name = "TutorialPopup"
		add_child(popup)
		popup.call_deferred("_hide_tutorial")

func _setup_player_hud() -> void:
	if not has_node("PlayerHUD"):
		var hud = PlayerHUDClass.new()
		hud.name = "PlayerHUD"
		add_child(hud)

func _physics_process(_delta: float) -> void:
	if _completed:
		return
	if _is_player_on_top_of_muro(caju) or _is_player_on_top_of_muro(tody):
		_on_level_finished()

func _is_player_on_top_of_muro(player: CharacterBody2D) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(_muro):
		return false
	if not player.is_on_floor():
		return false

	var muro_rect: Rect2 = _get_body_rect(_muro)
	var p_rect: Rect2 = _get_body_rect(player)
	var overlaps_x: bool = p_rect.end.x > muro_rect.position.x + 2.0 and p_rect.position.x < muro_rect.end.x - 2.0
	var on_top_y: bool = absf(p_rect.end.y - muro_rect.position.y) <= 6.0
	return overlaps_x and on_top_y

func _get_body_rect(body: CollisionObject2D) -> Rect2:
	var col: CollisionShape2D = body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(body.global_position - Vector2(16.0, 16.0), Vector2(32.0, 32.0))

func _on_level_finished() -> void:
	if _completed:
		return
	_completed = true
	print("Parabéns! Jogo concluído com sucesso! Retornando ao Menu Principal...")
	
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").level_completed.emit()
		
	await get_tree().create_timer(0.4).timeout
	get_tree().change_scene_to_file("res://src/ui/menu_principal.tscn")

func _unhandled_input(event: InputEvent) -> void:
	# Fallback local se GameManager não estiver presente
	if not has_node("/root/GameManager"):
		if not tody_preso and (event.is_action_pressed("switch_character") or event.is_action_pressed("ui_focus_next")):
			switch_character()

func switch_character() -> void:
	if tody_preso:
		return
	if caju and tody:
		if current_player == caju:
			caju.make_inactive()
			tody.make_active()
			current_player = tody
		else:
			tody.make_inactive()
			caju.make_active()
			current_player = caju
