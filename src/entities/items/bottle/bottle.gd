class_name Bottle
extends Area2D

## Collectible Bottle for Caju Game.
## Compatible with any character in the 'player' group.
## Requires overlapping the item and pressing the interact button (P / E).
## Notifies GameManager and EventBus on collection.

var _initial_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	_initial_scale = scale
	add_to_group("interactable")
	# Layer 4 (collectibles = 8), checking Layer 2 (player = 2)
	collision_layer = 8
	collision_mask = 2
	if body_entered.is_connected(_on_body_entered):
		body_entered.disconnect(_on_body_entered)
	if not visible:
		set_deferred("monitoring", false)
		var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
		if col:
			col.set_deferred("disabled", true)

func reveal() -> void:
	visible = true
	set_deferred("monitoring", true)
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col:
		col.set_deferred("disabled", false)
	if is_inside_tree():
		scale = _initial_scale * 0.4
		var tween: Tween = create_tween()
		if tween:
			tween.tween_property(self, "scale", _initial_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func can_interact(player: CharacterBody2D) -> bool:
	if not visible or not monitoring or not is_instance_valid(player):
		return false
	return overlaps_body(player)

func interact(player: CharacterBody2D) -> void:
	if not can_interact(player):
		return
	var hud: Node = _find_items_hud()
	if hud and hud.has_method("play_item_collect_effect"):
		var screen_pos: Vector2 = get_canvas_transform() * global_position
		hud.play_item_collect_effect(screen_pos, _get_item_texture())
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").collect_bottle(player)
	queue_free()

func _find_items_hud() -> Node:
	var scene: Node = get_tree().current_scene
	if not scene:
		return null
	var hud: Node = scene.get_node_or_null("ItemsHUD")
	if hud:
		return hud
	return scene.find_child("ItemsHUD", true, false)

func _get_item_texture() -> Texture2D:
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture:
			return (child as Sprite2D).texture
		if child is AnimatedSprite2D:
			var anim: AnimatedSprite2D = child as AnimatedSprite2D
			if anim.sprite_frames and anim.sprite_frames.has_animation(anim.animation):
				return anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	return null

func _on_body_entered(_body: Node2D) -> void:
	# Mantido vazio para compatibilidade com conexões existentes na cena;
	# a coleta agora ocorre exclusivamente via botão de interação (P / E).
	pass
