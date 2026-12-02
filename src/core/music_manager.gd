extends Node

var _player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)

func tocar_musica(musica: AudioStream, volume_db: float = 0.0) -> void:
	if not musica:
		return
	# Se essa mesma música já estiver tocando, não reinicia (ex.: voltando das Opções)
	if _player.stream == musica and _player.playing:
		return
	_player.stream = musica
	_player.volume_db = volume_db
	_player.play()

func parar_musica() -> void:
	if _player and _player.playing:
		_player.stop()
