class_name PushableBox
extends CharacterBody2D

## Pushable box / crate for Caju Game.
## Acts as a solid obstacle, platform, and affected by gravity.
## Only characters with `can_push_crates = true` (e.g. Tody) can push it.

@export var gravity: float = 600.0

func _ready() -> void:
	add_to_group("pushable")

func _physics_process(delta: float) -> void:
	# Aplica gravidade vertical se não estiver no chão
	if not is_on_floor():
		var g: float = get_gravity().y
		if g == 0.0:
			g = gravity
		velocity.y += g * delta
	else:
		velocity.y = 0.0
	
	velocity.x = 0.0
	move_and_slide()

func push(direction: Vector2, speed: float, delta: float, pusher: CharacterBody2D = null) -> bool:
	var motion := Vector2(direction.x * speed * delta, 0.0)
	if absf(motion.x) <= 0.0001:
		return false

	var riders: Array[CharacterBody2D] = _get_riders_on_top(pusher)

	# Verifica se outro personagem (ex.: Caju) está bloqueando lateralmente na direção do empurrão
	if _is_blocked_by_lateral_player(motion, pusher, riders):
		return false

	# O próprio move_and_collide já transmite o deslocamento da plataforma aos personagens
	# apoiados no topo da caixa via move_and_slide() do Godot (evitando movimento em dobro).
	var collision := move_and_collide(motion)
	return collision == null or abs(collision.get_normal().x) < 0.5

func _get_body_rect(body: CollisionObject2D) -> Rect2:
	var col: CollisionShape2D = body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(body.global_position - Vector2(15.0, 15.0), Vector2(30.0, 30.0))

func _get_riders_on_top(pusher: CharacterBody2D) -> Array[CharacterBody2D]:
	var riders: Array[CharacterBody2D] = []
	if not is_inside_tree():
		return riders

	var box_rect: Rect2 = _get_body_rect(self)
	for node in get_tree().get_nodes_in_group("player"):
		if not (node is CharacterBody2D) or node == pusher or not is_instance_valid(node):
			continue
		var player_body: CharacterBody2D = node as CharacterBody2D
		var p_rect: Rect2 = _get_body_rect(player_body)
		var overlaps_x: bool = p_rect.end.x > box_rect.position.x + 1.0 and p_rect.position.x < box_rect.end.x - 1.0
		var on_top_y: bool = absf(p_rect.end.y - box_rect.position.y) <= 4.0 and player_body.velocity.y >= -5.0
		if overlaps_x and on_top_y:
			riders.append(player_body)
	return riders

func _is_blocked_by_lateral_player(motion: Vector2, pusher: CharacterBody2D, riders: Array[CharacterBody2D]) -> bool:
	if not is_inside_tree():
		return false

	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not col or not col.shape:
		return false

	var box_rect: Rect2 = _get_body_rect(self)
	var push_sign: float = signf(motion.x)

	var space_state := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = col.shape
	query.transform = col.global_transform.translated(motion)
	query.collision_mask = 2 # Layer 2: player
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var exclude_rids: Array[RID] = [get_rid()]
	if is_instance_valid(pusher):
		exclude_rids.append(pusher.get_rid())
	for rider in riders:
		if is_instance_valid(rider):
			exclude_rids.append(rider.get_rid())
	query.exclude = exclude_rids

	var hits := space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider = hit.collider
		if collider is CharacterBody2D and collider.is_in_group("player"):
			var p_rect: Rect2 = _get_body_rect(collider)
			# Bloqueia apenas se o jogador estiver ao lado na direção do empurrão e sobreposto verticalmente
			var vertical_overlap: bool = p_rect.end.y > box_rect.position.y + 4.0 and p_rect.position.y < box_rect.end.y - 2.0
			var on_push_side: bool = signf(p_rect.get_center().x - box_rect.get_center().x) == push_sign
			if vertical_overlap and on_push_side:
				return true
	return false
