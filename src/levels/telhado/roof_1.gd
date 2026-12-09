class_name LevelTelhado
extends Node2D


const TutorialPopupClass = preload("res://src/ui/tutorial_popup.gd")
const PlayerHUDClass = preload("res://src/ui/player_hud.gd")
const CaixaDialogoClass = preload("res://src/ui/caixa_dialogo.tscn")

@onready var filtro_escuro: CanvasModulate = $FiltroEscuro
@onready var luz_caju: PointLight2D = $Caju/VisaoIluminada

const VISAO_CAJU := Color(0.08, 0.09, 0.16, 1.0) # Visão escura do Caju (apenas ao redor da luz)
const VISAO_KIKI := Color(0.65, 0.72, 0.88, 1.0) # Visão noturna ampla da Kiki
const ENERGIA_LUZ_CAJU: float = 0.9

const EXIT_X_THRESHOLD: float = 4650.0
const CAMERA_LIMIT_LEFT: int = 0
const CAMERA_LIMIT_RIGHT: int = 4750
const CAMERA_LIMIT_TOP: int = -250
const CAMERA_LIMIT_BOTTOM: int = 180

@export var caju: CharacterBody2D
@export var kiki: CharacterBody2D

var current_player: CharacterBody2D
var _completed: bool = false
var _caixa_dialogo: CaixaDialogo = null
var _dialogo_kiki_iniciado: bool = false

const DicaTutorialClass = preload("res://src/ui/dica_tutorial.gd")
var _dica_tutorial: DicaTutorial = null

var _dialogo_mae_iniciado: bool = false
var _etapa_dica_mae: int = 0 # 0: inativo | 1: chamar mãe | 3: soltar galho

const ItemsHUDClass = preload("res://src/ui/items_hud.gd")
const MAX_CHAMADOS_MAE: int = 5

var _items_hud: ItemsHUD = null
var _chamados_mae_usados: int = 0
var _pode_chamar_mae: bool = false
var _queda_final_iniciada: bool = false
var _kiki_liberada: bool = false

@export_group("Limite de Distância")
@export var distancia_aviso_amigo: float = 480.0
@export var pixels_apos_aviso: float = 250.0
@export var histerese_aviso_amigo: float = 30.0

var _aviso_distancia_ativo: bool = false
var _distancia_max_permitida: float = 0.0


func _ready() -> void:
	# Executa _physics_process após Caju e Kiki para travar o movimento sem trepidação
	process_physics_priority = 10
	# Localiza o Caju na cena
	if has_node("Caju"):
		caju = get_node("Caju")
		caju.set_camera_limits(CAMERA_LIMIT_LEFT, CAMERA_LIMIT_RIGHT, CAMERA_LIMIT_TOP, CAMERA_LIMIT_BOTTOM)
		caju.can_push_crates = true
		for filho in $Caju.get_children():
			if filho is PointLight2D:
				luz_caju = filho
				break
	else:
		push_error("LevelTelhado: Caju não foi encontrado!")
	
	# Localiza a Kiki na cena
	if has_node("Kiki"):
		kiki = get_node("Kiki")
		kiki.set_camera_limits(CAMERA_LIMIT_LEFT, CAMERA_LIMIT_RIGHT, CAMERA_LIMIT_TOP, CAMERA_LIMIT_BOTTOM)
	else:
		push_error("LevelTelhado: Kiki não foi encontrada!")

	# Caju começa como o ativo inicial
	current_player = caju
	if caju and caju.has_method("make_active"):
		caju.make_active()
	
	if kiki and kiki.has_method("make_inactive"):
		kiki.make_inactive()

	# Impede troca de personagem até Caju se encontrar com Kiki
	if has_node("/root/GameManager") and kiki:
		GameManager.players.erase(kiki)
		GameManager.clean_invalid_players()
		
	# Instancia o popup de tutorial e HUD (escondido até o diálogo da mãe)
	_items_hud = ItemsHUDClass.new()
	add_child(_items_hud)
	_items_hud.setup(MAX_CHAMADOS_MAE, 0, null, "Chamados da mãe:", false)
	_items_hud.hide()

	_setup_tutorial_popup()
	_setup_player_hud()
	_setup_falling_leaves()
	_dica_tutorial = DicaTutorialClass.new()
	add_child(_dica_tutorial)
	_setup_dialogo()

	# Toca o som de vitória e exibe o aviso na primeira entrada no Telhado (Fase 2)
	if not get_tree().has_meta("vitoria_fase_2"):
		get_tree().set_meta("vitoria_fase_2", true)
		if has_node("SomVitoria"):
			$SomVitoria.play()
		_mostrar_aviso_checkpoint()
	
	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.player_swapped.is_connected(_on_player_swapped):
			bus.player_swapped.connect(_on_player_swapped)
			
	_atualizar_visao(caju, true)
	
	await get_tree().create_timer(0.6).timeout
	iniciar_dialogo_inicial()
	
	_setup_detector_kiki()

var _folhas_fundo: CPUParticles2D = null
var _folhas_frente: CPUParticles2D = null

func _setup_falling_leaves() -> void:
	if has_node("FolhasFundo"):
		return

	# Pequena folha em pixel art (4x3)
	var img := Image.create(4, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var leaf_dark := Color(0.10, 0.16, 0.13, 0.92)
	var leaf_mid := Color(0.17, 0.26, 0.20, 0.92)
	img.set_pixel(1, 0, leaf_mid)
	img.set_pixel(2, 0, leaf_dark)
	img.set_pixel(0, 1, leaf_dark)
	img.set_pixel(1, 1, leaf_mid)
	img.set_pixel(2, 1, leaf_dark)
	img.set_pixel(3, 1, leaf_dark)
	img.set_pixel(1, 2, leaf_dark)
	img.set_pixel(2, 2, leaf_dark)
	var leaf_tex := ImageTexture.create_from_image(img)

	# Camada do fundo (atrás dos personagens e plataformas, menores e mais lentas)
	_folhas_fundo = _create_leaf_emitter("FolhasFundo", leaf_tex, -1, 10, 0.75, 1.05, 10.0, 18.0, 0.65)
	add_child(_folhas_fundo)

	# Camada da frente (na frente dos personagens, ligeiramente maiores e mais rápidas)
	_folhas_frente = _create_leaf_emitter("FolhasFrente", leaf_tex, 8, 8, 1.05, 1.45, 16.0, 28.0, 0.88)
	add_child(_folhas_frente)

	_update_leaf_emitters_position()

func _create_leaf_emitter(node_name: String, tex: Texture2D, z_idx: int, amount: int, min_scale: float, max_scale: float, min_vel: float, max_vel: float, max_alpha: float) -> CPUParticles2D:
	var leaves := CPUParticles2D.new()
	leaves.name = node_name
	leaves.texture = tex
	leaves.z_index = z_idx
	leaves.local_coords = false
	leaves.amount = amount
	leaves.lifetime = 7.0
	leaves.preprocess = 5.5
	leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	leaves.emission_rect_extents = Vector2(220.0, 8.0)
	leaves.direction = Vector2(-0.55, 1.0)
	leaves.spread = 22.0
	leaves.gravity = Vector2(-5.0, 11.0)
	leaves.initial_velocity_min = min_vel
	leaves.initial_velocity_max = max_vel
	leaves.angular_velocity_min = -85.0
	leaves.angular_velocity_max = 85.0
	leaves.scale_amount_min = min_scale
	leaves.scale_amount_max = max_scale

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	leaves.material = mat

	var grad := Gradient.new()
	grad.add_point(0.0, Color(1.0, 1.0, 1.0, 0.0))
	grad.add_point(0.12, Color(1.0, 1.0, 1.0, max_alpha))
	grad.add_point(0.85, Color(0.85, 0.90, 0.88, max_alpha * 0.85))
	grad.add_point(1.0, Color(0.80, 0.85, 0.85, 0.0))
	leaves.color_ramp = grad
	return leaves

func _update_leaf_emitters_position() -> void:
	var active_cam: Camera2D = get_viewport().get_camera_2d()
	var center: Vector2 = active_cam.get_screen_center_position() if is_instance_valid(active_cam) else Vector2(160.0, 90.0)
	# Emite novas folhas acima da tela atual; como local_coords = false, as folhas já no ar não sobem com o pulo
	var emitter_pos := Vector2(center.x + 40.0, center.y - 105.0)
	if is_instance_valid(_folhas_fundo):
		_folhas_fundo.global_position = emitter_pos
	if is_instance_valid(_folhas_frente):
		_folhas_frente.global_position = emitter_pos

func _process(_delta: float) -> void:
	_update_leaf_emitters_position()


func _mostrar_aviso_checkpoint() -> void:
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Novo checkpoint", KEY_NONE)
		await get_tree().create_timer(3.0).timeout
		if is_instance_valid(_dica_tutorial):
			_dica_tutorial.esconder_dica()

func _setup_detector_kiki() -> void:
	if not is_instance_valid(kiki):
		return
	var detector := Area2D.new()
	detector.name = "DetectorCaju"
	detector.collision_layer = 0
	detector.collision_mask = 255
	
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 28)
	shape.shape = rect
	
	detector.add_child(shape)
	kiki.add_child(detector)
	detector.body_entered.connect(_on_detector_kiki_body_entered.bind(detector))


func _on_detector_kiki_body_entered(body: Node2D, detector: Area2D) -> void:
	if _dialogo_kiki_iniciado or body != caju:
		return
	_dialogo_kiki_iniciado = true
	detector.set_deferred("monitoring", false)
	iniciar_dialogo_kiki()


func _setup_dialogo() -> void:
	if not _caixa_dialogo:
		_caixa_dialogo = CaixaDialogoClass.instantiate()
		_caixa_dialogo.name = "CaixaDialogo"
		if _caixa_dialogo is CanvasLayer:
			add_child(_caixa_dialogo)
		else:
			var camada := CanvasLayer.new()
			camada.name = "CamadaDialogo"
			camada.layer = 10
			add_child(camada)
			camada.add_child(_caixa_dialogo)


## Diálogo automático no início do telhado
func iniciar_dialogo_inicial() -> void:
	var falas: Array[Dictionary] = [
		{
			"personagem": "caju",
			"texto": "Os prédios daqui são bem mais altos do que pareciam pela TV. Dizem que gatos caem de pé, mas eu que não quero testar."
		},
		{
			"personagem": "caju",
			"texto": "Espero encontrar um lugar bom para morar pela vizinhança."
		}
	]

	if _caixa_dialogo:
		if is_instance_valid(caju):
			caju.set_physics_process(false)
			caju.velocity = Vector2.ZERO
			if caju.anim:
				caju.anim.play("idle")

		_caixa_dialogo.iniciar_dialogo(falas)
		_manter_camera_ativa(caju)
		
		await _caixa_dialogo.dialogo_finalizado
		
		if is_instance_valid(caju):
			caju.set_physics_process(true)


## Diálogo quando chegam no abismo longo — libera a habilidade da mãe só aqui
func iniciar_dialogo_mae_kiki() -> void:
	var jogador_ativo: CharacterBody2D = GameManager.active_player if has_node("/root/GameManager") and GameManager.active_player else current_player
	if is_instance_valid(jogador_ativo):
		jogador_ativo.set_physics_process(false)
		jogador_ativo.velocity = Vector2.ZERO
		if jogador_ativo.anim:
			jogador_ativo.anim.play("idle")

	var falas: Array[Dictionary] = [
		{
			"personagem": "kiki",
			"texto": "Esse espaço é longo demais... mesmo planando, é difícil atravessar."
		},
		{
			"personagem": "kiki",
			"texto": "Quando encontro distâncias muito longas assim, eu chamo a minha mãe para ajudar. Ela aparece algumas vezes por noite."
		}
	]

	if _caixa_dialogo:
		_caixa_dialogo.iniciar_dialogo(falas)
		_manter_camera_ativa(jogador_ativo)
		await _caixa_dialogo.dialogo_finalizado

	if is_instance_valid(jogador_ativo):
		jogador_ativo.set_physics_process(true)

	# Libera os chamados e mostra o HUD somente agora
	_pode_chamar_mae = true
	if _items_hud:
		_items_hud.show()

	# 1º aviso: chamar a mãe da Kiki
	_etapa_dica_mae = 1
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Com a Kiki selecionada, aperte P para chamar a mãe dela", KEY_NONE)


const GALHO_FINAL_BLOCK_MARGIN_X: float = 200.0

func tentar_consumir_chamado_mae() -> bool:
	if not _pode_chamar_mae or _queda_final_iniciada:
		return false

	if _caixa_dialogo and _caixa_dialogo.visible:
		return false

	if is_instance_valid(kiki):
		var galho_final: Node2D = get_node_or_null("arvore_final/galho_final") as Node2D
		var galho_x: float = galho_final.global_position.x if is_instance_valid(galho_final) else 2789.0
		if kiki.global_position.x >= galho_x - GALHO_FINAL_BLOCK_MARGIN_X:
			return false

	if _chamados_mae_usados >= MAX_CHAMADOS_MAE:
		if _items_hud:
			_items_hud.flash_warning()
		return false

	_chamados_mae_usados += 1
	if _items_hud:
		_items_hud.set_items_count(_chamados_mae_usados, MAX_CHAMADOS_MAE)

	# Atualiza a dica para o segundo passo (soltar o galho)
	if _etapa_dica_mae == 1:
		_etapa_dica_mae = 3
		if _dica_tutorial:
			_dica_tutorial.mostrar_dica("Aperte P para ela soltar o galho", KEY_NONE)

	return true


func notificar_galho_solto() -> void:
	if _etapa_dica_mae == 3:
		_etapa_dica_mae = 0
		if _dica_tutorial:
			_dica_tutorial.esconder_dica()


func _on_player_swapped(novo_jogador: Node2D) -> void:
	_atualizar_visao(novo_jogador, false)


func _atualizar_visao(jogador: Node2D, instantaneo: bool) -> void:
	if not is_instance_valid(jogador):
		return
		
	var eh_caju: bool = ("character_id" in jogador and jogador.character_id == "caju")
	var cor_alvo: Color = VISAO_CAJU if eh_caju else VISAO_KIKI
	var energia_alvo: float = ENERGIA_LUZ_CAJU if eh_caju else 0.0
	
	if instantaneo:
		if filtro_escuro:
			filtro_escuro.color = cor_alvo
		if luz_caju:
			luz_caju.energy = energia_alvo
			luz_caju.enabled = eh_caju
	else:
		var tween = create_tween().set_parallel(true)
		if filtro_escuro:
			tween.tween_property(filtro_escuro, "color", cor_alvo, 0.3)
		if luz_caju:
			if eh_caju:
				luz_caju.enabled = true
			tween.tween_property(luz_caju, "energy", energia_alvo, 0.3)
			if not eh_caju:
				tween.chain().tween_callback(func(): luz_caju.enabled = false)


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
	_controlar_distancia_personagens()


func _controlar_distancia_personagens() -> void:
	if not _kiki_liberada or _completed or _queda_final_iniciada:
		return
	if not is_instance_valid(caju) or not is_instance_valid(kiki):
		return
	if _caixa_dialogo and _caixa_dialogo.visible:
		return

	var ativo: CharacterBody2D = GameManager.active_player if has_node("/root/GameManager") and GameManager.active_player else current_player
	if not is_instance_valid(ativo) or (ativo != caju and ativo != kiki):
		return
	var outro: CharacterBody2D = kiki if ativo == caju else caju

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
			_restaurar_ou_esconder_dica_distancia()
			return

		if dist_x > _distancia_max_permitida:
			var direcao_afastamento: float = signf(dx)
			# Impede afastar além do limite permitido após o aviso aparecer
			if dist_x <= _distancia_max_permitida + 20.0:
				ativo.global_position.x = outro.global_position.x + direcao_afastamento * _distancia_max_permitida
			if signf(ativo.velocity.x) == direcao_afastamento:
				ativo.velocity.x = 0.0


func _restaurar_ou_esconder_dica_distancia() -> void:
	if not _dica_tutorial:
		return
	if _etapa_dica_mae == 1:
		_dica_tutorial.mostrar_dica("Com a Kiki selecionada, aperte P para chamar a mãe dela", KEY_NONE)
	elif _etapa_dica_mae == 3:
		_dica_tutorial.mostrar_dica("Aperte P para ela soltar o galho", KEY_NONE)
	else:
		_dica_tutorial.esconder_dica()


func iniciar_queda_final() -> void:
	_queda_final_iniciada = true
	if _aviso_distancia_ativo:
		_aviso_distancia_ativo = false
		_restaurar_ou_esconder_dica_distancia()


func _on_level_finished() -> void:
	if _completed:
		return
	_completed = true
	print("Parabéns! Fase do Telhado concluída! Transitando para o Jardim (garden_1)...")
	
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").level_completed.emit()
		
	await get_tree().create_timer(0.4).timeout
	get_tree().change_scene_to_file("res://src/levels/jardim/garden_1.tscn")


func _on_queda_area_body_entered(body: Node2D) -> void:
	if _queda_final_iniciada or _completed:
		return
	if body and body.is_in_group("player"):
		print("Queda detectada no abismo do telhado: ", body.name)
		if has_node("/root/GameManager"):
			var gm = get_node("/root/GameManager")
			gm.take_shared_damage(1)
			if gm.shared_health > 0:
				if body.has_method("respawn_at_last_safe_position"):
					body.respawn_at_last_safe_position()
		else:
			if body.has_method("take_damage"):
				body.take_damage(1)
			if body.has_method("respawn_at_last_safe_position"):
				body.respawn_at_last_safe_position()


func _unhandled_input(event: InputEvent) -> void:
	if not has_node("/root/GameManager"):
		if _kiki_liberada and (event.is_action_pressed("switch_character") or event.is_action_pressed("ui_focus_next")):
			switch_character()


func switch_character() -> void:
	if not _kiki_liberada:
		return
	if caju and kiki:
		if current_player == caju:
			caju.make_inactive()
			kiki.make_active()
			current_player = kiki
		else:
			kiki.make_inactive()
			caju.make_active()
			current_player = caju


func _on_escada_body_entered(body: Node2D) -> void:
	if "na_escada" in body:
		body.na_escada = true


func _on_escada_body_exited(body: Node2D) -> void:
	if "na_escada" in body:
		body.na_escada = false


func _manter_camera_ativa(personagem: Node2D) -> void:
	if not is_instance_valid(personagem):
		return
	for filho in personagem.get_children():
		if filho is Camera2D:
			filho.enabled = true
			filho.make_current()
			break


func _on_area_mae_kiki_body_entered(body: Node2D) -> void:
	if _dialogo_mae_iniciado or not is_instance_valid(body):
		return

	if body == kiki:
		_dialogo_mae_iniciado = true
		if has_node("AreaMaeKiki"):
			$AreaMaeKiki.set_deferred("monitoring", false)
		if _aviso_distancia_ativo:
			_aviso_distancia_ativo = false
		iniciar_dialogo_mae_kiki()

	elif body == caju:
		_ativar_aviso_amigo_area()


func _on_detector_mae_kiki_body_shape_entered(_body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int) -> void:
	if _dialogo_mae_iniciado or not is_instance_valid(body):
		return

	if body == kiki:
		_dialogo_mae_iniciado = true
		if _aviso_distancia_ativo:
			_aviso_distancia_ativo = false
		iniciar_dialogo_mae_kiki()

	elif body == caju:
		_ativar_aviso_amigo_area()


func _ativar_aviso_amigo_area() -> void:
	if _aviso_distancia_ativo:
		return
	_aviso_distancia_ativo = true
	if is_instance_valid(caju) and is_instance_valid(kiki):
		var dist_atual: float = absf(caju.global_position.x - kiki.global_position.x)
		_distancia_max_permitida = dist_atual + pixels_apos_aviso
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Ei, não deixe seu amigo para trás!", KEY_NONE)


func iniciar_dialogo_kiki() -> void:
	if is_instance_valid(caju):
		caju.set_physics_process(false)
		caju.velocity = Vector2.ZERO
		if caju.anim:
			caju.anim.play("idle")

	var falas: Array[Dictionary] = [
		{
			"personagem": "kiki",
			"texto": "Ei! Não está me vendo aqui?? Tome mais cuidado."
		},
		{
			"personagem": "caju",
			"texto": "Quem tá aí? Eu não consigo ver. Apareça!"
		}
	]

	if _caixa_dialogo:
		_caixa_dialogo.iniciar_dialogo(falas)
		_manter_camera_ativa(caju)
		await _caixa_dialogo.dialogo_finalizado

	if _caixa_dialogo:
		_caixa_dialogo.hide()

	if kiki.anim:
		kiki.anim.flip_h = false
		kiki.anim.play("walk")

	var tween := create_tween()
	tween.tween_property(kiki, "position:x", kiki.position.x + 67.0, 1.6)
	await tween.finished
	if kiki.anim:
		kiki.anim.play("idle")
		kiki.anim.flip_h = (caju.global_position.x < kiki.global_position.x)
	await get_tree().create_timer(1.4).timeout

	if kiki.anim:
		kiki.anim.play("idle")

	var falas_2: Array[Dictionary] = [
		{
			"personagem": "kiki",
			"texto": "Faz silêncio. Deu pra te ouvir de longe e você quase pisou em mim. "
		},
		{
			"personagem": "caju",
			"texto": "Foi mal... eu não enxergo direito aqui, está muito escuro e eu não te vi na sombra."
		},
		{
			"personagem": "kiki",
			"texto": "Você não é daqui, né? Se perdeu? Tá usando até mochila."
		},
		{
			"personagem": "caju",
			"texto": "Na verdade, não..."
		},
		{
			"personagem": "caju",
			"texto": "É que eu passei a vida inteira sozinho num apartamento, eles passavam lá só para pôr ração."
		},
		{
			"personagem": "caju",
			"texto": "Hoje deixaram a janela aberta e eu consegui fugir. Aliás, eu sou o Caju."
		},
		{
			"personagem": "kiki",
			"texto": "Eu sou a Kiki. Moro em uma árvore aqui perto, mas todas as noites saio para passear pelos telhados."
		},
		{
			"personagem": "caju",
			"texto": "Parece ótimo... eu não faço a menor ideia do que fazer. Nem sei pra que lado ir."
		},
		{
			"personagem": "kiki",
			"texto": "Dá pra ver. Se continuar andando assim, não dura cinco minutos por aqui."
		},
		{
			"personagem": "kiki",
			"texto": "Vem, eu te ajudo. Consigo enxergar melhor que você, então eu fico de olho no caminho e vou te guiando."
		},
		{
			"personagem": "caju",
			"texto": "Sério? Valeu, Kiki! Pode ir na frente."
		}
	]

	if _caixa_dialogo:
		_caixa_dialogo.iniciar_dialogo(falas_2)
		_manter_camera_ativa(caju)
		await _caixa_dialogo.dialogo_finalizado

	if is_instance_valid(caju):
		caju.set_physics_process(true)

	_kiki_liberada = true

	if has_node("/root/GameManager"):
		if is_instance_valid(caju) and not GameManager.players.has(caju):
			GameManager.register_player(caju)
		if is_instance_valid(kiki) and not GameManager.players.has(kiki):
			GameManager.register_player(kiki)
			
	if _dica_tutorial:
		_dica_tutorial.mostrar_dica("Aperte TAB para trocar de personagem")
