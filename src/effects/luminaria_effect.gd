class_name LuminariaEffect
extends Node2D

## Efeito visual reutilizável para luminárias de teto (home_1.tscn e home_2.tscn).
## Cria um cone sutil de luz amarelada com pulso suave e pequenas mosquinhas
## voando abaixo da cúpula.

@export var fly_count: int = 5

var _flies: Array[Dictionary] = []
var _time: float = 0.0

func _ready() -> void:
	z_index = 2
	call_deferred("_style_scene_luz_luminaria")
	_build_flies()

func _style_scene_luz_luminaria() -> void:
	var luz: Polygon2D = null
	if get_parent():
		luz = get_parent().get_node_or_null("LuzLuminaria") as Polygon2D
	if not luz and is_inside_tree() and get_tree().current_scene:
		luz = get_tree().current_scene.find_child("LuzLuminaria", true, false) as Polygon2D
	if not luz:
		return

	luz.z_index = 2
	luz.color = Color(1.0, 0.90, 0.42, 0.50)

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	luz.material = mat

	# Aplica gradiente amarelo por vértice (mais forte no topo da luminária, fraco com a distância)
	var pts: PackedVector2Array = luz.polygon
	if pts.size() >= 3:
		var min_y: float = pts[0].y
		var max_y: float = pts[0].y
		for p in pts:
			min_y = minf(min_y, p.y)
			max_y = maxf(max_y, p.y)
		var span_y: float = maxf(1.0, max_y - min_y)
		var vcolors := PackedColorArray()
		for p in pts:
			var t: float = clampf((p.y - min_y) / span_y, 0.0, 1.0)
			# Queda suave quadrática com a distância
			var alpha: float = lerpf(0.36, 0.02, t * t)
			vcolors.append(Color(1.0, 0.92, 0.48, alpha))
		luz.vertex_colors = vcolors

	# Pulso suave idêntico ao da janela de home_3.gd
	var tween: Tween = luz.create_tween().set_loops()
	tween.tween_property(luz, "modulate:a", 0.80, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(luz, "modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _build_flies() -> void:
	# Textura minúscula de mosquinha em pixel art (2x1)
	var img := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0.14, 0.11, 0.08, 0.90))
	img.set_pixel(1, 0, Color(0.95, 0.92, 0.72, 0.55))
	var fly_tex := ImageTexture.create_from_image(img)

	for i in range(fly_count):
		var sp := Sprite2D.new()
		sp.name = "Mosquinha%d" % i
		sp.texture = fly_tex
		sp.z_index = 2
		add_child(sp)
		_flies.append({
			"node": sp,
			"center": Vector2(randf_range(-10.0, 10.0), randf_range(12.0, 32.0)),
			"amp_x": randf_range(9.0, 18.0),
			"amp_y": randf_range(4.0, 9.0),
			"freq_x": randf_range(1.6, 2.8),
			"freq_y": randf_range(2.6, 4.4),
			"phase": randf_range(0.0, TAU),
		})

func _process(delta: float) -> void:
	_time += delta

	# Movimento orgânico das mosquinhas abaixo da cúpula
	for f in _flies:
		var sp: Sprite2D = f["node"]
		if not is_instance_valid(sp):
			continue
		var t: float = _time + float(f["phase"])
		var prev_x: float = sp.position.x
		var center: Vector2 = f["center"]
		var nx: float = center.x + sin(t * float(f["freq_x"])) * float(f["amp_x"])
		var ny: float = center.y + sin(t * float(f["freq_y"]) + 0.8) * float(f["amp_y"])
		sp.position = Vector2(nx, ny)
		sp.flip_h = nx < prev_x
