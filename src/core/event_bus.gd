extends Node

## Global Event Bus for Caju Game.
## Enables decoupled communication between entities, UI, and managers.

@warning_ignore("unused_signal")
signal player_swapped(active_player: CharacterBody2D)
@warning_ignore("unused_signal")
signal player_jumped(player: CharacterBody2D)
@warning_ignore("unused_signal")
signal player_landed(player: CharacterBody2D)
@warning_ignore("unused_signal")
signal item_collected(item_name: String, collector: CharacterBody2D)
@warning_ignore("unused_signal")
signal level_completed
@warning_ignore("unused_signal")
signal player_health_changed(player: CharacterBody2D, current_health: int, max_health: int)
@warning_ignore("unused_signal")
signal player_interacted(player: CharacterBody2D, target: Node2D)
@warning_ignore("unused_signal")
signal level_items_updated(collected: int, total: int)
@warning_ignore("unused_signal")
signal coins_updated(total_coins: int)
@warning_ignore("unused_signal")
signal global_coins_updated(total_global_coins: int)
@warning_ignore("unused_signal")
signal skin_changed(skin_id: String)
