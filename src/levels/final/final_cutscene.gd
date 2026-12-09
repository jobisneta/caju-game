class_name FinalCutscene
extends Node2D

## Controlador da cutscene final do Caju Game (assets/art/world/final.tscn).
## Sequência 100% automática, puramente visual e sonora:
## 1. Caju começa em cima do muro e pula para o chão.
## 2. Caminha até Human aparecer na câmera e se aproxima devagar dele.
## 3. Ouve o assobio de Kiki (assobio_kiki.wav) e se vira.
## 4. A câmera desliza até o muro onde Kiki e Tody o esperam.
## 5. Caju dá uma última olhada para Human e corre de volta para os amigos.
## 6. Fade-out com "Fim — Obrigado por jogar!" e retorno ao Menu Principal.

const KIKI_SCENE = preload("res://src/entities/player/kiki.tscn")
const TODY_SCENE = preload("res://src/entities/player/tody.tscn")
const SOM_PULO = preload("res://assets/sounds/pulo.wav")
const SOM_ASSOBIO = preload("res://assets/sounds/assobio_kiki.wav")
const MUSICA_FINAL = preload("res://assets/sounds/musica_inicial.mp3")
const EXCLAMATION_TEX = preload("res://assets/art/ui/exclamacao.png")
const FONT = preload("res://assets/art/ui/PixelifySans-VariableFont_wght.ttf")

const CAMERA_MIN_X: float = 96.0
const CAMERA_MAX_X: float = 480.0
const CAMERA_WALL_Y: float = 130.0
const CAMERA_GROUND_Y: float = 162.0
const CAMERA_ZOOM: Vector2 = Vector2(1.65, 1.65)

var _caju: CharacterBody2D = null
var _kiki: CharacterBody2D = null
var _tody: CharacterBody2D = null
var _muro: Node2D = null
var _human: Node2D = null
var _camera: Camera2D = null
var _fade_rect: ColorRect = null
var _end_box: VBoxContainer = null
var _can_skip_end: bool = false
var _exiting_to_menu: bool = false
var _ground_caju_y: float = 168.0
var _muro_top_y: float = 119.0

func _ready() -> void:
	if has_node("/root/GameManager"):
		GameManager.clear_players()

	_find_scene_nodes()
	_setup_ground_fill()
	_setup_cutscene_camera()
	_setup_characters()
	_setup_cinema_ui()
	_setup_music()

	call_deferred("_run_cutscene")

func _find_scene_nodes() -> void:
	_caju = get_node_or_null("Arvores/Caju") as CharacterBody2D
	if not _caju:
		_caju = find_child("Caju", true, false) as CharacterBody2D
	_muro = get_node_or_null("Muro") as Node2D
	_human = get_node_or_null("Human") as Node2D

	var ground: Node2D = get_node_or_null("Ground") as Node2D
	if ground:
		_ground_caju_y = ground.global_position.y - 12.0
	if _muro:
		var col: CollisionShape2D = _muro.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col and col.shape is RectangleShape2D:
			_muro_top_y = col.global_position.y - (col.shape as RectangleShape2D).size.y * 0.5

func _setup_ground_fill() -> void:
	# Garante preenchimento contínuo de grama abaixo de y=185 quando a câmera abaixa
	var fill := Polygon2D.new()
	fill.name = "GroundExtensionFill"
	fill.color = Color(0.29, 0.52, 0.20, 1.0)
	fill.z_index = -1
	fill.polygon = PackedVector2Array([
		Vector2(-100, 184),
		Vector2(800, 184),
		Vector2(800, 260),
		Vector2(-100, 260),
	])
	add_child(fill)

func _setup_cutscene_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "CutsceneCamera"
	_camera.zoom = CAMERA_ZOOM
	_camera.limit_left = 0
	_camera.limit_right = 640
	_camera.limit_top = 0
	_camera.limit_bottom = 225
	_camera.position_smoothing_enabled = false
	_camera.global_position = Vector2(CAMERA_MIN_X, CAMERA_WALL_Y)
	add_child(_camera)
	_camera.enabled = true
	_camera.make_current()

func _setup_characters() -> void:
	if is_instance_valid(_caju):
		_freeze_character(_caju)
		_caju.z_index = 5
		_play_anim(_caju, "idle", false)

	# Instancia Kiki e Tody no chão próximos ao muro (ocultos até o assobio)
	_kiki = KIKI_SCENE.instantiate() as CharacterBody2D
	_kiki.name = "KikiCutscene"
	_kiki.global_position = Vector2(58.0, _ground_caju_y + 1.0)
	_kiki.z_index = 5
	_kiki.visible = false
	add_child(_kiki)
	_freeze_character(_kiki)
	_play_anim(_kiki, "idle", false)

	_tody = TODY_SCENE.instantiate() as CharacterBody2D
	_tody.name = "TodyCutscene"
	_tody.global_position = Vector2(82.0, _ground_caju_y)
	_tody.z_index = 5
	_tody.visible = false
	add_child(_tody)
	_freeze_character(_tody)
	_play_anim(_tody, "idle", false)

	# Limpa qualquer registro automático feito no _ready dos personagens
	if has_node("/root/GameManager"):
		GameManager.clear_players()

func _freeze_character(ch: CharacterBody2D) -> void:
	if not is_instance_valid(ch):
		return
	ch.set_physics_process(false)
	ch.set_process(false)
	ch.set_process_unhandled_input(false)
	if "is_active" in ch:
		ch.is_active = false
	if "camera" in ch and is_instance_valid(ch.camera):
		ch.camera.enabled = false
	if "interact_indicator" in ch and is_instance_valid(ch.interact_indicator):
		ch.interact_indicator.visible = false

func _setup_cinema_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CinemaLayer"
	layer.layer = 50
	add_child(layer)

	# Barras cinematográficas sutis
	var top_bar := ColorRect.new()
	top_bar.color = Color(0, 0, 0, 1)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 12
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top_bar)

	var bottom_bar := ColorRect.new()
	bottom_bar.color = Color(0, 0, 0, 1)
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_top = -12
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom_bar)

	# Fade-in / Fade-out overlay
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.color = Color(0, 0, 0, 1)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)

	# Texto de encerramento
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	_end_box = VBoxContainer.new()
	_end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_box.add_theme_constant_override("separation", 6)
	_end_box.modulate.a = 0.0
	_end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_end_box)

	var title := Label.new()
	title.text = "Fim"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	_end_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Obrigado por jogar!"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font", FONT)
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	_end_box.add_child(subtitle)

func _setup_music() -> void:
	if has_node("/root/MusicManager"):
		MusicManager.tocar_musica(MUSICA_FINAL, -10.0)

func _play_sfx(stream: AudioStream, volume_db: float = -4.0) -> void:
	if not stream:
		return
	if has_node("/root/SettingsManager") and not SettingsManager.sound_enabled:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = &"SFX"
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

func _play_anim(ch: CharacterBody2D, anim_name: String, flip_h: bool, speed_scale: float = 1.0) -> void:
	if not is_instance_valid(ch) or not ("anim" in ch) or not is_instance_valid(ch.anim):
		return
	ch.anim.flip_h = flip_h
	ch.anim.speed_scale = speed_scale
	if ch.anim.sprite_frames and ch.anim.sprite_frames.has_animation(anim_name):
		ch.anim.play(anim_name)

func _show_exclamation(target: Node2D, duration: float = 0.65) -> void:
	if not is_instance_valid(target):
		return
	var sp := Sprite2D.new()
	sp.texture = EXCLAMATION_TEX
	sp.position = Vector2(0.0, -24.0)
	sp.z_index = 20
	sp.scale = Vector2(0.4, 0.4)
	target.add_child(sp)
	var tw := sp.create_tween()
	tw.tween_property(sp, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(duration)
	tw.tween_property(sp, "modulate:a", 0.0, 0.18)
	tw.tween_callback(sp.queue_free)

func _walk_caju_to(target_x: float, speed_px: float, follow_camera: bool, cam_lead_x: float = 24.0, anim_speed: float = 1.0) -> void:
	if not is_instance_valid(_caju):
		return
	var start_x: float = _caju.global_position.x
	var dist: float = absf(target_x - start_x)
	if dist < 1.0:
		return
	var going_left: bool = target_x < start_x
	var duration: float = dist / maxf(10.0, speed_px)
	_play_anim(_caju, "walk", going_left, anim_speed)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_caju, "global_position:x", target_x, duration).set_trans(Tween.TRANS_LINEAR)
	if follow_camera and is_instance_valid(_camera):
		var target_cam_x: float = clampf(target_x + cam_lead_x, CAMERA_MIN_X, CAMERA_MAX_X)
		tw.tween_property(_camera, "global_position:x", target_cam_x, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

func _jump_caju_off_wall() -> void:
	if not is_instance_valid(_caju):
		return
	# Pequeno passo até a beirada do muro
	await _walk_caju_to(42.0, 42.0, false, 0.0, 0.85)
	if not is_inside_tree():
		return

	_play_anim(_caju, "jump", false, 1.0)
	_play_sfx(SOM_PULO, -6.0)

	var start_pos: Vector2 = _caju.global_position
	var end_pos := Vector2(78.0, _ground_caju_y)
	var peak_y: float = start_pos.y - 18.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_caju, "global_position:x", lerpf(start_pos.x, end_pos.x, 0.45), 0.22).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(_caju, "global_position:y", peak_y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tw.chain().set_parallel(true)
	tw.tween_property(_caju, "global_position:x", end_pos.x, 0.34).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(_caju, "global_position:y", end_pos.y, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(_camera):
		tw.tween_property(_camera, "global_position:y", CAMERA_GROUND_Y, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

	if is_inside_tree():
		_play_anim(_caju, "idle", false, 1.0)

func _pan_camera_to(target_x: float, duration: float) -> void:
	if not is_instance_valid(_camera):
		return
	var clamped_x: float = clampf(target_x, CAMERA_MIN_X, CAMERA_MAX_X)
	var tw := create_tween()
	tw.tween_property(_camera, "global_position:x", clamped_x, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

func _kiki_happy_hop() -> void:
	if not is_instance_valid(_kiki):
		return
	var base_y: float = _kiki.global_position.y
	_play_anim(_kiki, "jump", false, 1.0)
	var tw := create_tween()
	tw.tween_property(_kiki, "global_position:y", base_y - 10.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_kiki, "global_position:y", base_y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_play_anim(_kiki, "idle", false, 1.0)
	)

func _run_cutscene() -> void:
	# 1. Fade-in suave no muro com Caju
	var fade_in := create_tween()
	fade_in.tween_property(_fade_rect, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await fade_in.finished
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return

	# 2. Caju pula do muro para o chão e a câmera abaixa para o nível do chão
	await _jump_caju_off_wall()
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return

	# 3. Caminha até a parte inferior de Human aparecer claramente na câmera
	var human_x: float = _human.global_position.x if is_instance_valid(_human) else 375.0
	var spot_x: float = human_x - 110.0 # ~265
	await _walk_caju_to(spot_x, 68.0, true, 42.0, 1.0)
	if not is_inside_tree():
		return

	# Pausa ao avistar Human
	_play_anim(_caju, "idle", false, 1.0)
	await get_tree().create_timer(0.70).timeout
	if not is_inside_tree():
		return

	# 4. Caminha devagar na direção de Human
	var slow_target_x: float = human_x - 62.0 # ~313
	await _walk_caju_to(slow_target_x, 24.0, true, 16.0, 0.55)
	if not is_inside_tree():
		return

	# 5. Escuta o assobio de Kiki!
	_play_anim(_caju, "idle", false, 1.0)
	_play_sfx(SOM_ASSOBIO, -2.0)
	if is_instance_valid(_kiki):
		_kiki.visible = true
	if is_instance_valid(_tody):
		_tody.visible = true

	await get_tree().create_timer(0.22).timeout
	if not is_inside_tree():
		return

	# Caju se vira surpreso na direção dos amigos
	_play_anim(_caju, "idle", true, 1.0)
	_show_exclamation(_caju, 0.65)
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return

	# 6. Câmera volta suavemente para perto do muro onde Kiki e Tody esperam no chão
	await _pan_camera_to(CAMERA_MIN_X, 1.25)
	if not is_inside_tree():
		return

	_kiki_happy_hop()
	await get_tree().create_timer(1.55).timeout
	if not is_inside_tree():
		return

	# 7. Câmera volta para Caju; ele dá uma última olhada para Human
	var caju_cam_x: float = clampf(_caju.global_position.x + 16.0, CAMERA_MIN_X, CAMERA_MAX_X)
	await _pan_camera_to(caju_cam_x, 0.95)
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.20).timeout
	if not is_inside_tree():
		return
	_play_anim(_caju, "idle", false, 1.0)
	await get_tree().create_timer(1.25).timeout
	if not is_inside_tree():
		return

	# 8. Caju se vira e volta alegremente até Kiki e Tody no chão
	await _walk_caju_to(108.0, 92.0, true, -14.0, 1.25)
	if not is_inside_tree():
		return

	_play_anim(_caju, "idle", true, 1.0)
	_kiki_happy_hop()
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

	# 9. Fade-out final e mensagem "Fim — Obrigado por jogar!"
	var fade_out := create_tween()
	fade_out.tween_property(_fade_rect, "color:a", 1.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fade_out.finished
	if not is_inside_tree():
		return

	var text_tw := create_tween()
	text_tw.tween_property(_end_box, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await text_tw.finished
	if not is_inside_tree():
		return

	_can_skip_end = true
	await get_tree().create_timer(2.8).timeout
	if is_inside_tree():
		_finish_to_menu()

func _finish_to_menu() -> void:
	if _exiting_to_menu:
		return
	_exiting_to_menu = true
	if has_node("/root/GameManager"):
		GameManager.delete_save()
	get_tree().change_scene_to_file("res://src/ui/menu_principal.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if _can_skip_end and not _exiting_to_menu:
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			_finish_to_menu()
