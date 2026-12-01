class_name InteractiveTV
extends StaticBody2D

## Interactive TV for Caju Game (home_3.tscn).
## Breaks in place when Caju interacts from the right side, switching AnimatedSprite2D
## from "default" to "broken" with shake, spark particles, and break SFX.

const DEFAULT_REWARD_SCENE: PackedScene = preload("res://src/entities/items/coin/coin.tscn")
const SOM_QUEBRAR = preload("res://assets/sounds/som_caixa.mp3")

@export var allowed_character_id: String = "caju"
@export var requires_right_side: bool = true
@export var reward_scene: PackedScene = DEFAULT_REWARD_SCENE
@export var reward_landing_offset: Vector2 = Vector2(34.0, 11.0)

var _is_broken: bool = false

func _ready() -> void:
	add_to_group("interactable")
	# Layer 1 (world) + Layer 10 (interactables = 512)
	collision_layer = 1 | 512
	var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames and anim.sprite_frames.has_animation("default"):
		anim.play("default")

func _get_body_rect(body: CollisionObject2D) -> Rect2:
	var col: CollisionShape2D = body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(body.global_position - Vector2(20.0, 12.0), Vector2(40.0, 24.0))

func uses_hit_animation() -> bool:
	return true

func can_interact(player: CharacterBody2D) -> bool:
	if _is_broken or not is_instance_valid(player):
		return false
	if not allowed_character_id.is_empty():
		if not ("character_id" in player) or player.character_id != allowed_character_id:
			return false

	var tv_rect: Rect2 = _get_body_rect(self)
	var p_rect: Rect2 = _get_body_rect(player)

	# Impede interação de cima da TV ou do chão abaixo da prateleira
	if p_rect.end.y <= tv_rect.position.y + 6.0 or p_rect.position.y >= tv_rect.end.y + 4.0:
		return false

	if requires_right_side:
		if p_rect.get_center().x < tv_rect.end.x - 2.0 or (p_rect.position.x - tv_rect.end.x) > 20.0:
			return false

	return true

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		return

	_is_broken = true
	set_collision_layer_value(10, false)
	if is_in_group("interactable"):
		remove_from_group("interactable")

	var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim:
		if anim.sprite_frames and anim.sprite_frames.has_animation("broken"):
			anim.play("broken")
		var base_pos: Vector2 = anim.position
		var shake_tween: Tween = create_tween()
		if shake_tween:
			shake_tween.tween_property(anim, "position", base_pos + Vector2(-2.0, 0.0), 0.04)
			shake_tween.tween_property(anim, "position", base_pos + Vector2(2.0, 0.0), 0.04)
			shake_tween.tween_property(anim, "position", base_pos + Vector2(-1.0, 0.0), 0.04)
			shake_tween.tween_property(anim, "position", base_pos, 0.04)

	_spawn_spark_particles()
	_play_break_sfx()
	_spawn_reward()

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
	var spawn_origin: Vector2 = global_position + Vector2(8.0, -4.0)
	if reward.has_method("pop_from_dig"):
		reward.pop_from_dig(spawn_origin, reward_landing_offset)
	else:
		reward.global_position = spawn_origin + reward_landing_offset

func _spawn_spark_particles() -> void:
	if not is_inside_tree():
		return
	var target_parent: Node = get_tree().current_scene if get_tree() and get_tree().current_scene else get_parent()
	if not target_parent:
		return

	var p := CPUParticles2D.new()
	p.name = "TVBreakParticles"
	p.global_position = global_position
	p.z_index = 6
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 14
	p.lifetime = 0.40
	p.randomness = 0.35
	p.local_coords = false
	p.direction = Vector2(0.0, -1.0)
	p.spread = 80.0
	p.gravity = Vector2(0.0, 220.0)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 75.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.0

	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.90, 0.55, 1.0))
	grad.set_color(1, Color(0.60, 0.70, 0.85, 0.0))
	p.color_ramp = grad

	target_parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func _play_break_sfx() -> void:
	if has_node("/root/GameManager"):
		var audio := AudioStreamPlayer.new()
		audio.stream = SOM_QUEBRAR
		audio.bus = &"SFX"
		audio.volume_db = -5.0
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)
