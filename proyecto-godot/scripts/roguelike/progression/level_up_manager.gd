# Gestiona las subidad de nivel, las cartas ponderadas y aplicamos la opción elegida
class_name LevelUpManager
extends Node

const COLOR_ARMA: Color = Color(0.549, 0.651, 0.757, 1.0)   
const COLOR_AMULETO: Color = Color(0.702, 0.588, 0.710, 1.0) 
const COLOR_CURACION: Color = Color(0.910, 0.847, 0.659, 1.0)

# Los distintos tipos de cartas que hay al subir de nivel
const TIPO_ARMA_NUEVA: StringName = &"arma_nueva"
const TIPO_ARMA_MEJORA: StringName = &"arma_mejora"
const TIPO_AMULETO_NUEVO: StringName = &"amuleto_nuevo"
const TIPO_AMULETO_MEJORA: StringName = &"amuleto_mejora"
const TIPO_CURACION: StringName = &"curacion"

@export_group("Referencias")
@export var inventario: InventoryManager
@export var experience_manager: Node
@export var menu: LevelUpMenu
@export var jugador: CharacterBody2D 
@export var run_state_manager: RunStateManager

@export_group("Catálogos")
@export var armas_del_nivel: Array[WeaponData] = []
@export var amuletos_disponibles: Array[ItemData] = []

@export_group("Reglas de selección")
@export var cartas_por_nivel: int = 3
@export var nivel_minimo_nueva_arma: int = 2
@export_range(0.0, 1.0, 0.05) var umbral_curacion: float = 0.75
@export_range(0.1, 1.0, 0.05) var porcentaje_curacion: float = 0.50

@export_group("Pesos")
@export var peso_mejora_arma: int = 40
@export var peso_mejora_amuleto: int = 35
@export var peso_nuevo_amuleto: int = 15
@export var peso_nueva_arma: int = 10

var stats: Node = null
var niveles_pendientes: Array[int] = []
var mostrando_menu: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolver_referencias()
	_conectar_senales()
	
func _resolver_referencias() -> void:
	# Instanciamos el jugador
	if jugador == null:
		jugador = get_tree().get_first_node_in_group("player") as CharacterBody2D

	# Obetemeos los stats del jugador
	if jugador != null:
		stats = jugador.get_node_or_null("PlayerStats")

	# Comprobaciones necesarias al añadir el nodo en el inspector
	if inventario == null:
		push_warning("LevelUpManager: falta asignar InventoryManager en el Inspector.")
	if experience_manager == null:
		push_warning("LevelUpManager: falta asignar ExperienceManager en el Inspector.")
	if menu == null:
		push_warning("LevelUpManager: falta asignar LevelUpMenu en el Inspector.")
	if run_state_manager == null:
		push_warning("LevelUpManager: falta asignar RunStateManager en el Inspector.")
		
func _conectar_senales() -> void:
	if experience_manager != null and experience_manager.has_signal("nivel_subido"):
		if experience_manager.nivel_subido.is_connected(_on_nivel_subido) == false:
			experience_manager.nivel_subido.connect(_on_nivel_subido)

	if menu != null and menu.opcion_elegida.is_connected(_on_opcion_elegida) == false:
		menu.opcion_elegida.connect(_on_opcion_elegida)
		
# Por si tiene que cancelar la subida de nivel cuando RunStateManager prioriza estados de DERROTA o VICTORIA (ocurren a la vez)
func cancelar_por_fin_de_run() -> void:
	niveles_pendientes.clear()
	mostrando_menu = false
	
	if menu != null:
		menu.cerrar_forzado()

 # Recibe la señal de nivel_subido (se dispara cada vez que el jugador sube de nivel) 
func _on_nivel_subido(nuevo_nivel: int) -> void:
	# Si el jugador ya esta muerto 
	if stats != null and "esta_muerto" in stats and bool(stats.get("esta_muerto")) == true:
		return

	if run_state_manager == null:
		push_error("LevelUpManager: no se puede abrir LEVEL_UP sin RunStateManager asignado.")
		return

	# Si ya está abierto el menú de subida de nivel, encolamos sin tocar pausa ni música
	if mostrando_menu == true:
		if run_state_manager.estado_actual != RunStateManager.Estado.LEVEL_UP:
			return
			
		niveles_pendientes.append(nuevo_nivel)
		return

	# Pedimos permiso al manager antes de encolar o abrir cartas
	if run_state_manager.solicitar_level_up() == false:
		return
		
	# Añadimos el nivel a una colsa para gestionar si recogemos mucha experiencia de golpe y subimos varios niveles
	niveles_pendientes.append(nuevo_nivel)
	_procesar_siguiente_nivel()
	

# Gestiona el flujo de abrir/cerrar el menu de subida de nibel
func _procesar_siguiente_nivel() -> void:
	# Si falta el inventario o el menu 
	if inventario == null or menu == null:
		niveles_pendientes.clear() # Limpiamos la cola
		mostrando_menu = false # Cierra el menu
		
		if menu != null:
			menu.cerrar_forzado()
		if run_state_manager != null:
			run_state_manager.finalizar_level_up()
			
		return
	
	# Lo mismo pero si el jugador esta muerto
	if stats != null and "esta_muerto" in stats and bool(stats.get("esta_muerto")) == true:
		cancelar_por_fin_de_run()
		return
	
	# Por si el manager no esta en el estado correcto para el Level Up Menu
	if run_state_manager != null and run_state_manager.estado_actual != RunStateManager.Estado.LEVEL_UP:
		cancelar_por_fin_de_run()
		return
	
	# Si la vida de niveles_pendientes esta vacia significa que ya hemos elegido todas las opciones
	if niveles_pendientes.is_empty() == true:
		menu.cerrar()
		mostrando_menu = false
		
		if run_state_manager != null:
			run_state_manager.finalizar_level_up()
			
		return

	# Obtenemos el nivel actual y generamos las opciones de las cartas
	var nivel_actual: int = niveles_pendientes.pop_front() # Saca el primer nivel de la cola
	var opciones: Array[Dictionary] = _generar_opciones(nivel_actual)

	if opciones.is_empty() == true:
		_procesar_siguiente_nivel()
		return

	# Mostramos el menu y pausamos el juego 
	mostrando_menu = true 
	var abierto_ok: bool = menu.abrir(opciones,nivel_actual)
	
	if abierto_ok == false:
		niveles_pendientes.clear()
		mostrando_menu = false
		menu.cerrar_forzado()
		
		if run_state_manager != null:
			run_state_manager.finalizar_level_up()

# Decide que cartas aparecen en pantalla  
func _generar_opciones(nivel_actual: int) -> Array[Dictionary]:
	var opciones: Array[Dictionary] = []
	var usados: Dictionary = {}
	var nueva_arma_elegida: bool = false

	# Verificamos si añadir la opción de la curación si cumple los requisitos
	var incluir_curacion: bool = _necesita_curacion()
	var huecos_aleatorios: int = cartas_por_nivel
	if incluir_curacion == true:
		# Reservamos el hueco
		if cartas_por_nivel - 1 > 0:
			huecos_aleatorios = cartas_por_nivel - 1
		else:
			huecos_aleatorios = 0   
			
	# Para cada uno de los huecos que tenemos para meter una carta
	for i in range(huecos_aleatorios):
		# Obtewnemos las listas de candidatos posivbles tanto de mejoras de armas, amuletos y nuevos amuletos
		var cand_mejora_arma: Array[Dictionary] = _obtener_candidatos_mejora_arma(usados)
		var cand_mejora_amuleto: Array[Dictionary] = _obtener_candidatos_mejora_amuleto(usados)
		var cand_nuevo_amuleto: Array[Dictionary] = _obtener_candidatos_nuevo_amuleto(usados)
		var cand_nueva_arma: Array[Dictionary] = []
		
		# Solo cojemos una nueva arma si tenemos el hueco disponible 
		if nueva_arma_elegida == false and nivel_actual >= nivel_minimo_nueva_arma:
			cand_nueva_arma = _obtener_candidatos_nueva_arma(usados)

		var categorias: Array[Dictionary] = []
		var peso_total: int = 0
		
		# Metemos en categorias aquelals lista suq eno estén vacías y tengan su peso mayor a 0
		if cand_mejora_arma.is_empty() == false and peso_mejora_arma > 0:
			categorias.append({ "lista": cand_mejora_arma, "peso": peso_mejora_arma, "es_arma_nueva": false })
			peso_total = peso_total + peso_mejora_arma

		if cand_mejora_amuleto.is_empty() == false and peso_mejora_amuleto > 0:
			categorias.append({ "lista": cand_mejora_amuleto, "peso": peso_mejora_amuleto, "es_arma_nueva": false })
			peso_total = peso_total + peso_mejora_amuleto

		if cand_nuevo_amuleto.is_empty() == false and peso_nuevo_amuleto > 0:
			categorias.append({ "lista": cand_nuevo_amuleto, "peso": peso_nuevo_amuleto, "es_arma_nueva": false })
			peso_total = peso_total + peso_nuevo_amuleto

		if cand_nueva_arma.is_empty() == false and peso_nueva_arma > 0:
			categorias.append({ "lista": cand_nueva_arma, "peso": peso_nueva_arma, "es_arma_nueva": true })
			peso_total = peso_total + peso_nueva_arma

		if categorias.is_empty() == true or peso_total <= 0:
			break
		
		# A partir de los pesos calculamos las probabilidades y obtenemos las cartas
		var tirada: int = randi_range(1, peso_total)
		var acumulado: int = 0
		var categoria_elegida: Dictionary = categorias[categorias.size() - 1]

		for cat in categorias:
			acumulado = acumulado + int(cat["peso"])
			if tirada <= acumulado:
				categoria_elegida = cat
				break

		var lista_elegida: Array[Dictionary] = categoria_elegida["lista"]
		var indice: int = randi_range(0, lista_elegida.size() - 1)
		var opcion_elegida: Dictionary = lista_elegida[indice]

		usados[str(opcion_elegida["clave"])] = true
		if bool(categoria_elegida["es_arma_nueva"]) == true:
			nueva_arma_elegida = true

		opciones.append(opcion_elegida)

	# Para el slot 3 si necesitamos curación
	if incluir_curacion == true or opciones.is_empty() == true:
		opciones.append(_crear_opcion_curacion())

	return opciones
	
func _obtener_candidatos_mejora_arma(usados: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	
	# Para cada arma
	for arma in inventario.get_lista_armas():
		if arma == null or arma.datos == null:
			continue
			
		if arma.nivel_actual >= arma.datos.nivel_maximo:
			continue
		# Metemos en el resultado aquelas arrmas que cuya clave no este en usados
		for tipo_mejora in arma.datos.mejoras_disponibles:
			var clave: String = "arma_mejora_" + str(arma.datos.id_arma) + "_" + str(tipo_mejora)
			
			if usados.has(clave) == true:
				continue
				
			resultado.append(_crear_opcion_mejora_arma(arma, tipo_mejora, clave))

	return resultado
	
func _obtener_candidatos_mejora_amuleto(usados: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []

	# Para cada amuleto (descartamos los que ya estén en nivel maximo)
	for entrada in inventario.get_lista_amuletos():
		var item: ItemData = entrada.get("datos", null) as ItemData
		var nivel: int = int(entrada.get("nivel", 0))
		
		if item == null or nivel >= item.nivel_maximo:
			continue

		var clave: String = "amuleto_mejora_" + str(item.id_objeto)
		
		if usados.has(clave) == true:
			continue
			
		resultado.append(_crear_opcion_amuleto(item, nivel, false, clave))

	return resultado

func _obtener_candidatos_nuevo_amuleto(usados: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	
	# Si no hay huevo en el inventario devovlemos un resultado vacio
	if inventario.tiene_hueco_amuleto() == false:
		return resultado

	var etiquetas_armas: Array[StringName] = inventario.get_etiquetas_mejora()

	# Para cada amuleto 
	for item in amuletos_disponibles:
		if item == null or item.id_objeto == &"":
			continue
			
		if inventario.tiene_amuleto(item.id_objeto) == true:
			continue
			
		if item.requiere_mejora_arma != &"" and etiquetas_armas.has(item.requiere_mejora_arma) == false:
			continue

		var clave: String = "amuleto_nuevo_" + str(item.id_objeto)
		if usados.has(clave) == true:
			continue
		resultado.append(_crear_opcion_amuleto(item, 0, true, clave))

	return resultado

func _obtener_candidatos_nueva_arma(usados: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	
	# Si no hay huevo en el inventario devovlemos un resultado vacio
	if inventario.tiene_hueco_arma() == false:
		return resultado

	for arma_data in armas_del_nivel:
		if arma_data == null or arma_data.id_arma == &"":
			continue
			
		if inventario.tiene_arma(arma_data.id_arma) == true:
			continue

		var clave: String = "arma_nueva_" + str(arma_data.id_arma)
		if usados.has(clave) == true:
			continue
			
		resultado.append(_crear_opcion_nueva_arma(arma_data, clave))

	return resultado

# Comprueba si necesita curación al superar el umbral
func _necesita_curacion() -> bool:
	if stats == null:
		return false
		
	var vida_actual: float = float(stats.get("vida_actual"))
	var vida_maxima: float = float(stats.get("vida_maxima"))
	
	if vida_maxima <= 0.0:
		return false
		
	return (vida_actual / vida_maxima) < umbral_curacion

# Prepara los parametros de la carta al crear una nueva arma
func _crear_opcion_nueva_arma(datos_arma: WeaponData, clave: String) -> Dictionary:
	return {
		"clave": clave,
		"tipo": TIPO_ARMA_NUEVA,
		"arma_data": datos_arma,
		"etiqueta": "ARMA NUEVA",
		"color_acento": COLOR_ARMA,
		"icono": _leer_icono_arma(datos_arma),
		"titulo": _leer_nombre_arma(datos_arma),
		"nivel_texto": "NV. 1 / " + str(datos_arma.nivel_maximo),
		"efecto": "Añade esta arma a tu equipo",
		"descripcion": _leer_descripcion_arma(datos_arma)
	}

# Prepara los parametros de la carta al mejorar un  arma
func _crear_opcion_mejora_arma(arma: BaseWeapon, tipo_mejora: StringName, clave: String) -> Dictionary:
	var nivel_sig: int = arma.nivel_actual + 1
	return {
		"clave": clave,
		"tipo": TIPO_ARMA_MEJORA,
		"id_arma": arma.datos.id_arma,
		"tipo_mejora": tipo_mejora,
		"etiqueta": "MEJORA DE ARMA",
		"color_acento": COLOR_ARMA,
		"icono": _leer_icono_arma(arma.datos),
		"titulo": _leer_nombre_arma(arma.datos),
		"nivel_texto": "NV. " + str(arma.nivel_actual) + " → " + str(nivel_sig),
		"efecto": _texto_mejora_arma(tipo_mejora),
		"descripcion": _leer_descripcion_arma(arma.datos)
	}

# Prepara los parametros de la carta al crear un nuevo amuleto o al mejorarlo
func _crear_opcion_amuleto(item: ItemData, nivel_actual: int, es_nuevo: bool, clave: String) -> Dictionary:
	var etiqueta: String = "AMULETO"
	var nivel_texto: String = "NV. " + str(nivel_actual) + " → " + str(nivel_actual + 1)
	if es_nuevo == true:
		etiqueta = "AMULETO NUEVO"
		nivel_texto = "NV. 1 / " + str(item.nivel_maximo)

	var icono: Texture2D = null
	if "icono" in item:
		icono = item.get("icono") as Texture2D

	var tipo_op: StringName = TIPO_AMULETO_MEJORA
	if es_nuevo == true:
		tipo_op = TIPO_AMULETO_NUEVO

	return {
		"clave": clave,
		"tipo": tipo_op,
		"item_data": item,
		"etiqueta": etiqueta,
		"color_acento": COLOR_AMULETO,
		"icono": icono,
		"titulo": item.nombre,
		"nivel_texto": nivel_texto,
		"efecto": _texto_mejora_amuleto(item),
		"descripcion": item.descripcion
	}
# Prepara los parametros de la carta al crear la carta de la curación
func _crear_opcion_curacion() -> Dictionary:
	var vida_maxima: float = 100.0
	if stats != null:
		vida_maxima = float(stats.get("vida_maxima"))
	var cantidad: float = maxf(1.0, vida_maxima * porcentaje_curacion)

	return {
		"clave": "curacion_fija",
		"tipo": TIPO_CURACION,
		"cantidad_cura": cantidad,
		"etiqueta": "CURACIÓN",
		"color_acento": COLOR_CURACION,
		"icono": null,
		"titulo": "Tomar aire",
		"nivel_texto": "",
		"efecto": "Recupera " + str(roundi(cantidad)) + " de vida (" + str(roundi(porcentaje_curacion * 100.0)) + "%)",
		"descripcion": "Un segundo para recomponerse y seguir adelante."
	}

# Se ejecuta cuando se emite la señal de opcion_elegida
func _on_opcion_elegida(opcion: Dictionary) -> void:
	if run_state_manager != null and run_state_manager.estado_actual != RunStateManager.Estado.LEVEL_UP:
		return

	if stats != null and "esta_muerto" in stats and bool(stats.get("esta_muerto")) == true:
		cancelar_por_fin_de_run()
		return
	
	
	var tipo: StringName = opcion.get("tipo", &"") as StringName

	# Vemos que se ha elejido
	match tipo:
		TIPO_ARMA_NUEVA:
			var datos_arma: WeaponData = opcion.get("arma_data", null) as WeaponData
			inventario.equipar_arma(datos_arma)
			
		TIPO_ARMA_MEJORA:
			var id_arma: StringName = opcion.get("id_arma", &"") as StringName
			var tipo_mejora: StringName = opcion.get("tipo_mejora", &"") as StringName
			
			inventario.mejorar_arma(id_arma, tipo_mejora)
		TIPO_AMULETO_NUEVO, TIPO_AMULETO_MEJORA:
			var item: ItemData = opcion.get("item_data", null) as ItemData
			inventario.equipar_o_mejorar_amuleto(item)
			
		TIPO_CURACION:
			if stats != null and stats.has_method("curar"):
				stats.curar(float(opcion.get("cantidad_cura", 0.0)))

	menu.cerrar() # Cerramos el menu
	_procesar_siguiente_nivel() # Por si quedase algun nivel mas en la cola

# Traduce la clave interna de la mejora para el texto de especificacion al jugador
func _texto_mejora_arma(tipo_mejora: StringName) -> String:
	match tipo_mejora:
		&"danio":
			return "+3 de daño"
			
		&"cooldown":
			return "-12% tiempo de recarga"
			
		&"velocidad_proyectil":
			return "+15% vel. de proyectil"
			
		&"cantidad":
			return "+1 proyectil"
			
		&"area":
			return "+25% área"
			
		&"perforacion":
			return "+1 perforación"
			
		&"duracion":
			return "+0.5 s de duración"
			
	return "Mejora: " + str(tipo_mejora)

# Lo mismo pero con los amuletos
func _texto_mejora_amuleto(item: ItemData) -> String:
	var v: float = item.valor_por_nivel
	
	match item.tipo_stat:
		ItemData.TipoStat.VELOCIDAD_MOVIMIENTO:
			return "+" + str(roundi(v * 100.0)) + "% velocidad"
			
		ItemData.TipoStat.REGENERACION_HP:
			return "+" + str(snappedf(v, 0.01)) + " vida/s"
			
		ItemData.TipoStat.REDUCCION_COOLDOWN:
			return "-" + str(roundi(v * 100.0)) + "% recarga global"
			
		ItemData.TipoStat.RANGO_RECOGIDA:
			return "+" + str(roundi(v * 100.0)) + "% rango de recogida"
			
		ItemData.TipoStat.VIDA_MAXIMA:
			return "+" + str(roundi(v)) + " vida máxima"
			
		ItemData.TipoStat.DANIO_GLOBAL:
			return "+" + str(roundi(v * 100.0)) + "% daño global"
			
		ItemData.TipoStat.AREA_GLOBAL:
			return "+" + str(roundi(v * 100.0)) + "% área global"
			
		ItemData.TipoStat.VELOCIDAD_PROYECTIL_GLOBAL:
			return "+" + str(roundi(v * 100.0)) + "% vel. proyectil"
			
		ItemData.TipoStat.CANTIDAD_GLOBAL:
			return "+" + str(roundi(v)) + " proyectil global"
			
		ItemData.TipoStat.DURACION_GLOBAL:
			return "+" + str(snappedf(v, 0.01)) + " s duración global"
			
	return "Mejora de amuleto"

# Para leer el nombre del arma
func _leer_nombre_arma(datos_arma: WeaponData) -> String:
	if "nombre" in datos_arma and str(datos_arma.get("nombre")).is_empty() == false:
		return str(datos_arma.get("nombre"))
		
	if "nombre_arma" in datos_arma and str(datos_arma.get("nombre_arma")).is_empty() == false:
		return str(datos_arma.get("nombre_arma"))
		
	return str(datos_arma.id_arma).replace("_", " ").capitalize()

# Para leer la descripcion de un arma
func _leer_descripcion_arma(datos_arma: WeaponData) -> String:
	if "descripcion" in datos_arma:
		return str(datos_arma.get("descripcion"))
		
	return ""

# Para leer el icono de un arma
func _leer_icono_arma(datos_arma: WeaponData) -> Texture2D:
	if "icono" in datos_arma:
		return datos_arma.get("icono") as Texture2D
		
	return null
