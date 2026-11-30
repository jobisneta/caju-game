extends Player 

@export_group("Habilidade da Mãe")
@export var cena_mae_coruja: PackedScene
@export var chamadas_maximas: int = 5
@onready var som_assobio = $som_assobio

var chamadas_restantes: int = 5
var mae_instancia = null
var estado_habilidade: int = 0 # 0: Livre, 1: Mãe voando, 2: Galho solto (mãe indo embora)
var _chamando_mae: bool = false


func _ready() -> void:
	super._ready() 
	chamadas_restantes = chamadas_maximas


func _process_active_input(delta: float) -> void:
	super._process_active_input(delta)
	
	# Caso click_p seja acionado isoladamente
	if Input.is_action_just_pressed("click_p") and not Input.is_action_just_pressed("interact"):
		interact_with_nearby()


func interact_with_nearby() -> bool:
	var did_interact: bool = super.interact_with_nearby()
	if not did_interact:
		usar_habilidade_galho()
		return true
	return did_interact


func usar_habilidade_galho() -> void:
	# Evita duplo clique enquanto ela ainda está assobiando
	if _chamando_mae:
		return

	# Se a mãe já saiu da cena (queue_free), libera para a próxima chamada
	if estado_habilidade != 0 and not is_instance_valid(mae_instancia):
		estado_habilidade = 0
		
	if estado_habilidade == 0:
		# Verifica com a fase se já pode chamar e se ainda restam usos (< 5)
		var cena_atual := get_tree().current_scene
		if cena_atual and cena_atual.has_method("tentar_consumir_chamado_mae"):
			if not cena_atual.tentar_consumir_chamado_mae():
				return
		elif chamadas_restantes <= 0:
			print("Kiki: A mãe tá cansada! (Sem chamadas restantes)")
			return

		_chamando_mae = true
		estado_habilidade = 1

		if som_assobio:
			som_assobio.play(1.9)
			await get_tree().create_timer(1.5).timeout
			if is_instance_valid(som_assobio):
				som_assobio.stop()
		
		if cena_mae_coruja:
			mae_instancia = cena_mae_coruja.instantiate()
			get_tree().current_scene.add_child(mae_instancia)
			
			var pos_inicio = global_position + Vector2(-300, -105)
			var pos_fim = global_position + Vector2(300, -40)
			
			mae_instancia.iniciar_voo(pos_inicio, pos_fim)

		_chamando_mae = false
			
	elif estado_habilidade == 1:
		if is_instance_valid(mae_instancia) and mae_instancia.has_method("soltar_galho"):
			mae_instancia.soltar_galho()
			chamadas_restantes -= 1
			estado_habilidade = 2

			var cena_atual := get_tree().current_scene
			if cena_atual and cena_atual.has_method("notificar_galho_solto"):
				cena_atual.notificar_galho_solto()
