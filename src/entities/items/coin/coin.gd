class_name Coin
extends Area2D

## Collectible Coin for Caju Game.
## Requires the active player to overlap the coin and press the interact button (P / E).
## Adds to the persistent run coin counter in GameManager.

var _is_spawning: bool = false

func _ready() -> void:
	add_to_group("interactable")
	# Layer 4 (collectibles = 8), checking Layer 2 (player = 2)
	collision_layer = 8
	collision_mask = 2
	if not visible:
		set_deferred("monitoring", false)
		var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
		if col:
			col.set_deferred("disabled", true)

func can_interact(player: CharacterBody2D) -> bool:
	if _is_spawning or not visible or not monitoring or not is_instance_valid(player):
		return false
	return overlaps_body(player)

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		return
	var hud: Node = _find_player_hud()
	if hud and hud.has_method("play_coin_collect_effect"):
		var screen_pos: Vector2 = get_canvas_transform() * global_position
		hud.play_coin_collect_effect(screen_pos, _get_coin_texture())
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").collect_coin(player)
	queue_free()

func _find_player_hud() -> Node:
	var scene: Node = get_tree().current_scene
	if not scene:
		return null
	var hud: Node = scene.get_node_or_null("PlayerHUD")
	if hud:
		return hud
	return scene.find_child("PlayerHUD", true, false)

func _get_coin_texture() -> Texture2D:
	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite and sprite.texture:
		return sprite.texture
	var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(anim.animation):
		return anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	return null

## Anima a moeda saindo da terra cavada em um pequeno salto para o lado e caindo próxima ao buraco.
func pop_from_dig(start_pos: Vector2, landing_offset: Vector2 = Vector2(10.0, -8.0)) -> void:
	_is_spawning = true
	visible = true
	global_position = start_pos
	var end_pos: Vector2 = start_pos + landing_offset
	var peak_y: float = min(start_pos.y, end_pos.y) - 26.0

	scale = Vector2(0.45, 0.45)
	var tween: Tween = create_tween()
	if not tween:
		global_position = end_pos
		scale = Vector2.ONE
		_is_spawning = false
		return

	# Subida do salto em arco
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:x", lerpf(start_pos.x, end_pos.x, 0.52), 0.20).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(self, "global_position:y", peak_y, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Queda até o chão ao lado da terra cavada
	tween.chain().set_parallel(true)
	tween.tween_property(self, "global_position:x", end_pos.x, 0.20).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(self, "global_position:y", end_pos.y, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Pequeno quique ao tocar o chão
	tween.chain().tween_property(self, "global_position:y", end_pos.y - 4.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(self, "global_position:y", end_pos.y, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tween.chain().tween_callback(func() -> void:
		_is_spawning = false
	)
