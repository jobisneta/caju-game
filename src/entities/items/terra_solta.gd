class_name TerraSolta
extends StaticBody2D

## Diggable dirt patch for Caju Game.
## Exclusive to Tody (character_id == "tody").
## When dug, swaps texture to terra_cavada.png and pops out a reward item (default: Coin).

const DEFAULT_REWARD_SCENE: PackedScene = preload("res://src/entities/items/coin/coin.tscn")
const DEFAULT_DUG_TEXTURE: Texture2D = preload("res://assets/art/world/jardim/terra_cavada.png")

@export var allowed_character_id: String = "tody"
@export var reward_scene: PackedScene = DEFAULT_REWARD_SCENE
@export var dug_texture: Texture2D = DEFAULT_DUG_TEXTURE
@export var reward_landing_offset: Vector2 = Vector2(18.0, -8.0)
@export var dig_duration: float = 0.75

var _is_dug: bool = false
var _is_digging: bool = false

func _ready() -> void:
	add_to_group("interactable")
	# Layer 1 (world) + Layer 10 (interactables = 512)
	collision_layer = 1 | 512

func can_interact(player: CharacterBody2D) -> bool:
	if _is_dug or _is_digging or not is_instance_valid(player):
		return false
	if not allowed_character_id.is_empty():
		if not ("character_id" in player) or player.character_id != allowed_character_id:
			return false
	return true

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		return

	_is_digging = true
	if player and player.has_method("play_digging_animation"):
		player.play_digging_animation(dig_duration, global_position.x)
	_start_dig_sequence()

func _start_dig_sequence() -> void:
	var particles := _create_dirt_particles()
	add_child(particles)
	particles.emitting = true

	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		var base_pos: Vector2 = sprite.position
		var shake_steps: int = maxi(4, int(dig_duration / 0.08))
		var shake_tween: Tween = create_tween()
		if shake_tween:
			for i in range(shake_steps):
				var offset_x: float = 1.5 if (i % 2 == 0) else -1.5
				shake_tween.tween_property(sprite, "position", base_pos + Vector2(offset_x, 0.0), 0.04)
			shake_tween.tween_property(sprite, "position", base_pos, 0.04)

	var tree := get_tree()
	if tree:
		await tree.create_timer(dig_duration).timeout

	if not is_inside_tree():
		return

	_is_digging = false
	_is_dug = true

	if sprite and dug_texture:
		sprite.texture = dug_texture

	_spawn_reward()

	if is_instance_valid(particles):
		particles.emitting = false
		if tree:
			await tree.create_timer(particles.lifetime + 0.1).timeout
		if is_instance_valid(particles):
			particles.queue_free()

func _create_dirt_particles() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = "DirtParticles"
	p.position = Vector2(0.0, -2.0)
	p.z_index = 5
	p.amount = 18
	p.lifetime = 0.45
	p.explosiveness = 0.15
	p.randomness = 0.35
	p.local_coords = false
	p.direction = Vector2(0.0, -1.0)
	p.spread = 55.0
	p.gravity = Vector2(0.0, 260.0)
	p.initial_velocity_min = 42.0
	p.initial_velocity_max = 85.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5

	var grad := Gradient.new()
	grad.set_color(0, Color(0.48, 0.30, 0.16, 1.0))
	grad.set_color(1, Color(0.28, 0.16, 0.08, 0.0))
	p.color_ramp = grad
	return p

func _spawn_reward() -> void:
	if not reward_scene:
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
