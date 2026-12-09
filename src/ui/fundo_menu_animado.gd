class_name FundoMenuAnimado
extends Control

## Fundo 2D animado reutilizável para as telas de menu (320x180 pixel art).
## Usa fundo.png como base e adiciona:
## - Brilho suave de raios de sol
## - Pétalas e pólen flutuando com o vento (CPUParticles2D)
## - Borboletas em pixel art voando em ondas suaves
## - Caju passeando pelo gramado usando a skin equipada (opcional via show_caju)

const TEXTURE_FUNDO = preload("res://assets/art/ui/fundo.png")

@export var show_caju: bool = true

var _sun_beams: Array[Polygon2D] = []
var _butterflies: Array[Dictionary] = []
var _caju_sprite: Sprite2D = null
var _caju_walk_tex: Texture2D = null
var _caju_idle_tex: Texture2D = null
var _caju_atlas: AtlasTexture = null
var _caju_walking: bool = true
var _caju_state_timer: float = 4.0
var _caju_anim_timer: float = 0.0
var _caju_frame: int = 0
var _caju_dir: float = 1.0
var _time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

	_build_base_background()
	_build_sunbeams()
	_build_wind_particles()
	_build_butterflies()
	if show_caju:
		_build_caju_walker()
		if has_node("/root/EventBus"):
			var bus = get_node("/root/EventBus")
			if bus.has_signal("skin_changed") and not bus.skin_changed.is_connected(_on_skin_changed):
				bus.skin_changed.connect(_on_skin_changed)

func _build_base_background() -> void:
	var bg := TextureRect.new()
	bg.name = "BaseFundo"
	bg.texture = TEXTURE_FUNDO
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_sunbeams() -> void:
	var beam_configs := [
		{
			"points": PackedVector2Array([Vector2(30, 0), Vector2(85, 0), Vector2(35, 180), Vector2(-15, 180)]),
			"color": Color(1.0, 0.98, 0.72, 0.07),
		},
		{
			"points": PackedVector2Array([Vector2(175, 0), Vector2(240, 0), Vector2(185, 180), Vector2(125, 180)]),
			"color": Color(1.0, 0.98, 0.72, 0.06),
		},
	]
	for i in range(beam_configs.size()):
		var beam := Polygon2D.new()
		beam.name = "SunBeam%d" % i
		beam.polygon = beam_configs[i]["points"]
		beam.color = beam_configs[i]["color"]
		add_child(beam)
		_sun_beams.append(beam)

func _build_wind_particles() -> void:
	# Pétalas brancas e pólen dourado flutuando suavemente na brisa
	var particles := CPUParticles2D.new()
	particles.name = "PetalsParticles"
	particles.position = Vector2(160, 0)
	particles.amount = 18
	particles.lifetime = 7.5
	particles.preprocess = 6.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(180, 10)
	particles.direction = Vector2(0.85, 0.52)
	particles.spread = 18.0
	particles.gravity = Vector2(0.0, 2.5)
	particles.initial_velocity_min = 12.0
	particles.initial_velocity_max = 22.0
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 2.0
	particles.color = Color(1.0, 0.99, 0.85, 0.85)

	var grad := Gradient.new()
	grad.add_point(0.0, Color(1.0, 1.0, 0.92, 0.0))
	grad.add_point(0.15, Color(1.0, 0.98, 0.82, 0.85))
	grad.add_point(0.85, Color(1.0, 0.92, 0.96, 0.75))
	grad.add_point(1.0, Color(1.0, 1.0, 1.0, 0.0))
	particles.color_ramp = grad
	add_child(particles)

func _build_butterflies() -> void:
	var configs := [
		{"color": Color(1.0, 0.92, 0.35), "pos": Vector2(45, 42), "speed": 14.0, "amp": 7.0, "freq": 2.2, "phase": 0.0},
		{"color": Color(1.0, 0.72, 0.88), "pos": Vector2(230, 118), "speed": -12.0, "amp": 6.0, "freq": 2.6, "phase": 2.1},
		{"color": Color(0.95, 0.98, 1.0), "pos": Vector2(140, 28), "speed": 10.5, "amp": 5.0, "freq": 2.0, "phase": 4.2},
	]
	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var frames: Array[Texture2D] = _create_butterfly_frames(cfg["color"])
		var sp := Sprite2D.new()
		sp.name = "Butterfly%d" % i
		sp.texture = frames[0]
		sp.position = cfg["pos"]
		sp.flip_h = cfg["speed"] < 0.0
		add_child(sp)
		_butterflies.append({
			"node": sp,
			"frames": frames,
			"base_y": cfg["pos"].y,
			"speed": cfg["speed"],
			"amp": cfg["amp"],
			"freq": cfg["freq"],
			"phase": cfg["phase"],
			"flap_timer": randf() * 0.2,
			"frame_idx": 0,
		})

func _create_butterfly_frames(wing_color: Color) -> Array[Texture2D]:
	var body_color := Color(0.20, 0.14, 0.10)
	var frames: Array[Texture2D] = []

	# Frame 0: asas abertas (5x4)
	var img_open := Image.create(5, 4, false, Image.FORMAT_RGBA8)
	img_open.fill(Color(0, 0, 0, 0))
	img_open.set_pixel(0, 0, wing_color)
	img_open.set_pixel(1, 0, wing_color)
	img_open.set_pixel(0, 1, wing_color)
	img_open.set_pixel(1, 1, wing_color)
	img_open.set_pixel(1, 2, wing_color)
	img_open.set_pixel(3, 0, wing_color)
	img_open.set_pixel(4, 0, wing_color)
	img_open.set_pixel(3, 1, wing_color)
	img_open.set_pixel(4, 1, wing_color)
	img_open.set_pixel(3, 2, wing_color)
	img_open.set_pixel(2, 1, body_color)
	img_open.set_pixel(2, 2, body_color)
	frames.append(ImageTexture.create_from_image(img_open))

	# Frame 1: asas fechadas (5x4)
	var img_closed := Image.create(5, 4, false, Image.FORMAT_RGBA8)
	img_closed.fill(Color(0, 0, 0, 0))
	img_closed.set_pixel(1, 1, wing_color)
	img_closed.set_pixel(1, 2, wing_color)
	img_closed.set_pixel(3, 1, wing_color)
	img_closed.set_pixel(3, 2, wing_color)
	img_closed.set_pixel(2, 1, body_color)
	img_closed.set_pixel(2, 2, body_color)
	frames.append(ImageTexture.create_from_image(img_closed))

	return frames

func _build_caju_walker() -> void:
	_caju_sprite = Sprite2D.new()
	_caju_sprite.name = "CajuBackgroundWalker"
	_caju_sprite.position = Vector2(36.0, 158.0)
	_caju_sprite.modulate = Color(1.0, 1.0, 1.0, 0.92)
	add_child(_caju_sprite)

	_caju_atlas = AtlasTexture.new()
	_caju_sprite.texture = _caju_atlas
	_reload_caju_textures()

func _reload_caju_textures() -> void:
	var suffix: String = ""
	if has_node("/root/GameManager"):
		var skin: Dictionary = GameManager.get_skin_data(GameManager.equipped_skin)
		suffix = str(skin.get("suffix", ""))

	var walk_path: String = "res://assets/art/characters/caju/caju_walk%s.png" % suffix
	var idle_path: String = "res://assets/art/characters/caju/caju_idle%s.png" % suffix
	if not ResourceLoader.exists(walk_path):
		walk_path = "res://assets/art/characters/caju/caju_walk.png"
	if not ResourceLoader.exists(idle_path):
		idle_path = "res://assets/art/characters/caju/caju_idle.png"

	_caju_walk_tex = load(walk_path) as Texture2D
	_caju_idle_tex = load(idle_path) as Texture2D
	_apply_caju_frame()

func _apply_caju_frame() -> void:
	if not _caju_atlas:
		return
	var tex: Texture2D = _caju_walk_tex if _caju_walking else _caju_idle_tex
	if not tex:
		return
	var frame_h: float = float(tex.get_height()) / 4.0
	var frame_w: float = float(tex.get_width())
	_caju_atlas.atlas = tex
	_caju_atlas.region = Rect2(0.0, float(_caju_frame % 4) * frame_h, frame_w, frame_h)

func _on_skin_changed(_skin_id: String) -> void:
	_reload_caju_textures()

func _process(delta: float) -> void:
	_time += delta

	# Pulso suave dos raios de sol
	for i in range(_sun_beams.size()):
		var beam: Polygon2D = _sun_beams[i]
		if is_instance_valid(beam):
			var base_a: float = 0.065 if i == 0 else 0.055
			beam.color.a = base_a + sin(_time * 0.9 + float(i) * 1.7) * 0.025

	# Movimento das borboletas
	for bf in _butterflies:
		var sp: Sprite2D = bf["node"]
		if not is_instance_valid(sp):
			continue
		sp.position.x += bf["speed"] * delta
		sp.position.y = bf["base_y"] + sin(_time * bf["freq"] + bf["phase"]) * bf["amp"]
		if bf["speed"] > 0.0 and sp.position.x > 334.0:
			sp.position.x = -14.0
		elif bf["speed"] < 0.0 and sp.position.x < -14.0:
			sp.position.x = 334.0

		bf["flap_timer"] += delta
		if bf["flap_timer"] >= 0.14:
			bf["flap_timer"] = 0.0
			bf["frame_idx"] = 1 - int(bf["frame_idx"])
			sp.texture = bf["frames"][bf["frame_idx"]]

	# Passeio tranquilo do Caju no gramado
	if show_caju and is_instance_valid(_caju_sprite):
		_caju_state_timer -= delta
		if _caju_state_timer <= 0.0:
			_caju_walking = not _caju_walking
			_caju_frame = 0
			_caju_anim_timer = 0.0
			_caju_state_timer = randf_range(3.5, 6.0) if _caju_walking else randf_range(2.0, 3.5)
			if _caju_walking and randf() < 0.35:
				_caju_dir = -_caju_dir
				_caju_sprite.flip_h = _caju_dir < 0.0
			_apply_caju_frame()

		if _caju_walking:
			_caju_sprite.position.x += _caju_dir * 24.0 * delta
			if _caju_sprite.position.x > 340.0:
				_caju_sprite.position.x = -20.0
			elif _caju_sprite.position.x < -20.0:
				_caju_sprite.position.x = 340.0

		var frame_interval: float = 0.16 if _caju_walking else 0.30
		_caju_anim_timer += delta
		if _caju_anim_timer >= frame_interval:
			_caju_anim_timer = 0.0
			_caju_frame = (_caju_frame + 1) % 4
			_apply_caju_frame()
