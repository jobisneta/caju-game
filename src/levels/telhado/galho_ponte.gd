extends StaticBody2D

@export var derrubar_ao_encostar: bool = false
@export var duracao_queda: float = 0.55

@onready var colisor_ponte: CollisionShape2D = $CollisionShape2D
@onready var area_interacao: Area2D = get_node_or_null("area_interacao")
@onready var exclamacao: Node2D = get_node_or_null("Exclamacao") if get_node_or_null("Exclamacao") else get_node_or_null("exclamacao")

var derrubado: bool = false
var caindo: bool = false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	colisor_ponte.disabled = true
	
	if area_interacao:
		area_interacao.collision_layer = 512
		area_interacao.collision_mask = 255
		area_interacao.body_entered.connect(_on_body_entered)
		area_interacao.body_exited.connect(_on_body_exited)
	
	if exclamacao:
		exclamacao.hide()

func _on_body_entered(body: Node2D) -> void:
	if derrubado or caindo:
		return
	if body.is_in_group("player") and body.get("character_id") == "kiki":
		if derrubar_ao_encostar:
			derrubar()
		elif exclamacao:
			exclamacao.show()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") and body.get("character_id") == "kiki":
		if exclamacao:
			exclamacao.hide()

func derrubar() -> void:
	if derrubado or caindo:
		return
	caindo = true
	
	# Remove o '!' e desativa a área de interação para não disparar mais nos personagens
	if exclamacao:
		exclamacao.queue_free()
	if area_interacao:
		area_interacao.collision_layer = 0
		area_interacao.monitoring = false
		area_interacao.monitorable = false
	
	var angulo_final: float = rotation_degrees - 90.0
	var tween := create_tween()
	tween.tween_property(self, "rotation_degrees", 0.0, duracao_queda)\
		.set_trans(Tween.TRANS_BOUNCE)\
		.set_ease(Tween.EASE_OUT)
	
	await tween.finished
	caindo = false
	derrubado = true
	colisor_ponte.disabled = false
