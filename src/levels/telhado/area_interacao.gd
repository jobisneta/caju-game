extends Area2D

func interact(player: Node2D) -> void:
	if player.get("character_id") == "kiki":
		get_parent().derrubar()
