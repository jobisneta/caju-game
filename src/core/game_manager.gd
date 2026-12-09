extends Node

## Global Game Manager for Caju Game.
## Coordinates player registry, character switching, score, shared health, save system and global gameplay state.

const SOM_DERROTA = preload("res://assets/sounds/game_over_sound.wav")
const SOM_ITEM = preload ("res://assets/sounds/pickup.mp3")
const SOM_PERDE_VIDA = preload("res://assets/sounds/lose_life.mp3")
const SAVE_PATH: String = "user://savegame.cfg"
const PROFILE_PATH: String = "user://profile.cfg"

const CAJU_SKINS: Array[Dictionary] = [
	{
		"id": "default",
		"name": "Caju Clássico",
		"price": 0,
		"suffix": "",
		"preview_texture": "res://assets/art/characters/caju/caju_idle.png",
		"portrait_texture": "res://assets/art/ui/personagem_caju.png",
	},
	{
		"id": "flor",
		"name": "Caju Flor",
		"price": 8,
		"suffix": "_flor",
		"preview_texture": "res://assets/art/characters/caju/caju_idle_flor.png",
		"portrait_texture": "res://assets/art/ui/personagem_caju_flor.png",
	},
	{
		"id": "terno",
		"name": "Caju Terno",
		"price": 12,
		"suffix": "_terno",
		"preview_texture": "res://assets/art/characters/caju/caju_idle_terno.png",
		"portrait_texture": "res://assets/art/ui/personagem_caju_terno.png",
	},
	{
		"id": "caju",
		"name": "Caju Caju",
		"price": 12,
		"suffix": "_caju",
		"preview_texture": "res://assets/art/characters/caju/caju_idle_caju.png",
		"portrait_texture": "res://assets/art/ui/personagem_caju_caju.png",
	},
	{
		"id": "sapo",
		"name": "Caju Sapo",
		"price": 12,
		"suffix": "_sapo",
		"preview_texture": "res://assets/art/characters/caju/caju_idle_sapo.png",
		"portrait_texture": "res://assets/art/ui/personagem_caju_sapo.png",
	},
]

var cena_para_reiniciar: String = ""
var active_player: CharacterBody2D = null
var players: Array[CharacterBody2D] = []
var collected_bottles: int = 0
var coins: int = 0
var checkpoint_coins: int = 0
var global_coins: int = 0
var owned_skins: Array[String] = ["default"]
var equipped_skin: String = "default"
var _last_registered_scene: String = ""
var score: int = 0
var level_total_items: int = 0
var level_collected_items: int = 0

@export var shared_max_health: int = 3
var shared_health: int = 3

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	shared_health = shared_max_health
	load_profile()
	if has_node("/root/EventBus"):
		var bus = get_node("/root/EventBus")
		if not bus.level_completed.is_connected(_on_level_completed):
			bus.level_completed.connect(_on_level_completed)
		if not bus.item_collected.is_connected(_on_item_collected):
			bus.item_collected.connect(_on_item_collected)

# ==================== Perfil Global (Moedas & Skins) ====================

func load_profile() -> void:
	owned_skins = ["default"]
	equipped_skin = "default"
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE_PATH) == OK:
		global_coins = maxi(0, int(cfg.get_value("profile", "global_coins", 0)))
		var saved_owned = cfg.get_value("profile", "owned_skins", ["default"])
		if saved_owned is Array:
			for s in saved_owned:
				var sid: String = str(s)
				if sid != "" and not owned_skins.has(sid) and not get_skin_data(sid).is_empty():
					owned_skins.append(sid)
		var saved_equipped: String = str(cfg.get_value("profile", "equipped_skin", "default"))
		if owned_skins.has(saved_equipped):
			equipped_skin = saved_equipped
	else:
		global_coins = 0

func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "global_coins", global_coins)
	cfg.set_value("profile", "owned_skins", owned_skins)
	cfg.set_value("profile", "equipped_skin", equipped_skin)
	cfg.save(PROFILE_PATH)

## Transfere as moedas acumuladas na run atual para o saldo global persistente.
func bank_run_coins_to_global() -> int:
	var banked: int = maxi(0, coins)
	if banked > 0:
		global_coins += banked
		save_profile()
	coins = 0
	checkpoint_coins = 0
	if has_node("/root/EventBus"):
		EventBus.coins_updated.emit(coins)
		EventBus.global_coins_updated.emit(global_coins)
	return banked

## Gasta moedas globais (utilitário para a loja do menu).
func spend_global_coins(amount: int) -> bool:
	if amount <= 0 or global_coins < amount:
		return false
	global_coins -= amount
	save_profile()
	if has_node("/root/EventBus"):
		EventBus.global_coins_updated.emit(global_coins)
	return true

## Adiciona moedas globais diretamente (usado pelo atalho secreto da loja).
func add_global_coins(amount: int) -> void:
	if amount <= 0:
		return
	global_coins += amount
	save_profile()
	if has_node("/root/EventBus"):
		EventBus.global_coins_updated.emit(global_coins)

## Reseta todas as skins compradas, mantendo apenas a clássica equipada.
func reset_skins() -> void:
	owned_skins = ["default"]
	equipped_skin = "default"
	save_profile()
	if has_node("/root/EventBus"):
		EventBus.skin_changed.emit(equipped_skin)

func get_skin_data(skin_id: String) -> Dictionary:
	for skin in CAJU_SKINS:
		if skin.get("id", "") == skin_id:
			return skin
	return {}

func is_skin_owned(skin_id: String) -> bool:
	return owned_skins.has(skin_id)

func buy_skin(skin_id: String) -> bool:
	var skin: Dictionary = get_skin_data(skin_id)
	if skin.is_empty():
		return false
	if is_skin_owned(skin_id):
		return equip_skin(skin_id)
	var price: int = int(skin.get("price", 0))
	if price > 0 and not spend_global_coins(price):
		return false
	owned_skins.append(skin_id)
	equipped_skin = skin_id
	save_profile()
	if has_node("/root/EventBus"):
		EventBus.skin_changed.emit(equipped_skin)
	return true

func equip_skin(skin_id: String) -> bool:
	if not is_skin_owned(skin_id):
		return false
	equipped_skin = skin_id
	save_profile()
	if has_node("/root/EventBus"):
		EventBus.skin_changed.emit(equipped_skin)
	return true

func _resolve_skin_texture(base_texture: Texture2D, suffix: String) -> Texture2D:
	if not base_texture or suffix == "":
		return base_texture
	var path: String = base_texture.resource_path
	if path == "" or not path.ends_with(".png"):
		return base_texture
	var suffixed_path: String = path.substr(0, path.length() - 4) + suffix + ".png"
	if ResourceLoader.exists(suffixed_path):
		var loaded: Resource = load(suffixed_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return base_texture

func build_caju_sprite_frames(base_frames: SpriteFrames, skin_id: String = "") -> SpriteFrames:
	if not base_frames:
		return null
	var target_id: String = skin_id if skin_id != "" else equipped_skin
	var skin: Dictionary = get_skin_data(target_id)
	var suffix: String = str(skin.get("suffix", ""))
	if suffix == "":
		return base_frames

	var custom_frames := SpriteFrames.new()
	if custom_frames.has_animation(&"default"):
		custom_frames.remove_animation(&"default")

	for anim_name in base_frames.get_animation_names():
		custom_frames.add_animation(anim_name)
		custom_frames.set_animation_loop(anim_name, base_frames.get_animation_loop(anim_name))
		custom_frames.set_animation_speed(anim_name, base_frames.get_animation_speed(anim_name))
		var frame_count: int = base_frames.get_frame_count(anim_name)
		for i in range(frame_count):
			var tex: Texture2D = base_frames.get_frame_texture(anim_name, i)
			var dur: float = base_frames.get_frame_duration(anim_name, i)
			var new_tex: Texture2D = tex
			if tex is AtlasTexture:
				var src_atlas: AtlasTexture = tex as AtlasTexture
				var dst_atlas := AtlasTexture.new()
				var resolved_tex: Texture2D = _resolve_skin_texture(src_atlas.atlas, suffix)
				dst_atlas.atlas = resolved_tex
				dst_atlas.region = src_atlas.region
				dst_atlas.margin = src_atlas.margin
				dst_atlas.filter_clip = src_atlas.filter_clip
				# Ajusta automaticamente a altura do frame se a spritesheet da skin tiver altura diferente (ex: 32x34 em caju_walk_sapo.png)
				if resolved_tex and src_atlas.atlas and resolved_tex.get_height() != src_atlas.atlas.get_height() and src_atlas.region.size.y > 0.0:
					var total_rows: int = maxi(1, int(round(float(src_atlas.atlas.get_height()) / src_atlas.region.size.y)))
					var row_index: int = int(round(src_atlas.region.position.y / src_atlas.region.size.y))
					var new_frame_h: float = float(resolved_tex.get_height()) / float(total_rows)
					var new_frame_w: float = float(resolved_tex.get_width()) if src_atlas.region.size.x >= float(src_atlas.atlas.get_width()) else src_atlas.region.size.x
					dst_atlas.region = Rect2(src_atlas.region.position.x, float(row_index) * new_frame_h, new_frame_w, new_frame_h)
				new_tex = dst_atlas
			else:
				new_tex = _resolve_skin_texture(tex, suffix)
			custom_frames.add_frame(anim_name, new_tex, dur)

	return custom_frames

func get_caju_portrait_texture(skin_id: String = "") -> Texture2D:
	var target_id: String = skin_id if skin_id != "" else equipped_skin
	var skin: Dictionary = get_skin_data(target_id)
	var portrait_path: String = str(skin.get("portrait_texture", ""))
	if portrait_path != "" and ResourceLoader.exists(portrait_path):
		var loaded: Resource = load(portrait_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return preload("res://assets/art/ui/personagem_caju.png")

# ==================== Sistema de Save / Load ====================

## Retorna verdadeiro se existir um arquivo de save válido
func has_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var cfg = ConfigFile.new()
	var err = cfg.load(SAVE_PATH)
	if err != OK:
		return false
	var lvl = cfg.get_value("game", "current_level", "")
	return lvl != "" and ResourceLoader.exists(lvl)

## Salva os dados do jogo atual
func save_game(scene_path: String = "") -> void:
	if scene_path == "":
		if get_tree() and get_tree().current_scene:
			scene_path = get_tree().current_scene.scene_file_path
	if not scene_path.begins_with("res://src/levels/"):
		return
		
	var cfg = ConfigFile.new()
	cfg.set_value("game", "current_level", scene_path)
	cfg.set_value("game", "shared_health", shared_health)
	cfg.set_value("game", "score", score)
	cfg.set_value("game", "collected_bottles", collected_bottles)
	cfg.set_value("game", "coins", coins)
	cfg.save(SAVE_PATH)

## Carrega o save e continua o jogo a partir da última fase salva
func load_and_continue_game() -> void:
	if not has_save():
		start_new_game()
		return
		
	var cfg = ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var lvl = cfg.get_value("game", "current_level", "res://src/levels/home/home_1.tscn")
		shared_health = cfg.get_value("game", "shared_health", shared_max_health)
		score = cfg.get_value("game", "score", 0)
		collected_bottles = cfg.get_value("game", "collected_bottles", 0)
		coins = cfg.get_value("game", "coins", 0)
		checkpoint_coins = coins
		_last_registered_scene = ""
		if has_node("/root/EventBus"):
			EventBus.coins_updated.emit(coins)
		get_tree().change_scene_to_file(lvl)
	else:
		start_new_game()

## Inicia um novo jogo com vida cheia e salva a primeira fase
func start_new_game() -> void:
	reset_shared_health()
	score = 0
	collected_bottles = 0
	coins = 0
	checkpoint_coins = 0
	_last_registered_scene = ""
	if has_node("/root/EventBus"):
		EventBus.coins_updated.emit(coins)
	save_game("res://src/levels/home/home_1.tscn")
	get_tree().change_scene_to_file("res://src/levels/home/home_1.tscn")

## Deleta o save (ex: ao terminar o jogo)
func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

# ==================== Gerenciamento de Jogadores ====================

func _unhandled_input(event: InputEvent) -> void:
	var tree: SceneTree = get_tree()
	if tree and tree.paused:
		return
	if event.is_action_pressed("switch_character") or event.is_action_pressed("ui_focus_next"):
		switch_player()

func clean_invalid_players() -> void:
	players = players.filter(func(p: CharacterBody2D) -> bool: return is_instance_valid(p))
	if active_player != null and not is_instance_valid(active_player):
		active_player = players[0] if players.size() > 0 else null

func clear_players() -> void:
	players.clear()
	active_player = null

func _is_checkpoint_scene(_scene_path: String) -> bool:
	return true

func register_player(player: CharacterBody2D) -> void:
	clean_invalid_players()
	if not is_instance_valid(player):
		return
	if not players.has(player):
		players.append(player)
		if active_player == null:
			if ("is_active" in player and player.is_active) or players.size() == 1:
				active_player = player
				
	# Salva automaticamente o progresso e moedas de checkpoint ao entrar na fase
	var tree = get_tree()
	if tree and tree.current_scene and tree.current_scene.scene_file_path.begins_with("res://src/levels/"):
		var scene_path: String = tree.current_scene.scene_file_path
		if scene_path != _last_registered_scene:
			_last_registered_scene = scene_path
			if _is_checkpoint_scene(scene_path):
				checkpoint_coins = coins
			save_game(scene_path)

func unregister_player(player: CharacterBody2D) -> void:
	players.erase(player)
	clean_invalid_players()
	if active_player == player:
		active_player = players[0] if players.size() > 0 else null

func switch_player() -> void:
	clean_invalid_players()
	if players.size() < 2:
		return
	
	var current_index: int = players.find(active_player)
	if current_index == -1:
		current_index = 0
	var next_index: int = (current_index + 1) % players.size()

	var prev_cam_pos: Vector2 = Vector2.ZERO
	var has_prev_cam: bool = false
	if is_instance_valid(active_player):
		if "camera" in active_player and is_instance_valid(active_player.camera):
			prev_cam_pos = active_player.camera.get_screen_center_position()
			has_prev_cam = true
		else:
			prev_cam_pos = active_player.global_position
			has_prev_cam = true
		if active_player.has_method("make_inactive"):
			active_player.make_inactive()
		
	active_player = players[next_index]
	if is_instance_valid(active_player) and active_player.has_method("make_active"):
		active_player.make_active()
		if has_prev_cam and active_player.has_method("glide_camera_from"):
			active_player.glide_camera_from(prev_cam_pos)
		
	if has_node("/root/EventBus"):
		EventBus.player_swapped.emit(active_player)

func set_level_items(total: int) -> void:
	level_total_items = total
	level_collected_items = 0
	if has_node("/root/EventBus"):
		EventBus.level_items_updated.emit(level_collected_items, level_total_items)

func are_all_level_items_collected() -> bool:
	return level_collected_items >= level_total_items

func collect_bottle(collector: CharacterBody2D) -> void:
	collected_bottles += 1
	level_collected_items += 1
	score += 10
	if has_node("/root/EventBus"):
		EventBus.item_collected.emit("bottle", collector)
		EventBus.level_items_updated.emit(level_collected_items, level_total_items)

func collect_coin(_collector: CharacterBody2D = null) -> void:
	coins += 1
	score += 5
	_play_pickup_sfx()
	if has_node("/root/EventBus"):
		EventBus.coins_updated.emit(coins)

func _on_item_collected(_item_type: Variant = null, _collector: Variant = null) -> void:
	_play_pickup_sfx()

func _play_pickup_sfx() -> void:
	var audio = AudioStreamPlayer.new()
	audio.stream = SOM_ITEM
	audio.volume_db = -3.5
	audio.bus = &"SFX"
	add_child(audio)
	audio.play()
	audio.finished.connect(audio.queue_free)

# --- Sistema de Vida Compartilhada e Morte ---

func take_shared_damage(amount: int = 1) -> void:
	shared_health = clampi(shared_health - amount, 0, shared_max_health)
	print("GameManager: Dano compartilhado sofrido! Vida restante: ", shared_health, "/", shared_max_health)
	
	var audio = AudioStreamPlayer.new()
	audio.stream = SOM_PERDE_VIDA
	audio.bus = &"SFX"
	audio.volume_db = -10.0 
	add_child(audio)
	audio.play()
	audio.finished.connect(audio.queue_free)
	
	if has_node("/root/EventBus"):
		EventBus.player_health_changed.emit(active_player, shared_health, shared_max_health)
		
	if shared_health <= 0:
		trigger_game_over()

func heal_shared(amount: int = 1) -> void:
	shared_health = clampi(shared_health + amount, 0, shared_max_health)
	if has_node("/root/EventBus"):
		EventBus.player_health_changed.emit(active_player, shared_health, shared_max_health)

func reset_shared_health() -> void:
	shared_health = shared_max_health
	if has_node("/root/EventBus"):
		EventBus.player_health_changed.emit(active_player, shared_health, shared_max_health)

func _on_level_completed(_level_name: Variant = null) -> void:
	# As vidas NÃO se regeneram no início de cada fase.
	pass

func trigger_game_over() -> void:
	print("GameManager: Game Over! Vida compartilhada zerada.")
	
	reset_shared_health()
	coins = checkpoint_coins
	_last_registered_scene = ""
	if has_node("/root/EventBus"):
		EventBus.coins_updated.emit(coins)
	
	var current_scene_path: String = ""
	if get_tree() and get_tree().current_scene:
		current_scene_path = get_tree().current_scene.scene_file_path
		
	call_deferred("_deferred_change_or_reload_scene", current_scene_path)

func _deferred_change_or_reload_scene(current_scene_path: String) -> void:
	if not is_inside_tree():
		return
		
	# Define qual checkpoint será carregado quando o jogador reiniciar após Game Over
	if "home" in current_scene_path:
		print("GameManager: Morte na Casa detectada. Checkpoint -> ", current_scene_path)
		cena_para_reiniciar = current_scene_path
	elif "telhado" in current_scene_path or "roof" in current_scene_path:
		print("GameManager: Morte no telhado detectada. Checkpoint -> roof_1.tscn")
		cena_para_reiniciar = "res://src/levels/telhado/roof_1.tscn"
	elif "jardim" in current_scene_path or "garden" in current_scene_path:
		print("GameManager: Morte no jardim detectada. Checkpoint -> garden_1.tscn")
		cena_para_reiniciar = "res://src/levels/jardim/garden_1.tscn"
	else:
		print("GameManager: Morte em fase exterior. Checkpoint -> ", current_scene_path)
		cena_para_reiniciar = current_scene_path
		
	# Toca o som de derrota
	var audio = AudioStreamPlayer.new()
	audio.stream = SOM_DERROTA
	audio.bus = &"SFX"
	audio.volume_db = -15.0 
	add_child(audio)
	audio.play()
	audio.finished.connect(audio.queue_free)
	
	get_tree().change_scene_to_file("res://src/ui/tela_game_over.tscn")

func reiniciar_apos_gameover() -> void:
	reset_shared_health()
	coins = checkpoint_coins
	_last_registered_scene = ""
	if has_node("/root/EventBus"):
		EventBus.coins_updated.emit(coins)
	
	if cena_para_reiniciar != "":
		get_tree().call_deferred("change_scene_to_file", cena_para_reiniciar)
