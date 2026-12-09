class_name PushableCrate
extends StaticBody2D

## Interactive Pushable Crate for Caju Game.
## Falls from CaixaPos1 to CaixaPos2 when Caju interacts from the right side.

signal crate_fallen

@export var target_box: StaticBody2D
@export var requires_right_side: bool = true
@export var requires_left_side: bool = false
@export var break_on_land: bool = false
@export var reveal_item: Node2D = null
@export var allowed_character_id: String = ""
@export var spawn_scene_on_land: PackedScene = null

var _is_active: bool = true
var _is_fallen: bool = false
var _is_falling: bool = false
var som_tocado: bool = false

func _ready() -> void:
	add_to_group("interactable")
	# Ativa camada 1 (world) e camada 10 (interactables: bit 10 = 512)
	collision_layer = 1 | 512
	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not visible or (sprite and not sprite.visible) or (col and col.disabled):
		_is_active = false
		set_collision_layer_value(10, false)
		if is_in_group("interactable"):
			remove_from_group("interactable")

func activate() -> void:
	visible = true
	_is_active = true
	_is_fallen = false
	_is_falling = false
	set_collision_layer_value(10, true)
	if not is_in_group("interactable"):
		add_to_group("interactable")
	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.visible = true
		sprite.rotation = 0.0
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.set_deferred("disabled", false)

func _get_body_rect(body: CollisionObject2D) -> Rect2:
	var col: CollisionShape2D = body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(body.global_position - Vector2(15.5, 15.5), Vector2(31.0, 31.0))

func uses_hit_animation() -> bool:
	return true

func can_interact(player: CharacterBody2D) -> bool:
	if not _is_active or _is_fallen:
		return false
	if not allowed_character_id.is_empty() and player:
		if not ("character_id" in player) or player.character_id != allowed_character_id:
			return false
	if player:
		var crate_rect: Rect2 = _get_body_rect(self)
		var p_rect: Rect2 = _get_body_rect(player)

		# Impede interação quando o personagem estiver em cima (ou abaixo) da caixa
		if p_rect.end.y <= crate_rect.position.y + 6.0 or p_rect.position.y >= crate_rect.end.y - 2.0:
			return false

		if requires_right_side:
			if p_rect.get_center().x < crate_rect.end.x - 2.0 or (p_rect.position.x - crate_rect.end.x) > 18.0:
				return false
		elif requires_left_side:
			if p_rect.get_center().x > crate_rect.position.x + 2.0 or (crate_rect.position.x - p_rect.end.x) > 18.0:
				return false
	return true

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		if _is_active and not _is_fallen and player:
			if requires_right_side and player.global_position.x <= global_position.x + 4.0:
				print("[PushableCrate] O Caju precisa estar à direita da caixa para derrubá-la para a esquerda.")
			elif requires_left_side and player.global_position.x >= global_position.x - 4.0:
				print("[PushableCrate] O Caju precisa estar à esquerda da caixa para derrubá-la para a direita.")
		return
	
	fall_to_target()

func fall_to_target() -> void:
	if not target_box: quebrar_no_lugar(); return
	if _is_fallen:
		return
		
	if not som_tocado and has_node("/root/GameManager"):
		som_tocado = true
		var audio = AudioStreamPlayer.new()
		audio.stream = preload("res://assets/sounds/som_caixa.mp3")
		audio.bus = &"SFX"
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)
			
	_is_fallen = true
	_is_falling = true
	
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col:
		col.set_deferred("disabled", true)
	
	var target_pos: Vector2 = target_box.global_position if target_box else Vector2(395, 83)
	var target_rotation: float = PI / 2.0 if target_pos.x > global_position.x else -PI / 2.0
	
	# Animação de queda em arco até exatamente o local da caixa destino
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "global_position:x", target_pos.x, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position:y", target_pos.y, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	var sprite: Sprite2D = get_node_or_null("Sprite2D")
	if sprite:
		tween.tween_property(sprite, "rotation", target_rotation, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	tween.chain().tween_callback(_on_fall_completed)

func _crush_overlapping_grass_cutters() -> void:
	if not is_inside_tree():
		return
	var crate_rect := Rect2(global_position - Vector2(15.5, 15.5), Vector2(31.0, 31.0))
	for node in get_tree().get_nodes_in_group("grass_cutter"):
		if not is_instance_valid(node) or not node.has_method("destroy"):
			continue
		var cutter_rect: Rect2 = node.get_world_rect() if node.has_method("get_world_rect") else Rect2(node.global_position - Vector2(20.0, 8.0), Vector2(40.0, 16.0))
		if crate_rect.intersects(cutter_rect):
			node.destroy()

func _on_fall_completed() -> void:
	_is_falling = false
	_crush_overlapping_grass_cutters()
	_spawn_impact_particles(break_on_land)

	if spawn_scene_on_land:
		var spawned: Node2D = spawn_scene_on_land.instantiate() as Node2D
		if spawned:
			var target_pos: Vector2 = target_box.global_position if target_box else global_position
			var parent_node: Node = get_parent()
			if parent_node and parent_node.get_parent() is Node2D:
				parent_node = parent_node.get_parent()
			if parent_node:
				parent_node.add_child(spawned)
				spawned.global_position = target_pos
		crate_fallen.emit()
		visible = false
		queue_free()
		return

	if break_on_land:
		if reveal_item:
			if reveal_item.has_method("reveal"):
				reveal_item.reveal()
			else:
				reveal_item.visible = true
		crate_fallen.emit()
		var sprite: Sprite2D = get_node_or_null("Sprite2D")
		if is_inside_tree() and sprite:
			var break_tween: Tween = create_tween()
			if break_tween:
				break_tween.parallel().tween_property(sprite, "scale", Vector2(1.5, 0.3), 0.08)
				break_tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.12)
				break_tween.tween_callback(queue_free)
				return
		visible = false
		queue_free()
		return
	
	if target_box:
		if target_box.has_method("activate"):
			target_box.activate()
		else:
			target_box.visible = true
			var target_col: CollisionShape2D = target_box.get_node_or_null("CollisionShape2D")
			if target_col:
				target_col.disabled = false
			var target_sprite: Sprite2D = target_box.get_node_or_null("Sprite2D")
			if target_sprite:
				target_sprite.visible = true
	crate_fallen.emit()
	visible = false
	queue_free()
	
func _physics_process(_delta: float) -> void:
	if _is_falling:
		_crush_overlapping_grass_cutters()
		return
	if not _is_active or _is_fallen or not has_node("/root/GameManager"):
		return
		
	var active = get_node("/root/GameManager").active_player
	var permitido: bool = allowed_character_id.is_empty() or (is_instance_valid(active) and active.get("character_id") == allowed_character_id)
	
	# Esconde a exclamação '!' quando o personagem ativo não for o permitido (ex.: Caju)
	set_collision_layer_value(10, permitido)
	if permitido:
		if not is_in_group("interactable"):
			add_to_group("interactable")
	elif is_in_group("interactable"):
		remove_from_group("interactable")
	
	# Faz a Kiki quebrar a caixa só de encostar (mesmo com can_push_crates = false)
	if permitido and not target_box and is_instance_valid(active):
		for i in range(active.get_slide_collision_count()):
			if active.get_slide_collision(i).get_collider() == self:
				quebrar_no_lugar()
				return

func push(_dir: Vector2, _speed: float, _delta: float, _pusher: Node2D = null) -> bool:
	if not allowed_character_id.is_empty():
		if not _pusher or _pusher.get("character_id") != allowed_character_id:
			return false
	quebrar_no_lugar()
	return false

func quebrar_no_lugar() -> void:
	if _is_fallen:
		return
	_is_fallen = true

	if not som_tocado and has_node("/root/GameManager"):
		som_tocado = true
		var audio = AudioStreamPlayer.new()
		audio.stream = preload("res://assets/sounds/som_caixa.mp3")
		audio.bus = &"SFX"
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)

	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col:
		col.set_deferred("disabled", true)

	break_on_land = true
	_on_fall_completed()

func _spawn_impact_particles(is_breaking: bool) -> void:
	if not is_inside_tree():
		return
	var target_parent: Node = get_tree().current_scene if get_tree() and get_tree().current_scene else get_parent()
	if not target_parent:
		return

	var impact_pos: Vector2 = target_box.global_position if (target_box and not is_breaking) else global_position

	# 1. Nuvem de poeira espalhando lateralmente na base da caixa
	var dust := CPUParticles2D.new()
	dust.name = "CrateDustParticles"
	dust.global_position = impact_pos + Vector2(0.0, 12.0)
	dust.z_index = 6
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.amount = 16
	dust.lifetime = 0.55
	dust.randomness = 0.40
	dust.local_coords = false
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(12.0, 2.0)
	dust.direction = Vector2(0.0, -0.35)
	dust.spread = 120.0
	dust.gravity = Vector2(0.0, -14.0)
	dust.initial_velocity_min = 16.0
	dust.initial_velocity_max = 42.0
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 3.6

	var dust_grad := Gradient.new()
	dust_grad.set_color(0, Color(0.86, 0.80, 0.70, 0.80))
	dust_grad.set_color(1, Color(0.92, 0.88, 0.82, 0.0))
	dust.color_ramp = dust_grad

	target_parent.add_child(dust)
	dust.emitting = true
	dust.finished.connect(dust.queue_free)

	# 2. Lascas de madeira quando a caixa estilhaça ao cair
	if is_breaking:
		var splinters := CPUParticles2D.new()
		splinters.name = "CrateWoodSplinters"
		splinters.global_position = impact_pos
		splinters.z_index = 7
		splinters.one_shot = true
		splinters.explosiveness = 0.92
		splinters.amount = 14
		splinters.lifetime = 0.55
		splinters.randomness = 0.35
		splinters.local_coords = false
		splinters.direction = Vector2(0.0, -1.0)
		splinters.spread = 75.0
		splinters.gravity = Vector2(0.0, 260.0)
		splinters.initial_velocity_min = 38.0
		splinters.initial_velocity_max = 86.0
		splinters.scale_amount_min = 1.6
		splinters.scale_amount_max = 2.8

		var wood_grad := Gradient.new()
		wood_grad.set_color(0, Color(0.62, 0.40, 0.22, 1.0))
		wood_grad.set_color(1, Color(0.38, 0.24, 0.12, 0.0))
		splinters.color_ramp = wood_grad

		target_parent.add_child(splinters)
		splinters.emitting = true
		splinters.finished.connect(splinters.queue_free)
