extends StaticBody2D

@export var tempo_tremida: float = 0.22
@export var tempo_queda_antes_trocar: float = 0.85

@onready var colisor: CollisionShape2D = $CollisionShape2D
@onready var som_quebrar: AudioStreamPlayer = get_node_or_null("SomQuebrar")

var detector_topo: Area2D = null
var _quebrando: bool = false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0

	detector_topo = get_node_or_null("DetectorTopo") as Area2D
	if not detector_topo:
		for filho in get_children():
			if filho is Area2D:
				detector_topo = filho
				break

	if detector_topo:
		detector_topo.collision_layer = 0
		detector_topo.collision_mask = 255
		detector_topo.monitoring = true
	else:
		push_error("GalhoFinal: adicione um nó Area2D (DetectorTopo) como filho deste galho.")

func _physics_process(_delta: float) -> void:
	if _quebrando or not detector_topo:
		return

	for body in detector_topo.get_overlapping_bodies():
		if body.is_in_group("player") and body.get("character_id") == "caju":
			if body.is_on_floor() or body.velocity.y >= 0.0:
				_quebrar_e_transicionar(body)
				break

func _quebrar_e_transicionar(caju_body: Node = null) -> void:
	_quebrando = true
	if is_instance_valid(caju_body):
		if "jump_locked" in caju_body:
			caju_body.jump_locked = true
		if "_jump_buffer_timer" in caju_body:
			caju_body._jump_buffer_timer = 0.0
	if detector_topo:
		detector_topo.set_deferred("monitoring", false)

	if som_quebrar:
		som_quebrar.play()

	var cena_atual := get_tree().current_scene
	if cena_atual and cena_atual.has_method("iniciar_queda_final"):
		cena_atual.iniciar_queda_final()

	# 1. Tremida rápida antes de estalar
	var tween_tremor := create_tween()
	tween_tremor.tween_property(self, "rotation_degrees", -4.0, tempo_tremida * 0.25)
	tween_tremor.tween_property(self, "rotation_degrees", 4.0, tempo_tremida * 0.25)
	tween_tremor.tween_property(self, "rotation_degrees", -3.0, tempo_tremida * 0.25)
	tween_tremor.tween_property(self, "rotation_degrees", 0.0, tempo_tremida * 0.25)
	await tween_tremor.finished

	# 2. Desativa o chão para o Caju cair junto com o galho
	if colisor:
		colisor.set_deferred("disabled", true)

	var tween_queda := create_tween().set_parallel(true)
	tween_queda.tween_property(self, "position:y", position.y + 240.0, tempo_queda_antes_trocar)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween_queda.tween_property(self, "rotation_degrees", -45.0, tempo_queda_antes_trocar)

	# 3. Passa para a próxima fase (garden_1)
	await get_tree().create_timer(tempo_queda_antes_trocar).timeout
	if cena_atual and cena_atual.has_method("_on_level_finished"):
		cena_atual._on_level_finished()
