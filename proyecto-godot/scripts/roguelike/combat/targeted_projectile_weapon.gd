# Para controlar las armas con proyetiles dirigidos hacia el enemigo más cercano dentro del rango
extends BaseWeapon

# Separación en grados entre cada proyectil cuando se disparan varios a la vez
const GRADOS_ENTRE_PROYECTILES: float = 10.0

func ejecutar_ataque() -> void:
	if datos == null or datos.escena_proyectil == null:
		return

	# Buscamos al enemigo más cercano dentro del rango del arma
	var objetivo: Node2D = _buscar_enemigo_mas_cercano()
	if objetivo == null:
		return # Si no hay enemigos cerca, no disparamos

	# Obtenemos el contenedor donde se guardarán los distintos proyectiles
	var contenedor_proyectiles: Node2D = get_tree().get_first_node_in_group("projectiles_container") as Node2D
	if contenedor_proyectiles == null:
		print("Aviso: no se encontró ningún nodo en el grupo 'projectiles_container'")	#DEPURACION
		return

	# Calculamos la direccion hacia el enemigo y cuandos proyectiles lanzamos
	var direccion_central: Vector2 = global_position.direction_to(objetivo.global_position)
	var cantidad_proyectiles: int = get_cantidad_final()
	var separacion_radianes: float = deg_to_rad(GRADOS_ENTRE_PROYECTILES)

	# Calculamos el ángulo inicial para que el abanico quede centrado en el enemigo
	var angulo_total_abanico: float = (cantidad_proyectiles - 1) * separacion_radianes
	var angulo_inicial: float = -angulo_total_abanico / 2.0

	# Creamos y lanzamos cada proyectil
	for i in range(cantidad_proyectiles):
		var angulo_este_proyectil: float = angulo_inicial + (i * separacion_radianes)
		var direccion_disparo: Vector2 = direccion_central.rotated(angulo_este_proyectil)

		var proyectil: Area2D = datos.escena_proyectil.instantiate() as Area2D
		proyectil.global_position = global_position
		contenedor_proyectiles.add_child(proyectil)

		# Pasamos los datos en el orden exacto que espera projectile.gd:
		# (dirección, daño, velocidad, escala_area, perforación)
		if proyectil.has_method("inicializar"):
			proyectil.inicializar(
				direccion_disparo,
				get_danio_final(),
				datos.velocidad_proyectil_base,
				get_area_final(),
				get_perforacion_final()
			)

func _buscar_enemigo_mas_cercano() -> Node2D:
	# Obtenemos la lista de enemigos total
	var lista_enemigos: Array[Node] = get_tree().get_nodes_in_group("enemies")
	var enemigo_mas_cercano: Node2D = null
	
	# Para calcular la distancia dentro del rango 
	var distancia_minima: float = datos.rango_base * datos.rango_base

	for nodo in lista_enemigos:
		var enemigo: Node2D = nodo as Node2D
		
		if enemigo == null:
			continue
		if is_instance_valid(enemigo) == false:
			continue

		var distancia: float = global_position.distance_squared_to(enemigo.global_position)
		
		# Vemos si la distancia esta dentro de nuestro rango
		if distancia <= distancia_minima:
			distancia_minima = distancia
			enemigo_mas_cercano = enemigo

	return enemigo_mas_cercano # Devolvemos el enemigo encontrado mas cercano
