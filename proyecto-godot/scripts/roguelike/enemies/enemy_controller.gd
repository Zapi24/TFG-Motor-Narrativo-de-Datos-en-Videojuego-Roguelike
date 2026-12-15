# Controla el comportamiento de un enemigo definiendo persecución, vida y muerte
extends CharacterBody2D

signal ha_muerto(posicion_muerte: Vector2, experiencia_otorgada: int)

@export var velocidad: float = 80.0
@export var vida_maxima: float = 10.0
@export var danio_contacto: float = 5.0 # Es el daño que tendrá el enemigo base
@export var experiencia_al_morir: int = 1

@onready var sprite: Sprite2D = $Sprite2D

var vida_actual: float = 0.0
var objetivo: Node2D = null

func _ready() -> void:
	vida_actual = vida_maxima
	objetivo = get_tree().get_first_node_in_group("player") as Node2D # El objetivo será el jugador
	
func _physics_process(_delta: float) -> void:
	# Para evitar errores, si no hubiese establecido el objetivo todavía lo forzamos
	if objetivo == null:
		objetivo = get_tree().get_first_node_in_group("player") as Node2D
		return

	# La direccion será la posición del jugador (objetivo)
	var direccion: Vector2 = global_position.direction_to(objetivo.global_position)
	velocity = direccion * velocidad
	move_and_slide()

	# Para que de la vuelta horizontalmente el sprite
	if direccion.x != 0.0:
		sprite.flip_h = direccion.x < 0.0
		
func recibir_danio(cantidad: float) -> void:
	vida_actual = vida_actual - cantidad
	if vida_actual <= 0.0:
		morir()

func morir() -> void:
	ha_muerto.emit(global_position, experiencia_al_morir)
	queue_free()
		
