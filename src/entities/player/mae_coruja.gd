extends Node2D

@export var cena_galho: PackedScene
@export var tempo_voo: float = 5.5 # Quanto maior, mais devagar ela atravessa
@export var offset_soltura: Vector2 = Vector2(0.0, 8.0) # Ajuste fino para o galho sair das garras

var carregando_galho: bool = true

func iniciar_voo(pos_inicial: Vector2, pos_final: Vector2) -> void:
	global_position = pos_inicial
	$animacoes.play("voando_galho")

	var tween := create_tween()
	tween.tween_property(self, "global_position", pos_final, tempo_voo)
	tween.finished.connect(queue_free)

func soltar_galho() -> void:
	if carregando_galho:
		carregando_galho = false
		$animacoes.play("voando")

		if cena_galho:
			var galho := cena_galho.instantiate()
			galho.global_position = global_position + offset_soltura
			get_tree().current_scene.add_child(galho)
