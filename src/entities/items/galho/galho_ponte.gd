extends CharacterBody2D

@onready var ray_esq: RayCast2D = $RayEsq
@onready var ray_dir: RayCast2D = $RayDir

@export var gravidade: float = 520.0
@export var tempo_tolerancia: float = 0.08 # Tempo segurando antes de tombar se só 1 lado bater
@export var forca_encaixe: float = 70.0    # Puxão horizontal sutil para ajudar near-misses
@export var desnivel_maximo: float = 22.0  # Diferença máxima de altura aceita entre os dois lados

var caindo: bool = true
var _tempo_desequilibrio: float = 0.0

func _ready() -> void:
	ray_esq.collision_mask = 1
	ray_dir.collision_mask = 1

	# Garante alcance vertical suficiente para detectar telhados com pequeno desnível
	ray_esq.target_position.y = maxf(ray_esq.target_position.y, desnivel_maximo)
	ray_dir.target_position.y = maxf(ray_dir.target_position.y, desnivel_maximo)

	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)

	_ignorar_personagens.call_deferred()

func _ignorar_personagens() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		ray_esq.add_exception(p)
		ray_dir.add_exception(p)

func _physics_process(delta: float) -> void:
	if not caindo:
		return

	ray_esq.force_raycast_update()
	ray_dir.force_raycast_update()

	var bateu_esq: bool = ray_esq.is_colliding()
	var bateu_dir: bool = ray_dir.is_colliding()

	# 1. SUCESSO: As duas pontas encontraram apoio
	if bateu_esq and bateu_dir:
		var altura_esq: float = ray_esq.get_collision_point().y
		var altura_dir: float = ray_dir.get_collision_point().y

		if absf(altura_esq - altura_dir) <= desnivel_maximo:
			caindo = false
			velocity = Vector2.ZERO
			rotation_degrees = 0.0
			global_position.y = minf(altura_esq, altura_dir)
			set_collision_layer_value(1, true)
			return

	# 2. APOIO PARCIAL: Um lado encostou; dá uma breve chance de encaixar antes de girar
	if bateu_esq or bateu_dir:
		_tempo_desequilibrio += delta
		# Desce bem devagar enquanto tenta firmar o outro lado
		velocity.y = minf(velocity.y, 45.0)
		global_position.y += velocity.y * delta

		if _tempo_desequilibrio <= tempo_tolerancia:
			# Empurra levemente em direção ao lado que ainda está no ar
			if bateu_esq and not bateu_dir:
				global_position.x += forca_encaixe * delta
			elif bateu_dir and not bateu_esq:
				global_position.x -= forca_encaixe * delta
		else:
			# Passou da tolerância: agora sim tomba e cai
			if bateu_esq:
				rotation_degrees = move_toward(rotation_degrees, 60.0, 350.0 * delta)
			elif bateu_dir:
				rotation_degrees = move_toward(rotation_degrees, -60.0, 350.0 * delta)
			velocity.y += gravidade * delta
			global_position.y += velocity.y * delta
	else:
		# 3. QUEDA LIVRE: Nenhum lado encostou ainda
		_tempo_desequilibrio = 0.0
		velocity.y += gravidade * delta
		global_position += velocity * delta

	if global_position.y > 2000:
		queue_free()
