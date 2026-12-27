class_name HUD
extends CanvasLayer

const COLOR_RELOJ_FINAL: Color = Color("c26a6a") # Color rojo para cuando el reloj llegue a 0 y empiece a parpadear

# Referencias a otros nodos
@export_group("Referencias")
@export var run_state_manager: RunStateManager # Para consultar los estados finales de la partida
@export var experience_manager: Node # Para saber cuando sube de nivel
@export var inventory_manager: InventoryManager # Para consultar el inventario actual
@export var player_stats: Node # Para obtener los valores de vida actual y maxima
@export var critical_health_fx: CriticalHealthFX # Para pasarle los valores de vida de player_stats

# Referencias a los nodos de la barra de autoestima
@export_group("Nodos Autoestima")
@export var solapa_nivel: Control
@export var nivel_label: Label # Para ir estableciendo el nivel  
@export var relleno_exp: ColorRect # Para ir coloreando mas o menos
@export var ancho_max_exp: float = 800.0 # Para saber cua es el tope hasta donde dibujar

# Referencias a los nodos del inventario
@export_group("Nodos Inventario")
@export var malla_equipo: Control
@export var slots_armas: Array[EquipmentSlot] = [] # Para las dos armas que podemos tener
@export var slots_amuletos: Array[EquipmentSlot] = [] # Para los 4 amuletos que podemos tener

# Referencias a los nodos del reloj dentro de la secuencia final
@export_group("Nodos Reloj y Secuencia Final")
@export var ancla_reloj: Control # El nodo donde se encuentra el reloj durante la partida
@export var reloj_widget: Control  
@export var celo_fondo: Polygon2D
@export var tiempo_label: Label
@export var overlay_final: ColorRect # EL colorect oscuro para el fade en la secuencia final
@export var tick_reloj_player: AudioStreamPlayer # Para el audio del tick del reloj
@export var despertador_player: AudioStreamPlayer # Para el audio de la alarma del reloj

# Para guardar variables de colores que pusimos a mano en el editor
var _modulate_malla_base: Color = Color.WHITE
var _color_texto_reloj_base: Color = Color.WHITE
var _color_celo_base: Color = Color.WHITE

# Variables privadas de la clase
var _ratio_exp: float = 0.0 # EL valor acutal de experiencia de 0 a 1
var _ultimo_nivel_mostrado: int = -1 # El nivel del jugador que se muestra en el hud
var _reloj_en_cero: bool = false # # Para almacenar cuando el relon llegue a 00:00

# Para las distintas animaciones
var _tween_exp: Tween = null
var _tween_nivel: Tween = null # 
var _tween_malla: Tween = null # Animacion visual a la malla del inventario

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	# La opacidad de la malla
	if malla_equipo != null:
		_modulate_malla_base = malla_equipo.modulate
	
	# El color de la fuente del tiempo inicial	
	if tiempo_label != null:
		_color_texto_reloj_base = tiempo_label.get_theme_color(&"font_color")
	
	# El color del celo del reloj	
	if celo_fondo != null:
		_color_celo_base = celo_fondo.color
	
	# Establecemos el centro de la barra de nivel
	if solapa_nivel != null:
		solapa_nivel.pivot_offset = solapa_nivel.size * 0.5
		
	# Para enganchar todos los eventos
	_conectar_senales()

	# Para llamar al configurar de critical_health_fx e inicializarlo
	if critical_health_fx == null:
		critical_health_fx = get_node_or_null("CriticalHealthFX") as CriticalHealthFX
	if critical_health_fx != null:
		critical_health_fx.configurar(run_state_manager, player_stats)

	call_deferred("_sincronizar_estado_inicial")

# Para cuando el jugador vuelva al menu principal, cierre o reinicie
func _exit_tree() -> void:
	_desconectar_senales()
	if tick_reloj_player != null:
		tick_reloj_player.stop() 
	if despertador_player != null:
		despertador_player.stop()

# Conecta todas las señales de run_state_manager, experience_manager y inventory_manager
func _conectar_senales() -> void:
	if run_state_manager != null:
		if not run_state_manager.tiempo_actualizado.is_connected(_on_tiempo_actualizado):
			run_state_manager.tiempo_actualizado.connect(_on_tiempo_actualizado)
		if not run_state_manager.tiempo_agotado.is_connected(_on_tiempo_agotado):
			run_state_manager.tiempo_agotado.connect(_on_tiempo_agotado)
		if not run_state_manager.estado_cambiado.is_connected(_on_estado_cambiado):
			run_state_manager.estado_cambiado.connect(_on_estado_cambiado)
		if not run_state_manager.secuencia_final_iniciada.is_connected(_on_secuencia_final_iniciada):
			run_state_manager.secuencia_final_iniciada.connect(_on_secuencia_final_iniciada)
		if not run_state_manager.secuencia_victoria_iniciada.is_connected(_on_secuencia_victoria_iniciada):
			run_state_manager.secuencia_victoria_iniciada.connect(_on_secuencia_victoria_iniciada)

	if experience_manager != null and experience_manager.has_signal("exp_cambiada"):
		if not experience_manager.exp_cambiada.is_connected(_on_exp_cambiada):
			experience_manager.exp_cambiada.connect(_on_exp_cambiada)

	if inventory_manager != null and inventory_manager.has_signal("inventario_cambiado"):
		if not inventory_manager.inventario_cambiado.is_connected(_on_inventario_cambiado):
			inventory_manager.inventario_cambiado.connect(_on_inventario_cambiado)

# Desconeta todas las señales de run_state_manager, experience_manager y inventory_manager
func _desconectar_senales() -> void:
	if run_state_manager != null and is_instance_valid(run_state_manager):
		if run_state_manager.tiempo_actualizado.is_connected(_on_tiempo_actualizado):
			run_state_manager.tiempo_actualizado.disconnect(_on_tiempo_actualizado)
		if run_state_manager.tiempo_agotado.is_connected(_on_tiempo_agotado):
			run_state_manager.tiempo_agotado.disconnect(_on_tiempo_agotado)
		if run_state_manager.estado_cambiado.is_connected(_on_estado_cambiado):
			run_state_manager.estado_cambiado.disconnect(_on_estado_cambiado)
		if run_state_manager.secuencia_final_iniciada.is_connected(_on_secuencia_final_iniciada):
			run_state_manager.secuencia_final_iniciada.disconnect(_on_secuencia_final_iniciada)
		if run_state_manager.secuencia_victoria_iniciada.is_connected(_on_secuencia_victoria_iniciada):
			run_state_manager.secuencia_victoria_iniciada.disconnect(_on_secuencia_victoria_iniciada)

	if experience_manager != null and is_instance_valid(experience_manager) and experience_manager.has_signal("exp_cambiada"):
		if experience_manager.exp_cambiada.is_connected(_on_exp_cambiada):
			experience_manager.exp_cambiada.disconnect(_on_exp_cambiada)

	if inventory_manager != null and is_instance_valid(inventory_manager) and inventory_manager.has_signal("inventario_cambiado"):
		if inventory_manager.inventario_cambiado.is_connected(_on_inventario_cambiado):
			inventory_manager.inventario_cambiado.disconnect(_on_inventario_cambiado)



# --- Para la sincronización incicial, se llama al final de  _ready ---

# Se encarga de inicializar los valores del HUD nada más arrancar
func _sincronizar_estado_inicial() -> void:
	await get_tree().process_frame
	
	# Si el gestor de experiencia se carga bien llamamos a _actualizar_exp para pintar la barra y el texto
	if experience_manager != null and "exp_actual" in experience_manager and "exp_requerida" in experience_manager and "nivel" in experience_manager:
		_actualizar_exp(experience_manager.exp_actual, experience_manager.exp_requerida, experience_manager.nivel)
	
	# Carga los 6 slots de armas
	_refrescar_inventario(false)
	
	# SI el gestor de estado se carga bien:
	if run_state_manager != null:
		# Escribe el tiempo inicial en el reloj
		_actualizar_texto_reloj(run_state_manager.tiempo_restante)
		# Por si acaso se empezase ya con el reloj gastado
		if run_state_manager.tiempo_finalizado:
			_aplicar_estilo_reloj_final()
			
	# Ponemos el reloj en su posicion de ancla (debajo de l abarra de autoestima)
	_recolocar_reloj()
	
# ---------------------------------------------------------------------

# --- Para la gestion de la Autoestima (experiencia) y el nivel ---

# Cada vez que el jugador recoge una bola de experiencia, actualizamos nuestros valores internos de experiencia y nivel
func _on_exp_cambiada(exp_actual: int, exp_requerida: int, nivel: int) -> void:
	_actualizar_exp(exp_actual, exp_requerida, nivel)

# Calcula el porcentaje actual de exp, actualiza el numero del nivel y decide la animación de la barra
func _actualizar_exp(exp_actual: int, exp_requerida: int, nivel: int) -> void:
	var es_primera_vez: bool = _ultimo_nivel_mostrado < 0
	var nuevo_ratio: float = clampf(float(exp_actual) / maxi(1, exp_requerida), 0.0, 1.0)
	var subio_nivel: bool = (not es_primera_vez) and (nivel > _ultimo_nivel_mostrado)

	_ultimo_nivel_mostrado = maxi(1, nivel)
	if nivel_label != null:
		nivel_label.text = "NV. %02d" % _ultimo_nivel_mostrado

	if _tween_exp != null:
		_tween_exp.kill()

	if es_primera_vez or subio_nivel or nuevo_ratio <= _ratio_exp:
		_set_ratio_exp(nuevo_ratio)
		if subio_nivel:
			_pulsar_solapa_nivel()
		return

	_tween_exp = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_exp.tween_method(_set_ratio_exp, _ratio_exp, nuevo_ratio, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# Funcion auxiliar para establecer el tamaño que hay que pintar a partir del porcentaje
func _set_ratio_exp(ratio: float) -> void:
	_ratio_exp = clampf(ratio, 0.0, 1.0)
	if relleno_exp != null:
		relleno_exp.size.x = ancho_max_exp * _ratio_exp


func _pulsar_solapa_nivel() -> void:
	if solapa_nivel == null:
		return
	if _tween_nivel != null:
		_tween_nivel.kill()

	solapa_nivel.scale = Vector2(1.12, 1.12)
	_tween_nivel = _nuevo_tween()
	_tween_nivel.tween_property(solapa_nivel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

# -----------------------------------------------------------------


# --- Para a gestion de el inventario con 2 armas y 4 amuletos y la animación de la malla ---

# Se ejecuta cada vez que se detecta que el inventario ha sido modificado
func _on_inventario_cambiado() -> void:
	_refrescar_inventario(true)

# Obtiene los 2 slots de armas y los 4 de amuletos para mantener la interfaz sincronizada con el inventario
func _refrescar_inventario(animar_cambios: bool) -> void:
	if inventory_manager == null:
		return

	var hubo_cambio: bool = false

	# Obtenemos las armas del inventario, y animamos si hubiese cambios
	var armas: Array = inventory_manager.get_lista_armas()
	for i in slots_armas.size():
		if i < armas.size():
			hubo_cambio = slots_armas[i].configurar_arma(armas[i] as Node, animar_cambios) or hubo_cambio
		else:
			slots_armas[i].configurar_vacio(true)

	# Obtenemos los amuletos y animamos si hubiese cambios
	var amuletos: Array = inventory_manager.get_lista_amuletos()
	for i in slots_amuletos.size():
		if i < amuletos.size():
			var entrada: Dictionary = amuletos[i] as Dictionary
			hubo_cambio = slots_amuletos[i].configurar_amuleto(entrada.get("datos") as Resource, int(entrada.get("nivel", 1)), animar_cambios) or hubo_cambio
		else:
			slots_amuletos[i].configurar_vacio(false)

	# Para ir animando la malla que esta detras de los slots
	if animar_cambios and hubo_cambio:
		_pulsar_malla_equipo()

# Para animar la malla
func _pulsar_malla_equipo() -> void:
	if malla_equipo == null:
		return
	# Limpiamos el tween si se estuviese ejecutando de antes para no solapar animaciones
	if _tween_malla != null:
		_tween_malla.kill()

	malla_equipo.modulate = Color(1.35, 1.25, 1.50, _modulate_malla_base.a)
	_tween_malla = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_malla.tween_property(malla_equipo, "modulate", _modulate_malla_base, 0.24).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

# -------------------------------------------------------------------------------------------

	
	
	
