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

@export_group("Limite de Distância")
@export var distancia_aviso_amigo: float = 480.0
@export var pixels_apos_aviso: float = 250.0
@export var histerese_aviso_amigo: float = 30.0

var current_player: CharacterBody2D
var _completed: bool = false
var tody_preso: bool = true
var _caixa_dialogo: CaixaDialogo = null
var _dica_tutorial: DicaTutorial = null
var _corrente_sprite: Node2D = null
var _muro: StaticBody2D = null

var _aviso_distancia_ativo: bool = false
var _distancia_max_permitida: float = 0.0

func _ready() -> void:
	# Executa _physics_process após Caju e Tody para travar o movimento sem trepidação
	process_physics_priority = 10

	_muro = get_node_or_null("Muro") as StaticBody2D
	_corrente_sprite = get_node_or_null("Corrente") as Node2D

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

	# Toca o som de vitória e exibe o aviso na primeira entrada no Quintal (Fase 3)
	if not get_tree().has_meta("vitoria_fase_3"):
		get_tree().set_meta("vitoria_fase_3", true)
		if has_node("SomVitoria"):
			$SomVitoria.play()
		_mostrar_aviso_checkpoint()
	
	# Dispara o diálogo no início da fase do quintal
	call_deferred("iniciar_dialogo_inicial")


func _mostrar_aviso_checkpoint() -> void:
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Novo checkpoint!", KEY_NONE)
		await get_tree().create_timer(3.0).timeout
		if is_instance_valid(_dica_tutorial) and not _aviso_distancia_ativo:
			_dica_tutorial.esconder_dica()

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

## Diálogo automático no início do quintal entre Tody e Caju (dividido em 2 partes com quebra da corrente)
func iniciar_dialogo_inicial() -> void:
	var falas_parte_1: Array[Dictionary] = [
		{
			"personagem": "caju",
			"texto": "Ai... minha cabeça... Acho que eu apaguei depois da queda..."
		},
		{
			"personagem": "tody",
			"texto": "Ei, você tá inteiro? Caiu lá de cima ontem à noite e não se mexeu até agora."
		},
		{
			"personagem": "caju",
			"texto": "Acho que sim..."
		},
		{
			"personagem": "caju",
			"texto": "Espera, você tá todo machucado. O que aconteceu?"
		},
		{
			"personagem": "tody",
			"texto": "Me deixaram preso aqui nessa corrente há dois dias."
		},
		{
			"personagem": "tody",
			"texto": "Tentei forçar pra sair, mas só acabei piorando tudo."
		},
		{
			"personagem": "caju",
			"texto": "Acho que consigo alcançar o fecho e soltar isso pra você. Fica um pouco parado. "
		}
	]

	var falas_parte_2: Array[Dictionary] = [
		{
			"personagem": "tody",
			"texto": "Valeu mesmo... Achei que não ia sair daqui tão cedo. Eu sou o Tody."
		},
		{
			"personagem": "caju",
			"texto": "Não foi nada, mas agora preciso achar um jeito de sair daqui."
		},
		{
			"personagem": "tody",
			"texto": "Os muros são altos demais, mas posso tentar ajudar a empurrar essas caixas jogadas."
		},
		{
			"personagem": "caju",
			"texto": "Então vamos logo. Nem eu nem você temos motivo pra ficar aqui."
		}
	]

	if not _caixa_dialogo:
		return

	if is_instance_valid(caju):
		caju.set_physics_process(false)
		caju.velocity = Vector2.ZERO
		if caju.anim:
			caju.anim.play("idle")

	# Parte 1 do diálogo (falas 1 a 5)
	_caixa_dialogo.iniciar_dialogo(falas_parte_1)
	await _caixa_dialogo.dialogo_finalizado
	if not is_inside_tree():
		return

	# Esconde o diálogo e anima a destruição da corrente com partículas
	_caixa_dialogo.hide()
	await _animar_destruicao_corrente()
	if not is_inside_tree():
		return

	# Parte 2 do diálogo (falas 6 a 8)
	_caixa_dialogo.iniciar_dialogo(falas_parte_2)
	await _caixa_dialogo.dialogo_finalizado
	if not is_inside_tree():
		return

	tody_preso = false
	if is_instance_valid(caju):
		caju.set_physics_process(true)
	if has_node("/root/GameManager") and is_instance_valid(tody):
		GameManager.register_player(tody)
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Aperte TAB para trocar de personagem", KEY_TAB)
		_dica_tutorial.dica_fechada.connect(func() -> void:
			if is_instance_valid(_dica_tutorial) and not _aviso_distancia_ativo:
				_dica_tutorial.mostrar_dica("Aperte P para interagir quando aparecer '!'", KEY_P)
		, CONNECT_ONE_SHOT)

func _animar_destruicao_corrente() -> void:
	var corrente_pos: Vector2 = _corrente_sprite.global_position if is_instance_valid(_corrente_sprite) else (tody.global_position + Vector2(-18.0, 0.0) if is_instance_valid(tody) else Vector2(73.0, 156.0))

	# Caju se aproxima devagar da corrente e dá uma patada para soltar o fecho
	if is_instance_valid(caju):
		var alvo_x: float = corrente_pos.x - 18.0
		if caju.global_position.x < alvo_x - 2.0:
			if caju.anim:
				caju.anim.flip_h = false
				caju.anim.play("walk")
			var walk_tween := create_tween()
			walk_tween.tween_property(caju, "global_position:x", alvo_x, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			await walk_tween.finished
			if not is_inside_tree():
				return

		if caju.anim:
			caju.anim.flip_h = false
			caju.anim.play("idle")
		await get_tree().create_timer(0.15).timeout
		if not is_inside_tree():
			return

		if caju.anim:
			if caju.anim.sprite_frames and caju.anim.sprite_frames.has_animation("interact"):
				caju.anim.play("interact")
		await get_tree().create_timer(0.22).timeout
		if not is_inside_tree():
			return

	# Som e partículas metálicas/faíscas na posição da corrente
	if has_node("/root/GameManager"):
		var audio := AudioStreamPlayer.new()
		audio.stream = preload("res://assets/sounds/som_caixa.mp3")
		audio.bus = &"SFX"
		audio.volume_db = -5.0
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)

	_spawn_corrente_particles(corrente_pos)

	# Destrói a corrente com efeito de tremor + squash/fade
	if is_instance_valid(_corrente_sprite):
		var base_pos: Vector2 = _corrente_sprite.position
		var break_tween := create_tween()
		break_tween.tween_property(_corrente_sprite, "position", base_pos + Vector2(-2.0, 0.0), 0.05)
		break_tween.tween_property(_corrente_sprite, "position", base_pos + Vector2(2.0, 0.0), 0.05)
		break_tween.parallel().tween_property(_corrente_sprite, "scale", Vector2(1.4, 0.3), 0.16)
		break_tween.parallel().tween_property(_corrente_sprite, "modulate:a", 0.0, 0.22)
		await break_tween.finished
		if is_instance_valid(_corrente_sprite):
			_corrente_sprite.queue_free()

	if is_instance_valid(caju) and caju.anim:
		caju.anim.play("idle")

	await get_tree().create_timer(0.65).timeout

func _spawn_corrente_particles(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.name = "CorrenteBreakParticles"
	p.global_position = pos
	p.z_index = 6
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 18
	p.lifetime = 0.50
	p.randomness = 0.35
	p.local_coords = false
	p.direction = Vector2(0.0, -1.0)
	p.spread = 85.0
	p.gravity = Vector2(0.0, 240.0)
	p.initial_velocity_min = 35.0
	p.initial_velocity_max = 85.0
	p.scale_amount_min = 1.4
	p.scale_amount_max = 2.4

	var grad := Gradient.new()
	grad.set_color(0, Color(0.82, 0.84, 0.88, 1.0))
	grad.set_color(1, Color(0.42, 0.44, 0.50, 0.0))
	p.color_ramp = grad

	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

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
	_controlar_distancia_personagens()
	if _is_player_on_top_of_muro(caju) or _is_player_on_top_of_muro(tody):
		_on_level_finished()

func _controlar_distancia_personagens() -> void:
	if _completed:
		return
	if not is_instance_valid(caju) or not is_instance_valid(tody):
		return
	if _caixa_dialogo and _caixa_dialogo.visible:
		return

	var ativo: CharacterBody2D = GameManager.active_player if has_node("/root/GameManager") and GameManager.active_player else current_player
	if not is_instance_valid(ativo) or (ativo != caju and ativo != tody):
		return
	var outro: CharacterBody2D = tody if ativo == caju else caju

	var dx: float = ativo.global_position.x - outro.global_position.x
	var dist_x: float = absf(dx)

	if not _aviso_distancia_ativo:
		if dist_x >= distancia_aviso_amigo:
			_aviso_distancia_ativo = true
			_distancia_max_permitida = dist_x + pixels_apos_aviso
			if _dica_tutorial:
				_dica_tutorial.mostrar_dica("Ei, não deixe seu amigo para trás!", KEY_NONE)
	else:
		if dist_x <= maxf(0.0, distancia_aviso_amigo - histerese_aviso_amigo):
			_aviso_distancia_ativo = false
			if _dica_tutorial:
				_dica_tutorial.esconder_dica()
			return

		if dist_x > _distancia_max_permitida:
			var direcao_afastamento: float = signf(dx)
			if dist_x <= _distancia_max_permitida + 20.0:
				ativo.global_position.x = outro.global_position.x + direcao_afastamento * _distancia_max_permitida
			if signf(ativo.velocity.x) == direcao_afastamento:
				ativo.velocity.x = 0.0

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

	if has_node("/root/GameManager"):
		get_node("/root/GameManager").bank_run_coins_to_global()
	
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
