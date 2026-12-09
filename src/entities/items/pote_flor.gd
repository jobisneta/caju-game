class_name PoteFlor
extends StaticBody2D

## Interactive Flower Pot for Caju Game (home_2.tscn).
## When Caju interacts from the left side on Prateleira2, falls in an arc to the right
## rotating +90 degrees, breaks on the floor with terracotta particles, and pops out a Coin.

const DEFAULT_REWARD_SCENE: PackedScene = preload("res://src/entities/items/coin/coin.tscn")
const SOM_QUEBRAR = preload("res://assets/sounds/som_caixa.mp3")

@export var allowed_character_id: String = "caju"
@export var requires_left_side: bool = true
@export var requires_right_side: bool = false
@export var fall_target_offset: Vector2 = Vector2(28.0, 80.0)
@export var reward_scene: PackedScene = DEFAULT_REWARD_SCENE
@export var reward_landing_offset: Vector2 = Vector2(-18.0, -4.0)

var _is_fallen: bool = false

func _ready() -> void:
	add_to_group("interactable")
	# Layer 1 (world) + Layer 10 (interactables = 512)
	collision_layer = 1 | 512

func _get_body_rect(body: CollisionObject2D) -> Rect2:
	var col: CollisionShape2D = body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(body.global_position - Vector2(4.0, 4.0), Vector2(8.0, 8.0))

func uses_hit_animation() -> bool:
	return true

func can_interact(player: CharacterBody2D) -> bool:
	if _is_fallen or not is_instance_valid(player):
		return false
	if not allowed_character_id.is_empty():
		if not ("character_id" in player) or player.character_id != allowed_character_id:
			return false

	var pot_rect: Rect2 = _get_body_rect(self)
	var p_rect: Rect2 = _get_body_rect(player)

	# Exige que o personagem esteja na altura da prateleira (não em cima do vaso nem no chão abaixo)
	if p_rect.end.y <= pot_rect.position.y + 2.0 or p_rect.position.y >= pot_rect.end.y + 4.0:
		return false

	if requires_right_side:
		if p_rect.get_center().x < pot_rect.end.x - 2.0 or (p_rect.position.x - pot_rect.end.x) > 20.0:
			return false
	elif requires_left_side:
		if p_rect.get_center().x > pot_rect.position.x + 2.0 or (pot_rect.position.x - p_rect.end.x) > 20.0:
			return false

	return true

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		return

	_is_fallen = true
	set_collision_layer_value(10, false)
	if is_in_group("interactable"):
		remove_from_group("interactable")

	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.set_deferred("disabled", true)

	var target_pos: Vector2 = global_position + fall_target_offset
	var target_rotation: float = PI / 2.0 if fall_target_offset.x >= 0.0 else -PI / 2.0

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "global_position:x", target_pos.x, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position:y", target_pos.y, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		tween.tween_property(sprite, "rotation", target_rotation, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tween.chain().tween_callback(_on_land)

func _on_land() -> void:
	_play_break_sfx()
	_spawn_break_particles()
	_spawn_reward()

	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if is_inside_tree() and sprite:
		var break_tween: Tween = create_tween()
		if break_tween:
			break_tween.parallel().tween_property(sprite, "scale", Vector2(1.5, 0.3), 0.08)
			break_tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.14)
			break_tween.tween_callback(queue_free)
			return
	queue_free()

func _spawn_reward() -> void:
	if not reward_scene or not is_inside_tree():
		return
	var reward: Node2D = reward_scene.instantiate() as Node2D
	if not reward:
		return

	var target_parent: Node = get_tree().current_scene if get_tree() and get_tree().current_scene else get_parent()
	if not target_parent:
		reward.queue_free()
		return

	target_parent.add_child(reward)
	if reward.has_method("pop_from_dig"):
		reward.pop_from_dig(global_position, reward_landing_offset)
	else:
		reward.global_position = global_position + reward_landing_offset

func _spawn_break_particles() -> void:
	if not is_inside_tree():
		return
	var target_parent: Node = get_tree().current_scene if get_tree() and get_tree().current_scene else get_parent()
	if not target_parent:
		return

	# 1. Cacos de barro / terracota
	var shards := CPUParticles2D.new()
	shards.name = "PotBreakShards"
	shards.global_position = global_position
	shards.z_index = 6
	shards.one_shot = true
	shards.explosiveness = 0.90
	shards.amount = 18
	shards.lifetime = 0.50
	shards.randomness = 0.35
	shards.local_coords = false
	shards.direction = Vector2(0.0, -1.0)
	shards.spread = 70.0
	shards.gravity = Vector2(0.0, 260.0)
	shards.initial_velocity_min = 40.0
	shards.initial_velocity_max = 88.0
	shards.scale_amount_min = 1.6
	shards.scale_amount_max = 2.8

	var shard_grad := Gradient.new()
	shard_grad.set_color(0, Color(0.76, 0.38, 0.20, 1.0))
	shard_grad.set_color(1, Color(0.42, 0.20, 0.10, 0.0))
	shards.color_ramp = shard_grad

	target_parent.add_child(shards)
	shards.emitting = true
	shards.finished.connect(shards.queue_free)

	# 2. Terra escura e nuvem de poeira na base do impacto
	var soil := CPUParticles2D.new()
	soil.name = "PotBreakSoilDust"
	soil.global_position = global_position + Vector2(0.0, 4.0)
	soil.z_index = 6
	soil.one_shot = true
	soil.explosiveness = 0.85
	soil.amount = 14
	soil.lifetime = 0.55
	soil.randomness = 0.4
	soil.local_coords = false
	soil.direction = Vector2(0.0, -0.5)
	soil.spread = 115.0
	soil.gravity = Vector2(0.0, 90.0)
	soil.initial_velocity_min = 18.0
	soil.initial_velocity_max = 48.0
	soil.scale_amount_min = 1.8
	soil.scale_amount_max = 3.2

	var soil_grad := Gradient.new()
	soil_grad.set_color(0, Color(0.46, 0.32, 0.22, 0.85))
	soil_grad.set_color(1, Color(0.72, 0.64, 0.54, 0.0))
	soil.color_ramp = soil_grad

	target_parent.add_child(soil)
	soil.emitting = true
	soil.finished.connect(soil.queue_free)

	# 3. Folhinhas e pétalas leves flutuando após a quebra
	var leaves := CPUParticles2D.new()
	leaves.name = "PotBreakLeaves"
	leaves.global_position = global_position + Vector2(0.0, -4.0)
	leaves.z_index = 7
	leaves.one_shot = true
	leaves.explosiveness = 0.80
	leaves.amount = 10
	leaves.lifetime = 0.85
	leaves.randomness = 0.45
	leaves.local_coords = false
	leaves.direction = Vector2(0.0, -1.0)
	leaves.spread = 80.0
	leaves.gravity = Vector2(0.0, 42.0)
	leaves.initial_velocity_min = 24.0
	leaves.initial_velocity_max = 52.0
	leaves.scale_amount_min = 1.5
	leaves.scale_amount_max = 2.4

	var leaf_grad := Gradient.new()
	leaf_grad.add_point(0.0, Color(0.32, 0.72, 0.28, 1.0))
	leaf_grad.add_point(0.55, Color(0.95, 0.52, 0.68, 0.90))
	leaf_grad.add_point(1.0, Color(1.0, 0.86, 0.40, 0.0))
	leaves.color_ramp = leaf_grad

	target_parent.add_child(leaves)
	leaves.emitting = true
	leaves.finished.connect(leaves.queue_free)

func _play_break_sfx() -> void:
	if has_node("/root/GameManager"):
		var audio := AudioStreamPlayer.new()
		audio.stream = SOM_QUEBRAR
		audio.bus = &"SFX"
		audio.volume_db = -5.0
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)
