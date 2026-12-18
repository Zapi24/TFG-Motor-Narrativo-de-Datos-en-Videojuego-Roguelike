# Se encarga de gestionar la aparición, progreso y fusión de Orbes de autoestima cuando se mueren los enemigos
extends Node

@export var escena_orbe: PackedScene 
@export var contenedor_enemigos: Node2D
@export var contenedor_drops: Node2D

@export_group("Fusión y Límites")
@export var radio_fusion: float = 48.0 # Distancia max en píxeles fusionar orbes
@export var max_orbes: int = 150 # Tope de orbes simultáneos en pantalla

@export_group("Escalado")
@export var mult_exp: float = 1.0 # Para poder subir el multiplicador

func _ready() -> void:
	if contenedor_enemigos == null:
		return
	
	# Conectamos los enemigos que ya hayan spawneado en el nivel
	for hijo in contenedor_enemigos.get_children():
		_conectar_enemigo(hijo)
		
	# Y los nuevos que vaya generando el spawner
	contenedor_enemigos.child_entered_tree.connect(_conectar_enemigo)
	
func set_mult_exp(nuevo_mult: float) -> void:
	if nuevo_mult < 0.1:
		mult_exp = 0.1
	else:
		mult_exp = nuevo_mult
		
func _conectar_enemigo(nodo: Node) -> void:
	if nodo == null or nodo.has_signal("ha_muerto") == false:
		return
	if nodo.ha_muerto.is_connected(_on_enemigo_muerto) == false:
		nodo.ha_muerto.connect(_on_enemigo_muerto)
		
func _on_enemigo_muerto(pos_muerte: Vector2, exp_base: int) -> void:
	var exp_final: int = roundi(float(exp_base) * mult_exp)
	
	if exp_final < 1:
		exp_final = 1 # Minimo nos darán uno de experiencia
		
	# Diferimos porque ha_muerto puede emitirse en mitad de una colisión física
	call_deferred("_crear_o_fusionar_orbe", pos_muerte, exp_final)
	
func _crear_o_fusionar_orbe(pos: Vector2, cantidad_exp: int) -> void:
	if escena_orbe == null or contenedor_drops == null:
		return
	
	var orbe_cerca: ExpOrb = null
	var dist_minima: float = radio_fusion
	
	var orbe_lejos: ExpOrb = null
	var dist_maxima: float = -1.0
	var total_orbes: int = 0
	
	# Para cada uno de los orbes del contenedor
	for nodo in contenedor_drops.get_children():
		var orbe: ExpOrb = nodo as ExpOrb
		
		if orbe == null:
			continue
		
		total_orbes = total_orbes + 1
		
		# Solo fusionaremos orbes en reposo, los atraidos no
		if orbe.esta_en_reposo() == false:
			continue
			
		var dist: float = pos.distance_to(orbe.global_position)
		
		if dist <= dist_minima:
			dist_minima = dist
			orbe_cerca = orbe

		if dist > dist_maxima:
			dist_maxima = dist
			orbe_lejos = orbe
	
	# SI hay un orbe cerca, sumamos la experiencia
	if orbe_cerca != null:
		orbe_cerca.sumar_experiencia(cantidad_exp)
		return
		
	# Si llegamos al tope de nodos, metemos la exp restante en el orbe en reposo mas lejano
	if total_orbes >= max_orbes and orbe_lejos != null:
		orbe_lejos.sumar_experiencia(cantidad_exp)
		return
		
	# Si podemos seguir metiendo nodos, metemos uno nuevo
	var nuevo_orbe: ExpOrb = escena_orbe.instantiate() as ExpOrb
	contenedor_drops.add_child(nuevo_orbe)
	nuevo_orbe.global_position = pos
	nuevo_orbe.inicializar(cantidad_exp)
