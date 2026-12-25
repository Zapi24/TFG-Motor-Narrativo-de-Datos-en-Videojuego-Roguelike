# Hace de arbitro entre los distintos estado de partida, gestiona las pausas, el reloj de los niveles y las canciones de fondo
class_name RunStateManager
extends Node

# Los distintos estados que podemos tener en el nivel
enum Estado{
	JUGANDO, # Estamos en la pantalala del gameplay
	LEVEL_UP, # Estamos en la pantalla de subida de nivel
	PAUSA, # Estamos en la pantalla de pausa
	DERROTA, # Estamos en la pantalla de derrota
	VICTORIA, # Estamos en la pantalla de victoria
}

# El script tiene que avisar cuando:
signal estado_cambiado(estado_antiguo: Estado, estado_nuevo: Estado)
signal tiempo_actualizado(tiempo_restante: float) # Se ejecuta cada segundo para que el hud se vaya actualizando
signal tiempo_agotado()
signal secuencia_victoria_iniciada() # Se inicia la secuencia que da pie a la victoria

# Referencias externas a otras clases (nodos)
@export_group("Referencias")
@export var player_stats: Node
@export var experience_manager: Node
@export var level_up_manager: LevelUpManager

@export_group("Reloj")
@export var duracion_partida: float = 600.0 # La partida durará 10 minutos (600 segundos)

# Variables para gestionar el estado interno (publicas)
var estado_actual: Estado = Estado.JUGANDO
var tiempo_restante: float = 0.0 # Calcula la cuenta atrás del HUD (10:00 -> 00:00) solo baja mientras el estado sea JUGANDO
var tiempo_supervivencia: float = 0.0 # Es el tiempo real que lleva jugando (puede ser mayor a 10 minutos)
var tiempo_finalizado: bool = false # Para avisar que hemos pasado los 10 minutos
var secuencia_victoria_en_curso: bool = false # Es un estado puente entre el juego y la Victoria donde se realiza una animación

# Variables propias de este script (privadas)
var _ultimo_segundo_emitido: int = -1 # Hace referencia al ultimo segundo que se ha emitido al hud (se emite un por segundo, no 60 por cada frame)
var _cambiando_escena: bool = false # Para gestionar cuando se esta cambiando de pantalla


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Definimos que este nodo NO SE PUEDE CONGELAR NUNCA (es el arbitro que controla las pausas xd no se puede pausar)
	process_mode = Node.PROCESS_MODE_ALWAYS 
	get_tree().paused = false

	# Definimos el tiempo real de la partida a partir de duracion_partida definido en el inspector
	if duracion_partida > 0.0: 
		tiempo_restante = duracion_partida
	else:
		tiempo_restante = 0.0
		
	_ultimo_segundo_emitido = ceili(tiempo_restante) #ceili redondea hacia arriba
	tiempo_actualizado.emit(tiempo_restante) # Emitimos la señal al arrancar (el HUD mostrará 10:00)

	if player_stats != null and player_stats.has_signal("ha_muerto"):
		player_stats.ha_muerto.connect(_on_jugador_muerto) # Conectamos con la función _on_jugador_muerto pa saber cuando se muere
	


# CUIDADO: Como el nodo está en PROCESS_MODE_ALWAYS, _process corre incluso en pausa.
# Se encarga de gestionar los tiempos del reloj
func _process(delta: float) -> void: 
	# No contamos el tiempo si no estamos jugando
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso or _cambiando_escena:
		return 
		
	# Hay instantes en los que delta al minimizar o mover la ventana el SO nos da un valor mayor, lo acotamos nosotros
	var dt: float = delta
	if dt > 0.1:
		dt = 0.1
		
	tiempo_supervivencia = tiempo_supervivencia + dt
	
	# No hace falta actualizar nada más si hemos superado los 10 minutos
	if tiempo_finalizado:
		return 
		
	tiempo_restante = tiempo_restante - dt
	if tiempo_restante < 0.0:
		tiempo_restante = 0.0
		
	# Avisamos al HUD cuando cambia el segundo entero (no lo avisamos en cada frame)
	var segundo_actual: int = ceili(tiempo_restante)
	if segundo_actual != _ultimo_segundo_emitido: # Cuando baje uno segundo_actual serán distintos
		_ultimo_segundo_emitido = segundo_actual
		tiempo_actualizado.emit(tiempo_restante)
	
	# Se ejecuta una vez cuando el tiempo llega a 0
	if tiempo_restante <= 0.0:
		tiempo_finalizado = true
		tiempo_actualizado.emit(0.0)
		_on_tiempo_agotado()


# Función privada que se llama desde _process cuando la cuenta atras llegue a 00:00
func _on_tiempo_agotado() -> void:
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso:
		return
		
	tiempo_agotado.emit() # Avisamos que nos hemos quedado sin tiempo
	
	# TODO: AQUI ACELERAREMOS LA MUSICA AL SALIR EL BOSS, ADEMAS DE EMITIR UN SONIDO DE ALERTA AVISANDO

# Función privada que comprueba si el jugador murió en el mismo frame antes de que nos llegue la señal ha_muerto
func _jugador_esta_muerto() -> bool:
	if player_stats != null and "esta_muerto" in player_stats:
		return player_stats.get("esta_muerto")
		
	return false

# Función auxiliar para cambiar de un estado antiguo a uno nuevo 
func _cambiar_estado(nuevo_estado: Estado, pausar_arbol: bool) -> void:
	var anterior: Estado = estado_actual
	estado_actual = nuevo_estado # Reestablecemos al variable de estado_actual con el nuevo
	get_tree().paused = pausar_arbol # Pausamos o despausamos el arbol según fuese necesario
	estado_cambiado.emit(anterior, nuevo_estado)

# --- Definimos las funciones para las transiciones entre estados de LEVEL_UP y JUGANDO ---

# Se llama desde LevelUpManager cuando el jugador sube de nivel, devuelve true si tiene permiso para abrir el menú y false si debe ignorarl
func solicitar_level_up() -> bool:
	if _cambiando_escena or secuencia_victoria_en_curso or _jugador_esta_muerto():
		return false
		
	# Si ya está en LEVEL_UP (hemos recogido un orbe grande y subido de nivel varios niveles), devolvemos true
	if estado_actual == Estado.LEVEL_UP:
		return true 
		
	# Si esamos en PAUSA, DERROTA, o VICTORIA no podemos acceder al menú
	if estado_actual != Estado.JUGANDO:
		return false
		
	_cambiar_estado(Estado.LEVEL_UP, true) # Cambiamos el estado para abrir el menu LEVEL_UP
	# TODO: AQUI CAMBIAREMOS Y ATENUAREMOS LA MUSICA DE FONDO ENTRE PANTALLAS
	return true
	
# Se llama desde LevelUpManager cuando hayamos elejido carta para cerrar el menú
func finalizar_level_up() -> void:
	if estado_actual != Estado.LEVEL_UP:
		return
		
	if _jugador_esta_muerto() or secuencia_victoria_en_curso:
		return
		
	_cambiar_estado(Estado.JUGANDO, false) # Volvemos a la pantalla de jugando
	
	# TODO: AQUI CAMBIAREMOS Y ATENUAREMOS LA MUSICA DE FONDO ENTRE PANTALLAS

# Función que pide para abrir el menú de pausa mientras estamos jugando
func pausar() -> bool:
	if _cambiando_escena or secuencia_victoria_en_curso:
		return false
	if estado_actual != Estado.JUGANDO:
		return false

	_cambiar_estado(Estado.PAUSA, true)
	# TODO: AQUI ATENUAREMOS LA MUSICA DE FONDO
	return true
	
# Función que pide reaunar el juego desde el menú de pausa
func reanudar() -> bool:
	if _cambiando_escena:
		return false
	if estado_actual != Estado.PAUSA:
		return false
		
	_cambiar_estado(Estado.JUGANDO, false)
	# TODO: AQUI ATENUAREMOS LA MUSICA DE FONDO
	return true
	
# FUncion auxiliar para pausar o reanudar según donde estemos
func alternar_pausa() -> void:
	if estado_actual == Estado.JUGANDO:
		pausar()
	elif estado_actual == Estado.PAUSA:
		reanudar()
	
# -----------------------------------------------------------------------------------------

# --- Definimos las funciones para las transiciones entre estados FINALES y JUGANDO ---
# Función que se ejecuta al recibir la señal de player_stats.ha_muerto
func _on_jugador_muerto() -> void:
	if _cambiando_escena or secuencia_victoria_en_curso:
		return
	if estado_actual == Estado.DERROTA or estado_actual == Estado.VICTORIA:
		return
		
	# Si nos morimos en el mismo frame que subimos de nivel, cerramos el menú LEVEL_UP a la fuerza
	if estado_actual == Estado.LEVEL_UP and level_up_manager != null:
		level_up_manager.cancelar_por_fin_de_run()
		
	_cambiar_estado(Estado.DERROTA, true)
	
	# TODO: AQUI CAMBIAREMOS A MUSICA DERROTA
	
# Función que se llama al recoger el objeto de escape, congelando el mundo durante la animación de recogida
func iniciar_secuencia_victoria() -> bool:
	if _cambiando_escena or secuencia_victoria_en_curso:
		return false
	if estado_actual == Estado.DERROTA or estado_actual == Estado.VICTORIA:
		return false
		
	# Lo mismo si recogemos el objeto en el mismo frame que subimos de nivel, cerramos el menú LEVEL_UP
	if estado_actual == Estado.LEVEL_UP and level_up_manager != null:
		level_up_manager.cancelar_por_fin_de_run()
		
	secuencia_victoria_en_curso = true 
	get_tree().paused = true
	
	# TODO: AQUI CAMBIAREMOS A MUSICA VICTORIA
	
	secuencia_victoria_iniciada.emit() # Avisamos para activar la sencuencia de victoria
	return true

# Se llama al finalizar la animación del objeto de escape, y pasamos al estado Victoria
func activar_victoria() -> bool:
	if _cambiando_escena:
		return false
	if estado_actual == Estado.DERROTA or estado_actual == Estado.VICTORIA:
		return false
		
	if estado_actual == Estado.LEVEL_UP and level_up_manager != null:
		level_up_manager.cancelar_por_fin_de_run()
		
	secuencia_victoria_en_curso = false
	_cambiar_estado(Estado.VICTORIA, true)
	
	# TODO: AQUI CAMBIAREMOS A MUSICA VICTORIA
	
	return true
# -------------------------------------------------------------------------------------

# --- Definimos las funciones para las las entradas del teclado (Esc) y atajos temporales (DEPURACION) ---
func _unhandled_input(event: InputEvent) -> void:
	if _cambiando_escena:
		return
		
	# DEPURACION: Atajos temporadles en F1,F2 Y F3 para probar los menús
	if OS.is_debug_build() and event is InputEventKey:
		var ev_tecla: InputEventKey = event as InputEventKey
		if ev_tecla.pressed and not ev_tecla.echo:
			if ev_tecla.keycode == KEY_F1:
				_on_jugador_muerto()
				get_viewport().set_input_as_handled()
				return
			elif ev_tecla.keycode == KEY_F2:
				iniciar_secuencia_victoria()
				get_tree().create_timer(1.5, true).timeout.connect(activar_victoria)
				get_viewport().set_input_as_handled()
				return
			elif ev_tecla.keycode == KEY_F3:
				reiniciar_nivel()
				get_viewport().set_input_as_handled()
				return

	# BORRAR: Comprobación segura por si aún no creaste la acción "pausa" en Project Settings
	if not InputMap.has_action(&"pausa"):
		return

	# event.is_echo() evita que al dejar pulsado Escape entre y salga de pausa en buclee
	if event.is_action_pressed(&"pausa") and not event.is_echo():
		if (estado_actual == Estado.JUGANDO or estado_actual == Estado.PAUSA) and not secuencia_victoria_en_curso:
			alternar_pausa()
			# Marca el Escape como "ya usado" para que ningún nodo inferior vuelva a reaccionar a él
			get_viewport().set_input_as_handled()


# --------------------------------------------------------------------------------------------------------


# --- Definimos las funciones para las salidas y reinicios del nivel ---

# Recarga la escena actual del nivel desde cero sin dejar basura de la partida anterior
# Se ejecuta al pulsar el botón de reiniciar en el menú de pausa o el de reintentar al perder
func reiniciar_nivel() -> void: # DEBUG: la abrimos con F3
	if _cambiando_escena:
		return 
	
	_cambiando_escena = true
	_limpiar_antes_de_salir() # 
	get_tree().reload_current_scene.call_deferred()
	
# Equivalente a reiniciar_nivel pero cuando volvemos al menu principal o nos pasamos el nivel y seguimos con la novela visual
func salir_a_escena(ruta: String) -> bool:
	if _cambiando_escena or ruta.is_empty() or not ResourceLoader.exists(ruta):
		return false

	_cambiando_escena = true
	_limpiar_antes_de_salir()
	get_tree().change_scene_to_file.call_deferred(ruta)
	return true
	
func _limpiar_antes_de_salir() -> void:
	
	# TODO: matar tween de música y parar reproductores A/B
	get_tree().paused = false

# Obtiene los parametros importantes de la partida para ir actualizando el hud
func get_resumen_partida() -> Dictionary:
	var nivel_actual: int = 1
	if experience_manager != null and "nivel" in experience_manager:
		nivel_actual = int(experience_manager.get("nivel"))

	return {
		"estado": estado_actual,
		"tiempo_restante": tiempo_restante,
		"tiempo_supervivencia": tiempo_supervivencia,
		"tiempo_finalizado": tiempo_finalizado,
		"nivel": nivel_actual,
	}
# ----------------------------------------------------------------------
