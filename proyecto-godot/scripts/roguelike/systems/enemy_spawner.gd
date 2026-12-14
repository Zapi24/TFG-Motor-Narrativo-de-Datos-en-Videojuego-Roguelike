# Gestiona el spawn de los enemigos (aparecerán fuera de la camara)
extends Node

@export var escena_enemigo: PackedScene
@export var contenedor_enemigos: Node2D
@export var maximo_enemigos: int = 50
@export var margen_fuera_camara: float = 120.0

@onready var spawn_timer: Timer = $SpawnTimer

var jugador: Node2D = null

func _ready() -> void:
	jugador = get_tree().get_first_node_in_group("player") as Node2D # Obtenemos el jugador
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

func _on_spawn_timer_timeout() -> void:
	# Por seguridad
	if escena_enemigo == null or contenedor_enemigos == null:
		return

	# Para que no siga spawneando a partir del limite de enemigos
	if contenedor_enemigos.get_child_count() >= maximo_enemigos:
		return

	# Estableemos el jugador por seguridad si todavía no se hubiese establecido en el ready
	if jugador == null:
		jugador = get_tree().get_first_node_in_group("player") as Node2D
		if jugador == null:
			return

	var posicion_spawn: Vector2 = _calcular_posicion_fuera_de_camara()
	var nuevo_enemigo: Node2D = escena_enemigo.instantiate() as Node2D
	
	nuevo_enemigo.global_position = posicion_spawn
	contenedor_enemigos.add_child(nuevo_enemigo) # Añadimos el enemigos al contenedor

func _calcular_posicion_fuera_de_camara() -> Vector2:
	var tamano_ventana: Vector2 = get_viewport().get_visible_rect().size
	var camara: Camera2D = get_viewport().get_camera_2d()

	# Ajutamos el area visible teniendo en cuenta el zoom que tiene
	var tamano_visible: Vector2 = tamano_ventana
	if camara != null:
		tamano_visible = tamano_ventana / camara.zoom

	# Calculamos la mitad de la diagonal de pantalla + un margen 
	var radio_spawn: float = (tamano_visible.length() * 0.5) + margen_fuera_camara
	var angulo_aleatorio: float = randf_range(0.0, TAU) # Angulo aleatorio de todo el circulo

	return jugador.global_position + Vector2.from_angle(angulo_aleatorio) * radio_spawn
