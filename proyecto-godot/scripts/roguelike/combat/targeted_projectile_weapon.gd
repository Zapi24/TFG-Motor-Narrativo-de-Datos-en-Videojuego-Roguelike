# Para controlar las armas con proyetiles dirigidos hacia el enemigo más cercano dentro del rango
extends BaseWeapon

# Segundos entre cada disparo dentro de una misma ráfaga
@export var intervalo_rafaga: float = 0.12
var disparando_rafaga: bool = false

@export var requiere_linea_de_vision: bool = true
@export_flags_2d_physics var capa_obstaculos: int = 16 # Capa 5 de obstaculos

func ejecutar_ataque() -> void:
	if datos == null or datos.escena_proyectil == null:
		return
	
	# No ejecutamos el ataque si seguimos disparando en ráfaga
	if disparando_rafaga == true:
		return
	
	# Antes de iniciar la rafaga, comprobamos que tengamos enemigos a rango
	var enemigo_objetivo: Node2D = _buscar_enemigo_mas_cercano()
	if enemigo_objetivo == null:
		return 
		
	var contenedor_proyectiles: Node2D = get_tree().get_first_node_in_group("projectiles_container") as Node2D
	if contenedor_proyectiles == null:
		print("Aviso: no se encontró ningún nodo en el grupo 'projectiles_container'") # DEPURACION
		return
	
	var cantidad_proyectiles: int = get_cantidad_final()
	var separacion_projectiles: float = _calcular_separacion_rafaga(cantidad_proyectiles) 
	
	disparando_rafaga = true

	# Para cada proyectil
	for i: int in range(cantidad_proyectiles):
		if datos == null or datos.escena_proyectil == null:
			break
		
		# Rebuscamos el objetivo antes de cada disparo (para que no se lancen proyectiles al aire si matamos al enemigo inicial)
		if i > 0:
			enemigo_objetivo = _buscar_enemigo_mas_cercano()
			# Puede ser que no tengamos enemigos a rango
			if enemigo_objetivo == null: 
				break
				
		# Disparamos el proyectil
		_disparar_proyectil(enemigo_objetivo, contenedor_proyectiles)
		
		# Esperamos antes del siguiente proyectil, salvo tras el último de la ráfaga
		if i < cantidad_proyectiles - 1:
			await get_tree().create_timer(separacion_projectiles, false).timeout
			if not is_inside_tree() or not is_instance_valid(contenedor_proyectiles):
				disparando_rafaga = false
				return
		
	disparando_rafaga = false
	
func _disparar_proyectil(enemigo_objetivo: Node2D, contenedor_proyectiles: Node2D) -> void:
	
	var direccion_disparo: Vector2 = global_position.direction_to(enemigo_objetivo.global_position)
	var proyectil: Area2D = datos.escena_proyectil.instantiate() as Area2D
	
	# Establecemos el proyectil sobre el jugador
	contenedor_proyectiles.add_child(proyectil)
	proyectil.global_position = global_position
	
	proyectil.inicializar(direccion_disparo, get_velocidad_proyectil_final(), get_danio_final(), get_area_final(), get_perforacion_final())
	reproducir_sonido_ataque()
	
func _calcular_separacion_rafaga(cantidad_proyectiles: int) -> float:
	# Vemos si tenemos los suficientes proyectiles para poder calcular su separación entre ellos
	if cantidad_proyectiles <=1 :
		return 0.0
		
	# Evita que una ráfaga larga se solape con el siguiente ciclo cuando bajes mucho el cooldown
	var tiempo_maximo_rafaga: float = get_cooldown_final() * 0.75
	var separacion_maxima: float = tiempo_maximo_rafaga / float(cantidad_proyectiles - 1)
	
	if intervalo_rafaga < separacion_maxima:
		return intervalo_rafaga
	else:
		return separacion_maxima
		
# Devuelve el enemigo más cercano dentro del rango que no se encuentre detras de ningún obstaculo
func _buscar_enemigo_mas_cercano() -> Node2D:
	# Obtenemos la lista de enemigos total
	var lista_enemigos: Array[Node] = get_tree().get_nodes_in_group("enemies")
	var enemigo_mas_cercano: Node2D = null
	var candidatos: Array[Dictionary] = [] 
	
	# Para calcular la distancia dentro del rango 
	var distancia_minima: float = datos.rango_base * datos.rango_base

	# Para cada enemigo
	for enemigo in lista_enemigos:
		if enemigo == null or is_instance_valid(enemigo) == false:
			continue
		
		# Mide la distancia desde el personaje principal al enemigo
		var distancia: float = global_position.distance_squared_to(enemigo.global_position)
		
		# Vemos el enemigo con menor distancia de todo el listado
		if distancia <= distancia_minima:
			# Solo actualizamos si NO hay un muro en medio
			if requiere_linea_de_vision == false or _puedo_ver_al_enemigo(enemigo):
				distancia_minima = distancia # Será el enemigo mas cercano hasta al momento
				enemigo_mas_cercano = enemigo

	return enemigo_mas_cercano # Devolvemos el enemigo encontrado mas cercano
	
# Lanza una línea invisible desde el jugador hasta el enemigo para ver si choca con un muro
func _puedo_ver_al_enemigo(enemigo: Node2D) -> bool:
	var espacio: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var rayo: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position, # Posicion inicial
		enemigo.global_position, # POsicion final
		capa_obstaculos # Obstaculo
	)
	rayo.collide_with_areas = false
	rayo.collide_with_bodies = true

	var choque: Dictionary = espacio.intersect_ray(rayo)

	# Si el choque esta vacio
	if choque.is_empty():
		return true
	else:
		return false
