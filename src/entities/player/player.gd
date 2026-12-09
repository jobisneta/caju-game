class_name Player
extends CharacterBody2D

## 2D Platformer Player Controller for Caju Game.
## Features kinematic jump physics, coyote time, jump buffering,
## smooth acceleration/friction, and decoupled active/inactive state handling.

signal activated
signal deactivated
signal health_changed(current: int, max_val: int)
signal interacted(target: Node2D)

@export_group("Identity")
@export var character_id: String = "caju"
@export var character_name: String = "Caju"
@export var portrait_texture: Texture2D = null

@export_group("Glide Mechanics")
@export var can_glide: bool = false
@export var glide_max_fall_speed: float = 35.0
@export var glide_gravity_scale: float = 0.15

@export_group("Push Mechanics")
@export var can_push_crates: bool = false
@export var push_speed: float = 60.0

@export_group("Health")
@export var max_health: int = 3
@export var current_health: int = 3

@export_group("Movement")
@export var speed: float = 120.0
@export var acceleration: float = 900.0
@export var friction: float = 800.0

@export_group("Kinematic Jump")
@export var jump_height: float = 48.0
@export var jump_time_to_peak: float = 0.32
@export var jump_time_to_descent: float = 0.26

@export_group("Game Feel")
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.10
@export var damage_knockback_impulse: float = 140.0

@export_group("State")
@export var is_active: bool = false

@onready var som_pulo = get_node_or_null("som_pulo")


var na_escada: bool = false
var is_gliding: bool = false
const VELOCIDADE_ESCALADA = 150.0 # Ajuste a velocidade como preferir
const EXCLAMATION_TEXTURE: Texture2D = preload("res://assets/art/ui/exclamacao.png")
const INDICATOR_BASE_OFFSET: Vector2 = Vector2(0.0, -24.0)



var na_cortina: bool = false
var cortina_atual: Node2D = null
var ancora_atual: Marker2D = null

var is_invulnerable: bool = false
var last_safe_position: Vector2 = Vector2.ZERO
var interact_indicator: Sprite2D = null
var _indicator_time: float = 0.0
var _is_interacting: bool = false
var _is_digging: bool = false
var jump_locked: bool = false
@export var respawn_freeze_duration: float = 0.45
var _respawn_lock_timer: float = 0.0

# Internal kinematics
var jump_velocity: float
var jump_gravity: float
var fall_gravity: float

# Timers
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = false

# Node references with fallback for node name variations
@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") if get_node_or_null("AnimatedSprite2D") else get_node_or_null("AnimatedSprite2D2")
@onready var camera: Camera2D = get_node_or_null("Camera2D")
@onready var som_derrota: AudioStreamPlayer = get_node_or_null("SomDerrota")
@onready var som_cavando: AudioStreamPlayer2D = get_node_or_null("som_cavando")

var _base_sprite_frames: SpriteFrames = null

func _ready() -> void:
	add_to_group("player")
	_calculate_kinematics()
	_setup_interact_indicator()
	last_safe_position = global_position

	if anim and anim.sprite_frames:
		_base_sprite_frames = anim.sprite_frames
	_apply_equipped_skin()

	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if bus.has_signal("skin_changed") and not bus.skin_changed.is_connected(_on_skin_changed):
			bus.skin_changed.connect(_on_skin_changed)
	
	# Register with GameManager if present and sync shared health
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.register_player(self)
		current_health = gm.shared_health
	
	if is_active:
		make_active()
	else:
		make_inactive()

func _apply_equipped_skin() -> void:
	if character_id != "caju" or not has_node("/root/GameManager"):
		return
	var gm = get_node("/root/GameManager")
	if anim and _base_sprite_frames and gm.has_method("build_caju_sprite_frames"):
		var prev_anim: StringName = anim.animation
		var prev_frame: int = anim.frame
		var was_playing: bool = anim.is_playing()
		anim.sprite_frames = gm.build_caju_sprite_frames(_base_sprite_frames)
		if anim.sprite_frames and anim.sprite_frames.has_animation(prev_anim):
			anim.animation = prev_anim
			anim.frame = mini(prev_frame, maxi(0, anim.sprite_frames.get_frame_count(prev_anim) - 1))
			if was_playing:
				anim.play(prev_anim)
	if gm.has_method("get_caju_portrait_texture"):
		portrait_texture = gm.get_caju_portrait_texture()

func _on_skin_changed(_skin_id: String) -> void:
	_apply_equipped_skin()

func _setup_interact_indicator() -> void:
	interact_indicator = get_node_or_null("InteractIndicator") as Sprite2D
	if not interact_indicator:
		interact_indicator = Sprite2D.new()
		interact_indicator.name = "InteractIndicator"
		interact_indicator.texture = EXCLAMATION_TEXTURE
		interact_indicator.position = INDICATOR_BASE_OFFSET
		interact_indicator.z_index = 15
		interact_indicator.visible = false
		add_child(interact_indicator)

func _calculate_kinematics() -> void:
	jump_velocity = - (2.0 * jump_height) / jump_time_to_peak
	jump_gravity = (2.0 * jump_height) / (jump_time_to_peak * jump_time_to_peak)
	fall_gravity = (2.0 * jump_height) / (jump_time_to_descent * jump_time_to_descent)

func _physics_process(delta: float) -> void:
	# Track safe ground position for fall respawns
	if is_on_floor() and not na_escada and not na_cortina:
		last_safe_position = global_position

	# Update coyote time
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = max(0.0, _coyote_timer - delta)
	
	# Update jump buffer and respawn freeze timer
	_jump_buffer_timer = max(0.0, _jump_buffer_timer - delta)
	_respawn_lock_timer = maxf(0.0, _respawn_lock_timer - delta)
	
	if is_active:
		_process_active_input(delta)
	else:
		_process_inactive_physics(delta)
	
	# --- LÓGICA DE ESCADA VS GRAVIDADE ---
	if na_escada:
		is_gliding = false
		if is_active:
			# Somente o personagem ativo pode subir/descer a escada
			# Suporta perfeitamente WASD (W/S) e setas direcionais (Cima/Baixo)
			var move_dir: float = 0.0
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_action_pressed("jump") or Input.is_action_pressed("ui_up"):
				move_dir -= 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_action_pressed("ui_down"):
				move_dir += 1.0
			velocity.y = move_dir * VELOCIDADE_ESCALADA
		else:
			# Personagem inativo fica parado na escada (sem gravidade, sem movimento)
			velocity.y = 0.0
			velocity.x = 0.0
	else:
		var gravity: float = jump_gravity if velocity.y < 0.0 else fall_gravity
		if not is_on_floor():
			if can_glide and is_active and velocity.y > 0.0 and Input.is_action_pressed("jump"):
				is_gliding = true
				velocity.y += gravity * glide_gravity_scale * delta
				if velocity.y > glide_max_fall_speed:
					velocity.y = glide_max_fall_speed
			else:
				is_gliding = false
				velocity.y += gravity * delta
		else:
			is_gliding = false
			
	if na_cortina:
		# 1. Prende e suaviza a posição do Caju ao marcador da cortina a 60 FPS
		if is_instance_valid(ancora_atual):
			global_position = global_position.lerp(ancora_atual.global_position, clampf(20.0 * delta, 0.0, 1.0))
		
		# 2. Virar o sprite dependendo da direção do balanço
		if is_instance_valid(cortina_atual) and cortina_atual.has_method("get_swing_velocity"):
			var swing_vel: float = cortina_atual.get_swing_velocity()
			if swing_vel > 0.05:
				if anim:
					anim.flip_h = true
			elif swing_vel < -0.05:
				if anim:
					anim.flip_h = false
		elif is_instance_valid(cortina_atual) and cortina_atual.rotation != 0.0:
			if cortina_atual.rotation > 0:
				if anim:
					anim.flip_h = true
			elif cortina_atual.rotation < 0:
				if anim:
					anim.flip_h = false
			
		# 3. Animação de segurar (Caju usa a animação "climb")
		if anim and anim.animation != "climb":
			anim.play("climb")
			
		# 4. Lógica para pular da cortina com transferência de impulso horizontal
		if _is_jump_just_pressed():
			var forca_horizontal: float = 0.0
			if is_instance_valid(cortina_atual):
				if cortina_atual.has_method("get_swing_velocity"):
					var swing_factor: float = cortina_atual.get_swing_velocity()
					forca_horizontal = swing_factor * 260.0
				elif cortina_atual.rotation != 0.0:
					forca_horizontal = sin(cortina_atual.rotation) * 450.0
					
				if cortina_atual.has_method("soltar_cortina"):
					cortina_atual.soltar_cortina()
					
			na_cortina = false
			cortina_atual = null
			ancora_atual = null
			
			velocity.y = jump_velocity
			if som_pulo:
				som_pulo.play()
			if abs(forca_horizontal) >= 30.0:
				velocity.x = forca_horizontal
			else:
				var dir: float = _get_horizontal_input()
				velocity.x = dir * speed
				
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			
		return
			
	# Check landing for signals
	if not _was_on_floor and is_on_floor():
		if has_node("/root/EventBus"):
			get_node("/root/EventBus").player_landed.emit(self)
	_was_on_floor = is_on_floor()
	
	move_and_slide()
	_handle_push_crates(delta)
	_update_animation()
	_update_interact_indicator(delta)

func _process_active_input(delta: float) -> void:
	if _respawn_lock_timer > 0.0:
		velocity.x = 0.0
		_jump_buffer_timer = 0.0
		return

	if _is_interacting or _is_digging:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		return

	# Horizontal movement with acceleration and friction
	var direction: float = _get_horizontal_input()
	if direction != 0.0:
		velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)
		if anim:
			anim.flip_h = (direction < 0.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	
	# Register jump buffer
	if not jump_locked and _is_jump_just_pressed():
		_jump_buffer_timer = jump_buffer_time
	elif jump_locked:
		_jump_buffer_timer = 0.0
	
	# Execute jump when buffer is valid and either on floor or in coyote time
	# (Não permite pular se estiver no meio da escada ou com pulo travado)
	if not jump_locked and _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not na_escada:
		_execute_jump()
	
	# Variable jump height: release early to perform micro-jumps
	if _is_jump_just_released() and velocity.y < 0.0:
		velocity.y *= 0.5

	# Interaction with items / objects (Key 'P' / 'E')
	if Input.is_action_just_pressed("interact"):
		interact_with_nearby()

func get_nearby_interactable() -> Node2D:
	if not is_inside_tree():
		return null
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 28.0
	query.shape = shape
	query.transform = global_transform
	query.collide_with_areas = true
	query.collide_with_bodies = true
	# Layer 10 (interactables, bit 10 = 512) + Layer 1 (world = 1) + Layer 4 (collectibles = 8)
	query.collision_mask = 512 | 1 | 8
	
	var results = space_state.intersect_shape(query, 16)
	for hit in results:
		var collider = hit.collider
		if collider is Node2D and collider != self and collider.has_method("interact"):
			if not collider.has_method("can_interact") or collider.can_interact(self):
				return collider as Node2D
	
	# Checagem adicional: nós no grupo "interactable" no alcance
	var interactables = get_tree().get_nodes_in_group("interactable")
	for node in interactables:
		if node is Node2D and node != self and global_position.distance_to(node.global_position) <= 36.0:
			if node.has_method("interact"):
				if not node.has_method("can_interact") or node.can_interact(self):
					return node as Node2D
	return null

func _update_interact_indicator(delta: float) -> void:
	if not interact_indicator:
		return
	var should_show: bool = is_active and not na_cortina and not _is_interacting and not _is_digging and get_nearby_interactable() != null
	interact_indicator.visible = should_show
	if should_show:
		_indicator_time += delta
		interact_indicator.position = INDICATOR_BASE_OFFSET + Vector2(0.0, sin(_indicator_time * 6.0) * 2.0)
	else:
		_indicator_time = 0.0
		interact_indicator.position = INDICATOR_BASE_OFFSET

func interact_with_nearby() -> bool:
	if not is_inside_tree() or _is_interacting or _is_digging:
		return false
	var target: Node2D = get_nearby_interactable()
	if target:
		if target.has_method("uses_hit_animation") and target.uses_hit_animation() and anim and anim.sprite_frames and anim.sprite_frames.has_animation("interact"):
			_perform_hit_interaction(target)
			return true
		target.interact(self)
		interacted.emit(target)
		if has_node("/root/EventBus"):
			get_node("/root/EventBus").player_interacted.emit(self, target)
		return true

	if has_node("/root/EventBus"):
		get_node("/root/EventBus").player_interacted.emit(self, null)
	return false

func play_digging_animation(duration: float, target_x: float) -> void:
	if not is_inside_tree():
		return
	_is_digging = true
	if interact_indicator:
		interact_indicator.visible = false
	if anim:
		if absf(target_x - global_position.x) > 1.0:
			anim.flip_h = (target_x < global_position.x)
		if anim.sprite_frames and anim.sprite_frames.has_animation("digging"):
			anim.play("digging")
	if som_cavando:
		som_cavando.pitch_scale = 7
		som_cavando.play()
	var tree: SceneTree = get_tree()
	if tree:
		await tree.create_timer(maxf(0.1, duration)).timeout
	if som_cavando and som_cavando.playing:
		som_cavando.stop()
	_is_digging = false

func _perform_hit_interaction(target: Node2D) -> void:
	_is_interacting = true
	if interact_indicator:
		interact_indicator.visible = false
	if anim and is_instance_valid(target):
		anim.flip_h = (target.global_position.x < global_position.x)
		anim.play("interact")

	var tree: SceneTree = get_tree()
	if tree:
		await tree.create_timer(0.20).timeout

	if not is_inside_tree() or not _is_interacting:
		_is_interacting = false
		return

	if is_instance_valid(target) and target.has_method("interact"):
		target.interact(self)
		interacted.emit(target)
		if has_node("/root/EventBus"):
			get_node("/root/EventBus").player_interacted.emit(self, target)

	if tree:
		await tree.create_timer(0.30).timeout
	_is_interacting = false

func _process_inactive_physics(delta: float) -> void:
	# Inactive character decelerates smoothly and maintains physics
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)

func _execute_jump() -> void:
	velocity.y = jump_velocity
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	if som_pulo:
		som_pulo.play()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").player_jumped.emit(self)

func _get_horizontal_input() -> float:
	var axis: float = 0.0
	if Input.is_action_pressed("right") or Input.is_action_pressed("move_right"):
		axis += 1.0
	if Input.is_action_pressed("left") or Input.is_action_pressed("move_left"):
		axis -= 1.0
	return axis

func _is_jump_just_pressed() -> bool:
	return Input.is_action_just_pressed("jump")

func _is_jump_just_released() -> bool:
	return Input.is_action_just_released("jump")

func _update_animation() -> void:
	if not anim:
		return

	if _is_digging and anim.sprite_frames and anim.sprite_frames.has_animation("digging"):
		if anim.animation != "digging":
			anim.play("digging")
		return

	if _is_interacting and anim.sprite_frames and anim.sprite_frames.has_animation("interact"):
		if anim.animation != "interact":
			anim.play("interact")
		return
	
	# --- PRIORIDADE MÁXIMA: Escada ---
	if na_escada:
		if abs(velocity.y) > 1.0:
			anim.play("climb")
		else:
			# Parado na escada: mostra frame da animação climb sem animar
			if anim.animation != "climb":
				anim.play("climb")
			anim.pause()
		return # Interrompe aqui para não rodar mais nada!
	
	# --- Restantes animações (Chão / Pulo / Planar) ---
	if is_on_floor():
		if abs(velocity.x) > 5.0:
			anim.play("walk")
		else:
			anim.play("idle")
	else:
		if is_gliding:
			anim.play("glide")
		else:
			anim.play("jump")

var _camera_glide_tween: Tween = null

func make_active() -> void:
	is_active = true
	if camera:
		camera.enabled = true
		camera.make_current()
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").active_player = self
	activated.emit()

func glide_camera_from(from_world_pos: Vector2) -> void:
	if not camera or not is_inside_tree():
		return
	if _camera_glide_tween and _camera_glide_tween.is_valid():
		_camera_glide_tween.kill()
	camera.offset = Vector2.ZERO
	camera.force_update_scroll()
	var target_world_pos: Vector2 = camera.get_screen_center_position()
	var delta_vec: Vector2 = from_world_pos - target_world_pos
	if delta_vec.length() < 4.0:
		return
	camera.offset = delta_vec
	camera.reset_smoothing()
	var duration: float = clampf(delta_vec.length() / 460.0, 0.25, 0.60)
	_camera_glide_tween = create_tween()
	_camera_glide_tween.tween_property(camera, "offset", Vector2.ZERO, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func make_inactive() -> void:
	is_active = false
	_is_interacting = false
	_is_digging = false
	if _camera_glide_tween and _camera_glide_tween.is_valid():
		_camera_glide_tween.kill()
	if som_cavando and som_cavando.playing:
		som_cavando.stop()
	if camera:
		camera.offset = Vector2.ZERO
		camera.enabled = false
	if interact_indicator:
		interact_indicator.visible = false
	deactivated.emit()

func set_camera_limits(left: int, right: int, top: int, bottom: int) -> void:
	if camera:
		camera.limit_left = left
		camera.limit_right = right
		camera.limit_top = top
		camera.limit_bottom = bottom

func take_damage(amount: int = 1, force: bool = false) -> void:
	if is_invulnerable and not force:
		return
	_is_interacting = false
	_is_digging = false
		
	var is_lethal: bool = false
	if is_inside_tree() and has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.shared_health - amount <= 0:
			is_lethal = true
		gm.take_shared_damage(amount)
		current_health = gm.shared_health
	else:
		current_health = clampi(current_health - amount, 0, max_health)
		if current_health <= 0:
			is_lethal = true
		
	health_changed.emit(current_health, max_health)
	if is_inside_tree() and has_node("/root/EventBus"):
		get_node("/root/EventBus").player_health_changed.emit(self, current_health, max_health)
		
	# Só ativa invulnerabilidade se o personagem sobreviveu ao dano
	if not is_lethal:
		trigger_invulnerability(1.0)
		velocity.y = -damage_knockback_impulse
		if na_escada:
			na_escada = false
	else:
		if som_derrota:
			som_derrota.play()

func heal(amount: int = 1) -> void:
	if is_inside_tree() and has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.heal_shared(amount)
		current_health = gm.shared_health
	else:
		current_health = clampi(current_health + amount, 0, max_health)
		
	health_changed.emit(current_health, max_health)
	if is_inside_tree() and has_node("/root/EventBus"):
		get_node("/root/EventBus").player_health_changed.emit(self, current_health, max_health)

func set_health(val: int) -> void:
	current_health = clampi(val, 0, max_health)
	if is_inside_tree() and has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.shared_health = current_health
		
	health_changed.emit(current_health, max_health)
	if is_inside_tree() and has_node("/root/EventBus"):
		get_node("/root/EventBus").player_health_changed.emit(self, current_health, max_health)

func trigger_invulnerability(duration: float = 1.0) -> void:
	if not is_inside_tree():
		return
	is_invulnerable = true
	var tween = create_tween()
	if tween:
		for i in range(int(duration / 0.16)):
			tween.tween_property(self, "modulate:a", 0.3, 0.08)
			tween.tween_property(self, "modulate:a", 1.0, 0.08)
	var tree = get_tree()
	if tree:
		await tree.create_timer(duration).timeout
	if is_inside_tree():
		is_invulnerable = false
		modulate.a = 1.0

func respawn_at_last_safe_position() -> void:
	if na_cortina:
		if is_instance_valid(cortina_atual) and cortina_atual.has_method("soltar_cortina"):
			cortina_atual.soltar_cortina()
		na_cortina = false
		cortina_atual = null
		ancora_atual = null
	if last_safe_position != Vector2.ZERO:
		global_position = last_safe_position
		reset_physics_interpolation()
	velocity = Vector2.ZERO
	_jump_buffer_timer = 0.0
	_respawn_lock_timer = respawn_freeze_duration
	trigger_invulnerability(1.2)

func _exit_tree() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").unregister_player(self)

func _handle_push_crates(delta: float) -> void:
	if not is_active or not can_push_crates:
		return
	
	var input_dir: float = _get_horizontal_input()
	if input_dir == 0.0:
		return
		
	for i in range(get_slide_collision_count()):
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		if collider and collider.has_method("push"):
			var normal = collision.get_normal()
			# Colisão horizontal na direção oposta à normal (ou seja, jogador indo contra a caixa)
			if abs(normal.x) > 0.6 and sign(-normal.x) == sign(input_dir):
				var pushed = collider.push(Vector2(input_dir, 0.0), push_speed, delta, self)
				if pushed:
					velocity.x = input_dir * push_speed
					
func agarrar_cortina(cortina: Node2D, ancora: Marker2D) -> void:
	# Só agarra se não estiver já pendurado e se estiver a cair (opcional, evita agarrar de baixo para cima)
	if not na_cortina:
		na_cortina = true
		cortina_atual = cortina
		ancora_atual = ancora
		if is_instance_valid(ancora):
			global_position = ancora.global_position
		
		# Zera a velocidade do Caju para ele parar de cair
		velocity = Vector2.ZERO
		is_gliding = false
