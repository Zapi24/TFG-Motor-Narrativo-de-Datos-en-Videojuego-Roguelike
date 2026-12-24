# Controla el comportamiento de un enemigo definiendo persecución, vida y muerte
extends CharacterBody2D

signal ha_muerto(posicion_muerte: Vector2, experiencia_otorgada: int)
signal recibio_danio

@export var velocidad: float = 80.0
@export var vida_maxima: float = 10.0
@export var danio_contacto: float = 5.0 # Es el daño que tendrá el enemigo base
@export var experiencia_al_morir: int = 1

# Grupo para configurar como los enemigos esquivan los muros
@export_group("Evasión de Obstáculos")
@export_flags_2d_physics var capa_obstaculos: int = 16 # Capa 5 para los obstaculos
@export_range(0.2, 1.0, 0.05) var factor_velocidad_rodeo: float = 0.4 # Velocidad reducida al bordear
@export var duracion_rodeo: float = 0.35 # Segundos que mantiene el desvío tras chocar con un muro


@export var friccion_empuje: float = 700.0
var velocidad_empuje: Vector2 = Vector2.ZERO

# Constantes internas para el comportamiento antibloqueo
const DISTANCIA_DETECCION_MURO: float = 120.0
const TIEMPO_ATASCO_PARA_INVERTIR: float = 0.25
const COOLDOWN_CAMBIO_LADO: float = 0.6

@onready var sprite: Sprite2D = $Sprite2D

var vida_actual: float = 0.0
var objetivo: Node2D = null
var esta_muerto: bool = false

# Para el rodeo de obstaculos
var tiempo_rodeo_restante: float = 0.0
var direccion_rodeo: Vector2 = Vector2.ZERO
var ultimo_normal_muro: Vector2 = Vector2.ZERO
var lado_desvio_defecto: float = 1.0

# Estado para evitar bloqueos cuando varios enemigos se frenan entre sí
var tiempo_atascado: float = 0.0
var cooldown_inversion_restante: float = 0.0

func _ready() -> void:
	vida_actual = vida_maxima
	objetivo = get_tree().get_first_node_in_group("player") as Node2D # El objetivo será el jugador
	
	#  50% de prob de elegir izquierda (-1) o derecha (1) al bordear un muro
	if randf() < 0.5:
		lado_desvio_defecto = -1.0
	
func _physics_process(delta: float) -> void:
	# Para evitar errores, si no hubiese establecido el objetivo todavía lo forzamos
	if objetivo == null or is_instance_valid(objetivo) == false:
		objetivo = get_tree().get_first_node_in_group("player") as Node2D
		return

	# La direccion será la posición del jugador (objetivo)
	var direccion_jugador: Vector2 = global_position.direction_to(objetivo.global_position)
	
	_actualizar_temporizadores_rodeo(delta, direccion_jugador)
		
	# Por defecto avanzamos hacia el jugador	
	var direccion_movimiento: Vector2 = direccion_jugador
	var velocidad_actual: float = velocidad
	
	# Si estamos en modo rodeo mezclamos el movimiento lateral con el avance hacia el jugador
	if tiempo_rodeo_restante > 0.0:
		var direccion_mezclada: Vector2 = direccion_rodeo + (direccion_jugador * 0.2)
		direccion_movimiento = direccion_mezclada.normalized()
		velocidad_actual = velocidad * factor_velocidad_rodeo
	
	velocity = (direccion_movimiento * velocidad_actual) + velocidad_empuje
	move_and_slide()
	velocidad_empuje = velocidad_empuje.move_toward(Vector2.ZERO, friccion_empuje * delta)
	
	# Despues de movernos revisamos si hemos chocado contra algún obstáculo
	_comprobar_choque_obstaculo(direccion_jugador)
	# Comrpobamos si se ha quedado frenado/atascado en modo rodeo
	_comprobar_atasco_rodeo(delta, velocidad_actual)
	
	# Para que de la vuelta horizontalmente el sprite
	if direccion_jugador.x != 0.0:
		sprite.flip_h = direccion_jugador.x < 0.0
		
# Para gestionar los contadores del rodeo e invertir el lado
func _actualizar_temporizadores_rodeo(delta: float, direccion_jugador: Vector2) -> void:
	if cooldown_inversion_restante > 0.0:
		cooldown_inversion_restante = cooldown_inversion_restante - delta

	if tiempo_rodeo_restante <= 0.0:
		tiempo_atascado = 0.0
		return

	var jugador_en_lado_abierto: bool = ultimo_normal_muro.dot(direccion_jugador) > 0.2
	var jugador_en_sentido_opuesto: bool = direccion_rodeo.dot(direccion_jugador) < -0.5 and cooldown_inversion_restante <= 0.0

	if jugador_en_lado_abierto or jugador_en_sentido_opuesto:
		tiempo_rodeo_restante = 0.0
		tiempo_atascado = 0.0
	else:
		tiempo_rodeo_restante = tiempo_rodeo_restante - delta
		
# Revisamos las colisiones del ultimo movimiento para ver si chocó contra un muro
func _comprobar_choque_obstaculo(direccion_jugador: Vector2) -> void:
	
	var cantidad_colisiones: int = get_slide_collision_count()
	if cantidad_colisiones == 0:
		return
		
	var colisiono_con_enemigo: bool = false
	
	for i in range(cantidad_colisiones):
		var colision: KinematicCollision2D = get_slide_collision(i)
		var obstaculo: CollisionObject2D = colision.get_collider() as CollisionObject2D

		# Si no pertenece a la capa de obstáculos, lo ignoramos
		if obstaculo == null:
			continue
			
		if (obstaculo.collision_layer & capa_obstaculos) != 0:
			_activar_o_actualizar_rodeo(colision.get_normal(), obstaculo, direccion_jugador)
			return
		else:
			colisiono_con_enemigo = true
			
	# Si solo chocó con otros enemigos, lanzamos un rayo corto para ver si hay un muro tambien
	if colisiono_con_enemigo == true:
		var impacto_muro: Dictionary = _detectar_muro_delante(direccion_jugador)
		if impacto_muro.is_empty() == false:
			var muro: Node2D = impacto_muro["collider"] as Node2D
			var normal_muro: Vector2 = impacto_muro["normal"]
			_activar_o_actualizar_rodeo(normal_muro, muro, direccion_jugador)
				
func _activar_o_actualizar_rodeo(normal: Vector2, obstaculo: Node2D, direccion_jugador: Vector2) -> void:
	if normal == Vector2.ZERO:
		return

	var no_estaba_bordeando: bool = tiempo_rodeo_restante <= 0.0
	var muro_frena_rodeo: bool = direccion_rodeo.dot(normal) < -0.5

	if no_estaba_bordeando or muro_frena_rodeo:
		direccion_rodeo = _elegir_tangente_rodeo(normal, obstaculo, direccion_jugador)

	ultimo_normal_muro = normal
	tiempo_rodeo_restante = duracion_rodeo
	
# Lanza un rayo corto ignorando enemigos (solo Capa 5) para detectar si un muro corta el paso
func _detectar_muro_delante(direccion_jugador: Vector2) -> Dictionary:
	var distancia_al_jugador: float = global_position.distance_to(objetivo.global_position)
	var longitud_rayo: float = DISTANCIA_DETECCION_MURO

	if distancia_al_jugador < longitud_rayo:
		longitud_rayo = distancia_al_jugador

	if longitud_rayo <= 1.0:
		return {}

	var destino: Vector2 = global_position + (direccion_jugador * longitud_rayo)
	var espacio: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var rayo: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position,
		destino,
		capa_obstaculos
	)
	rayo.collide_with_areas = false
	rayo.collide_with_bodies = true

	return espacio.intersect_ray(rayo)


# Si en modo rodeo el enemigo apenas progresa, prueba a rodear por el lado contrario
func _comprobar_atasco_rodeo(delta: float, velocidad_objetivo: float) -> void:
	if tiempo_rodeo_restante <= 0.0:
		return

	var velocidad_real: float = get_real_velocity().length()
	if velocidad_real < velocidad_objetivo * 0.3:
		tiempo_atascado = tiempo_atascado + delta

		if tiempo_atascado >= TIEMPO_ATASCO_PARA_INVERTIR and cooldown_inversion_restante <= 0.0:
			direccion_rodeo = -direccion_rodeo
			tiempo_atascado = 0.0
			cooldown_inversion_restante = COOLDOWN_CAMBIO_LADO
			tiempo_rodeo_restante = duracion_rodeo
	else:
		tiempo_atascado = 0.0
		
# Calcula las dos direcciones paralelas al muro y elige la que acerque más al jugador
func _elegir_tangente_rodeo(normal: Vector2, obstaculo: Node2D,  direccion_jugador: Vector2) -> Vector2:
	var tangente_a: Vector2 = normal.orthogonal() # 90 grados hacia un lado
	var tangente_b: Vector2 = -tangente_a # 90 grados hacia el lado contrario
	var alineacion: float = tangente_a.dot(direccion_jugador)

	# Si el jugador está claramente más cerca por uno de los dos lados, elegimos ese
	if absf(alineacion) > 0.15:
		if alineacion > 0.0:
			return tangente_a
		else:
			return tangente_b
			
	# Si el muro está recto frente al jugador, nos abrimos según la posición respecto al centro del muro
	if obstaculo != null:
		var desplazamiento_desde_centro: Vector2 = global_position - obstaculo.global_position
		var lado_muro: float = desplazamiento_desde_centro.dot(tangente_a)
		if absf(lado_muro) > 4.0:
			if lado_muro > 0.0:
				return tangente_a
			else:
				return tangente_b

	# Si el muro es completamente recto respecto al jugador, usamos el lado aleatorio de este enemigo
	return tangente_a * lado_desvio_defecto
		
func recibir_danio(cantidad: float) -> void:
	if esta_muerto or cantidad <= 0.0:
		return
	
	vida_actual = vida_actual - cantidad
	recibio_danio.emit()
	if vida_actual <= 0.0:
		morir()

func morir() -> void:
	if esta_muerto:
		return
		
		
	ha_muerto.emit(global_position, experiencia_al_morir)
	queue_free()
		
func aplicar_empuje(impulso: Vector2) -> void:
	if esta_muerto:
		return
	
	velocidad_empuje = velocidad_empuje + impulso
	if velocidad_empuje.length() > 450.0:
		velocidad_empuje = velocidad_empuje.limit_length(450.0)
