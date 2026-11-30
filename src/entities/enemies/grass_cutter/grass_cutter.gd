class_name GrassCutter
extends CharacterBody2D

## GrassCutter patrolling enemy for Garden level (garden_1.tscn).
## Patrols horizontally between Plataforma7 and Plataforma10, flipping horizontally
## on wall collision, and deals 1 shared damage to players on contact.

const SOM_QUEBRAR = preload("res://assets/sounds/som_caixa.mp3")

@export var move_speed: float = 90.0
@export var gravity: float = 500.0
@export var damage: int = 1
@export var start_direction: float = 1.0

var direction: float = 1.0
var _grass_particles: CPUParticles2D = null
var _is_destroyed: bool = false
var _last_flip_time: float = -10.0
var _last_flip_x: float = 0.0
var _rapid_flip_count: int = 0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	add_to_group("grass_cutter")
	collision_layer = 16 # Layer 5: hazards
	collision_mask = 1   # Layer 1: world (floor, Plataforma7, Plataforma10)
	direction = 1.0 if start_direction >= 0.0 else -1.0
	_last_flip_x = global_position.x
	_setup_grass_particles()
	_update_sprite_flip()
	
	if hitbox:
		hitbox.collision_layer = 16 # Layer 5: hazards
		hitbox.collision_mask = 2   # Layer 2: player
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)

func _setup_grass_particles() -> void:
	_grass_particles = get_node_or_null("GrassParticles") as CPUParticles2D
	if not _grass_particles:
		_grass_particles = CPUParticles2D.new()
		_grass_particles.name = "GrassParticles"
		_grass_particles.z_index = 0
		_grass_particles.amount = 14
		_grass_particles.lifetime = 0.40
		_grass_particles.randomness = 0.3
		_grass_particles.local_coords = false
		_grass_particles.spread = 28.0
		_grass_particles.gravity = Vector2(0.0, 220.0)
		_grass_particles.initial_velocity_min = 38.0
		_grass_particles.initial_velocity_max = 76.0
		_grass_particles.scale_amount_min = 1.2
		_grass_particles.scale_amount_max = 2.2

		var grad := Gradient.new()
		grad.set_color(0, Color(0.194, 0.459, 0.146, 1.0))
		grad.set_color(1, Color(0.194, 0.459, 0.146, 0.0))
		_grass_particles.color_ramp = grad
		add_child(_grass_particles)
	_grass_particles.emitting = true

func _physics_process(delta: float) -> void:
	if _is_destroyed:
		return

	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0
		
	velocity.x = move_speed * direction
	move_and_slide()
	
	if is_on_wall():
		flip_direction()
		if _is_destroyed:
			return

	_check_crushed_by_falling_box()
	if _is_destroyed:
		return
		
	if hitbox and hitbox.monitoring:
		for body in hitbox.get_overlapping_bodies():
			_try_damage_body(body)

func flip_direction() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var dist_since_last: float = absf(global_position.x - _last_flip_x)
	if (now - _last_flip_time) <= 0.15 or dist_since_last <= 5.0:
		_rapid_flip_count += 1
	else:
		_rapid_flip_count = 1
	_last_flip_time = now
	_last_flip_x = global_position.x

	if _rapid_flip_count >= 5:
		destroy()
		return

	direction = -direction
	_update_sprite_flip()

func _update_sprite_flip() -> void:
	if sprite:
		sprite.flip_h = (direction < 0.0)
	if _grass_particles:
		# Posiciona na traseira do cortador e lança partículas verdes no sentido oposto ao movimento
		_grass_particles.position = Vector2(-5.0 * direction, 20.0)
		_grass_particles.direction = Vector2(-direction, -0.55).normalized()

func get_world_rect() -> Rect2:
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var size: Vector2 = (col.shape as RectangleShape2D).size * col.global_scale.abs()
		return Rect2(col.global_position - size * 0.5, size)
	return Rect2(global_position - Vector2(20.0, 8.0), Vector2(40.0, 16.0))

func _check_crushed_by_falling_box() -> void:
	if not is_inside_tree():
		return
	var my_rect: Rect2 = get_world_rect().grow(1.5)
	for node in get_tree().get_nodes_in_group("pushable"):
		if not (node is CharacterBody2D) or not is_instance_valid(node):
			continue
		var box: CharacterBody2D = node as CharacterBody2D
		if box.velocity.y <= 20.0:
			continue
		var box_col: CollisionShape2D = box.get_node_or_null("CollisionShape2D") as CollisionShape2D
		var box_rect: Rect2
		if box_col and box_col.shape is RectangleShape2D:
			var b_size: Vector2 = (box_col.shape as RectangleShape2D).size * box_col.global_scale.abs()
			box_rect = Rect2(box_col.global_position - b_size * 0.5, b_size)
		else:
			box_rect = Rect2(box.global_position - Vector2(15.0, 15.0), Vector2(30.0, 30.0))
		if box_rect.intersects(my_rect) and box_rect.get_center().y < my_rect.get_center().y:
			destroy()
			return

func destroy() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true

	if hitbox:
		hitbox.set_deferred("monitoring", false)
		hitbox.set_deferred("monitorable", false)
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.set_deferred("disabled", true)
	if _grass_particles:
		_grass_particles.emitting = false

	_spawn_smoke_particles()
	_play_destroy_sfx()

	if is_inside_tree() and sprite:
		var break_tween: Tween = create_tween()
		if break_tween:
			break_tween.parallel().tween_property(sprite, "scale", Vector2(1.5, 0.25), 0.08)
			break_tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.14)
			break_tween.tween_callback(queue_free)
			return
	queue_free()

func _spawn_smoke_particles() -> void:
	if not is_inside_tree():
		return
	var target_parent: Node = get_tree().current_scene if get_tree() and get_tree().current_scene else get_parent()
	if not target_parent:
		return

	var smoke := CPUParticles2D.new()
	smoke.name = "DestroySmokeParticles"
	smoke.global_position = global_position + Vector2(0.0, 6.0)
	smoke.z_index = 6
	smoke.one_shot = true
	smoke.explosiveness = 0.45
	smoke.amount = 22
	smoke.lifetime = 0.95
	smoke.randomness = 0.35
	smoke.local_coords = false
	smoke.direction = Vector2(0.0, -1.0)
	smoke.spread = 38.0
	smoke.gravity = Vector2(0.0, -35.0)
	smoke.initial_velocity_min = 18.0
	smoke.initial_velocity_max = 46.0
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 4.2

	var grad := Gradient.new()
	grad.set_color(0, Color(0.18, 0.18, 0.20, 0.92))
	grad.set_color(1, Color(0.07, 0.07, 0.08, 0.0))
	smoke.color_ramp = grad

	target_parent.add_child(smoke)
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)

func _play_destroy_sfx() -> void:
	if has_node("/root/GameManager"):
		var audio := AudioStreamPlayer.new()
		audio.stream = SOM_QUEBRAR
		audio.bus = &"SFX"
		audio.volume_db = -4.0
		get_node("/root/GameManager").add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)

func _on_hitbox_body_entered(body: Node2D) -> void:
	_try_damage_body(body)

func _try_damage_body(body: Node2D) -> void:
	if _is_destroyed or not body or not body.is_in_group("player"):
		return
	if "is_invulnerable" in body and body.is_invulnerable:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
