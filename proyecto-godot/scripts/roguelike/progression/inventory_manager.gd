# Para gestioanr armas y amuletos equipados

class_name InventoryManager
extends Node

signal inventario_cambiado # Para ir avisando cuando cambiemos el inventario

@export var max_armas: int = 2
@export var max_amuletos: int = 4
@export_range(0.1, 1.0, 0.05) var suelo_cd: float = 0.40 # Límite para no anular el cooldown

@export var jugador: CharacterBody2D # Para almacenar al jugador

# Para referencias atributos internos de el nodo Player
var stats: Node = null
var recolector: Node = null
var contenedor_armas: Node2D = null



var armas: Dictionary = {} # Armas: { id_arma (StringName): BaseWeapon }
var amuletos: Dictionary = {} # Amuletos: { id_objeto (StringName): { "datos": ItemData, "nivel": int } }

# Subidas de stas acumuladas por los amuletos
var mult_danio_global: float = 1.0
var mult_cd_global: float = 1.0
var mult_area_global: float = 1.0
var mult_vel_proyectil_global: float = 1.0
var bonus_cantidad_global: int = 0
var bonus_duracion_global: float = 0.0

func _ready() -> void:
	_resolver_referencias()
	_registrar_armas_iniciales()
	recalcular_bonos()
	
func _resolver_referencias() -> void:
	# Inicializamos al jugador
	if jugador == null:
		jugador = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if jugador == null:
		push_warning("InventoryManager: no se encontró el nodo Player.")
		return
		
	# Inicializamos atributos internos del jugador
	stats = jugador.get_node_or_null("PlayerStats")
	recolector = jugador.get_node_or_null("PickupArea")
	contenedor_armas = jugador.get_node_or_null("WeaponsContainer") as Node2D
	
	# Para gestionar si no se han inicializado bien
	if stats == null:
		push_warning("InventoryManager: no se encontró Player/PlayerStats.")
	if recolector == null:
		push_warning("InventoryManager: no se encontró Player/PickupArea.")
	if contenedor_armas == null:
		push_warning("InventoryManager: no se encontró Player/WeaponsContainer.")

# Para insertar las armas iniciales del jugador
func _registrar_armas_iniciales() -> void:
	if contenedor_armas == null:
		return
	
	# Para cada arma
	for hijo in contenedor_armas.get_children():
		var arma: BaseWeapon = hijo as BaseWeapon
		
		if arma != null and arma.datos != null and arma.datos.id_arma != &"":
			armas[arma.datos.id_arma] = arma
			print("InventoryManager: arma inicial detectada -> ", arma.datos.id_arma, " (Nvl ", arma.nivel_actual, ")")

#Consultas para el LevelUpManager
func tiene_hueco_arma() -> bool:
	if armas.size() < max_armas:
		return true
	else:
		return false

func tiene_hueco_amuleto() -> bool:
	if amuletos.size() < max_amuletos:
		return true
	else:
		return false
		
func tiene_arma(id_arma: StringName) -> bool:
	return armas.has(id_arma)
	
func get_arma(id_arma: StringName) -> BaseWeapon:
	if armas.has(id_arma):
		return armas[id_arma] as BaseWeapon
		
	return null

func tiene_amuleto(id_objeto: StringName) -> bool:
	return amuletos.has(id_objeto)


func get_nivel_amuleto(id_objeto: StringName) -> int:
	if amuletos.has(id_objeto):
		var entrada: Dictionary = amuletos[id_objeto]
		return int(entrada["nivel"])
	return 0


func get_lista_armas() -> Array[BaseWeapon]:
	var resultado: Array[BaseWeapon] = []
	
	# Para cada arma
	for valor in armas.values():
		var arma: BaseWeapon = valor as BaseWeapon
		if arma != null:
			resultado.append(arma)
			
	return resultado


func get_lista_amuletos() -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	
	# Para cada amuleto
	for valor in amuletos.values():
		if valor is Dictionary:
			resultado.append(valor as Dictionary)
			
	return resultado
	
# Devuelve las etiquetas de mejoras disponibles presentes en al menos un arma
func get_etiquetas_mejora() -> Array[StringName]:
	var etiquetas: Array[StringName] = []
	
	# Para cada arma
	for valor in armas.values():
		var arma: BaseWeapon = valor as BaseWeapon
		
		if arma == null or arma.datos == null:
			continue

		for etiqueta in arma.datos.mejoras_disponibles:
			if etiquetas.has(etiqueta) == false:
				etiquetas.append(etiqueta)
				
	return etiquetas
	
# Acciones de equipamiento y mejoras

# Para equipar una nuev arma en el inventario
func equipar_arma(datos_arma: WeaponData) -> bool:
	if datos_arma == null or datos_arma.id_arma == &"":
		return false
		
	if armas.has(datos_arma.id_arma):
		return false
		
	if tiene_hueco_arma() == false: # Tenemeos que tner hueco para otra arma en el inventario
		return false
		
	if contenedor_armas == null or datos_arma.escena_arma == null:
		push_warning("InventoryManager: falta WeaponsContainer o escena_arma en " + str(datos_arma.id_arma))
		return false
		
	var instancia: Node = datos_arma.escena_arma.instantiate()
	var nueva_arma: BaseWeapon = instancia as BaseWeapon
	if nueva_arma == null:
		instancia.queue_free()
		push_warning("InventoryManager: escena_arma no hereda de BaseWeapon en " + str(datos_arma.id_arma))
		return false
		
	nueva_arma.datos = datos_arma
	_aplicar_bonos_a_arma(nueva_arma)

	# Insertamos el nuevo arma y devolvemos el true de que se ha insertado con exito
	contenedor_armas.add_child(nueva_arma)
	armas[datos_arma.id_arma] = nueva_arma
	
	print("InventoryManager: arma equipada -> ", datos_arma.id_arma)
	inventario_cambiado.emit() # Avisamos de que se ha modificado el inventario
	
	return true

func mejorar_arma(id_arma: StringName, tipo_mejora: StringName) -> bool:
	var arma: BaseWeapon = get_arma(id_arma)
	if arma == null or arma.datos == null:
		return false
	if arma.nivel_actual >= arma.datos.nivel_maximo:
		return false

	arma.aplicar_mejora(tipo_mejora)
	print("InventoryManager: arma mejorada -> ", id_arma, " | ", tipo_mejora, " (Nvl ", arma.nivel_actual, ")")
	inventario_cambiado.emit()
	return true

func equipar_o_mejorar_amuleto(datos_item: ItemData) -> bool:
	if datos_item == null or datos_item.id_objeto == &"":
		return false
	
	# Ya tenemos equipado el amuleto, aplicamos la mejora
	if amuletos.has(datos_item.id_objeto):
		var entrada: Dictionary = amuletos[datos_item.id_objeto]
		var nivel_actual: int = int(entrada["nivel"])
		
		if nivel_actual >= datos_item.nivel_maximo:
			return false

		entrada["nivel"] = nivel_actual + 1
		amuletos[datos_item.id_objeto] = entrada
		print("InventoryManager: amuleto subido -> ", datos_item.id_objeto, " (Nvl ", entrada["nivel"], ")")
		
	# Insertamos el amuleto en el inventario
	else:
		if tiene_hueco_amuleto() == false:
			return false

		amuletos[datos_item.id_objeto] = {
			"datos": datos_item,
			"nivel": 1
		}
		print("InventoryManager: amuleto equipado -> ", datos_item.id_objeto, " (Nvl 1)")

	recalcular_bonos()
	inventario_cambiado.emit() # Avisamos de que el inventario ha sido modificado
	return true
	
# Para recalcular los bonos
func recalcular_bonos() -> void:
	var bonus_vel_mov: float = 0.0
	var regen_hp: float = 0.0
	var reduccion_cd: float = 0.0
	var bonus_rango_iman: float = 0.0
	var bonus_vida_max: float = 0.0
	var bonus_danio_pct: float = 0.0
	var bonus_area_pct: float = 0.0
	var bonus_vel_proyectil_pct: float = 0.0
	var bonus_cantidad: int = 0
	var bonus_duracion: float = 0.0

	# Para cada amuleto
	for valor in amuletos.values():
		# Obtenemos el item y su nivel
		var entrada: Dictionary = valor as Dictionary
		var item: ItemData = entrada["datos"] as ItemData
		var nivel: int = int(entrada["nivel"])
		
		if item == null or nivel <= 0:
			continue

		var total: float = item.valor_por_nivel * float(nivel)
		
		match item.tipo_stat:
			ItemData.TipoStat.VELOCIDAD_MOVIMIENTO:
				bonus_vel_mov = bonus_vel_mov + total
			ItemData.TipoStat.REGENERACION_HP:
				regen_hp = regen_hp + total
			ItemData.TipoStat.REDUCCION_COOLDOWN:
				reduccion_cd = reduccion_cd + total
			ItemData.TipoStat.RANGO_RECOGIDA:
				bonus_rango_iman = bonus_rango_iman + total
			ItemData.TipoStat.VIDA_MAXIMA:
				bonus_vida_max = bonus_vida_max + total
			ItemData.TipoStat.DANIO_GLOBAL:
				bonus_danio_pct = bonus_danio_pct + total
			ItemData.TipoStat.AREA_GLOBAL:
				bonus_area_pct = bonus_area_pct + total
			ItemData.TipoStat.VELOCIDAD_PROYECTIL_GLOBAL:
				bonus_vel_proyectil_pct = bonus_vel_proyectil_pct + total
			ItemData.TipoStat.CANTIDAD_GLOBAL:
				bonus_cantidad = bonus_cantidad + (roundi(item.valor_por_nivel) * nivel)
			ItemData.TipoStat.DURACION_GLOBAL:
				bonus_duracion = bonus_duracion + total

	# Guardamos totales para las armas (BaseWeapon filtra automáticamente las condicionales)
	mult_danio_global = 1.0 + bonus_danio_pct
	mult_cd_global = 1.0 - reduccion_cd
	if mult_cd_global < suelo_cd:
		mult_cd_global = suelo_cd

	mult_area_global = 1.0 + bonus_area_pct
	mult_vel_proyectil_global = 1.0 + bonus_vel_proyectil_pct
	bonus_cantidad_global = bonus_cantidad
	bonus_duracion_global = bonus_duracion

	# Estadísticas del jugador
	if jugador != null and jugador.has_method("set_mult_velocidad"):
		jugador.set_mult_velocidad(1.0 + bonus_vel_mov)

	if stats != null:
		if stats.has_method("set_regeneracion"):
			stats.set_regeneracion(regen_hp)
		if stats.has_method("set_bonus_vida_max"):
			stats.set_bonus_vida_max(bonus_vida_max)

	if recolector != null and recolector.has_method("set_multiplicador_rango"):
		recolector.set_multiplicador_rango(1.0 + bonus_rango_iman)

	# Estadísticas de las armas equipadas
	for valor in armas.values():
		var arma: BaseWeapon = valor as BaseWeapon
		if arma != null:
			_aplicar_bonos_a_arma(arma)
			
func _aplicar_bonos_a_arma(arma: BaseWeapon) -> void:
	if arma == null:
		return
		
	arma.set_mult_danio_global(mult_danio_global)
	arma.set_mult_cooldown_global(mult_cd_global)
	arma.set_mult_area_global(mult_area_global)
	arma.set_mult_velocidad_proyectil_global(mult_vel_proyectil_global)
	arma.set_bonus_cantidad_global(bonus_cantidad_global)
	arma.set_bonus_duracion_global(bonus_duracion_global)
