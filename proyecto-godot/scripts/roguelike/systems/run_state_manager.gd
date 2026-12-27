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
signal secuencia_final_iniciada() # Se inicia la secuencia de los ultimos 3 segundos
signal secuencia_final_terminada() # El reloj ha vuelto al HUD y se reanuda el combate

# Referencias externas a otras clases (nodos)
@export_group("Referencias")
@export var player_stats: Node
@export var experience_manager: Node
@export var level_up_manager: LevelUpManager

@export_group("Reloj")
@export var duracion_partida: float = 600.0 # La partida durará 10 minutos (600 segundos)
@export_range(1.0, 10.0, 0.5) var umbral_secuencia_final: float = 3.0

const BUS_MUSICA: StringName = &"MusicaFondo" # EL nombre del bus de la musica de fondo
const BUS_SFX: StringName = &"EfectosSonido" # El nombre del bus de los efectos de sonido
const VOLUMEN_SILENCIO_DB: float = -45.0  # Decibelios para mutear


@export_group("Audio")
# Las distitnas musicas según el estado
@export var musica_partida: AudioStream 
@export var musica_level_up: AudioStream
@export var sonido_final: AudioStream # Sonido estruendoso al frenar en Derrota/Victoria
@export_range(-30.0, 0.0, 0.5) var atenuacion_secuencia_final_db: float = -10.0 # Para que el despertador corte limpio

@export_range(-40.0, 6.0, 0.5) var volumen_musica_db: float = -6.0
@export_range(-24.0, 0.0, 0.5) var atenuacion_pausa_db: float = -8.0
@export_range(1.0, 2.0, 0.05) var pitch_boss: float = 1.2 # Velocidad cuando sale el boss
@export_range(0.05, 2.0, 0.05) var duracion_fade: float = 0.30
@export_range(0.5, 4.0, 0.1) var duracion_frenado_final: float = 3.0

@export_range(-30.0, 0.0, 0.5) var atenuacion_level_up_db: float = -14.0

# Variables para gestionar el estado interno (publicas)
var estado_actual: Estado = Estado.JUGANDO
var tiempo_restante: float = 0.0 # Calcula la cuenta atrás del HUD (10:00 -> 00:00) solo baja mientras el estado sea JUGANDO
var tiempo_supervivencia: float = 0.0 # Es el tiempo real que lleva jugando (puede ser mayor a 10 minutos)
var tiempo_finalizado: bool = false # Para avisar que hemos pasado los 10 minutos
var secuencia_final_en_curso: bool = false # Congela el gameplay en 00:03 -> 00:00
var secuencia_victoria_en_curso: bool = false # Es un estado puente entre el juego y la Victoria donde se realiza una animación


# Variables propias de este script (privadas)
var _ultimo_segundo_emitido: int = -1 # Hace referencia al ultimo segundo que se ha emitido al hud (se emite un por segundo, no 60 por cada frame)
var _cambiando_escena: bool = false # Para gestionar cuando se esta cambiando de pantalla
# Para la gestión de la música y sonidos
var _reproductor_a: AudioStreamPlayer = null # Dos reproductores uno para la cancion de fondo y otro para la de level up
var _reproductor_b: AudioStreamPlayer = null
var _reproductor_sfx: AudioStreamPlayer = null # Para el sonido estruendoso final
var _tween_musica: Tween = null
var _tween_pitch: Tween = null #

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Definimos que este nodo NO SE PUEDE CONGELAR NUNCA (es el arbitro que controla las pausas xd no se puede pausar)
	process_mode = Node.PROCESS_MODE_ALWAYS 
	get_tree().paused = false
	_preparar_reproductores() # Inicializamos los reproductores de musica

	# Definimos el tiempo real de la partida a partir de duracion_partida definido en el inspector
	if duracion_partida > 0.0: 
		tiempo_restante = duracion_partida
	else:
		tiempo_restante = 0.0
		
	_ultimo_segundo_emitido = ceili(tiempo_restante) #ceili redondea hacia arriba
	tiempo_actualizado.emit(tiempo_restante) # Emitimos la señal al arrancar (el HUD mostrará 10:00)

	if player_stats != null and player_stats.has_signal("ha_muerto"):
		player_stats.ha_muerto.connect(_on_jugador_muerto) # Conectamos con la función _on_jugador_muerto pa saber cuando se muere
	
	# Gestiones para la musica:
	reproducir_musica_partida()

# CUIDADO: Como el nodo está en PROCESS_MODE_ALWAYS, _process corre incluso en pausa.
# Se encarga de gestionar los tiempos del reloj
func _process(delta: float) -> void: 
	# No contamos el tiempo si no estamos jugando
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso or _cambiando_escena or secuencia_final_en_curso:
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
		
	# Cuando nos queden los ultimos 3 segundos cedemos el control a la secuencia final del reloj
	if tiempo_restante <= umbral_secuencia_final:
		_iniciar_secuencia_final()
		return
		
	# Avisamos al HUD cuando cambia el segundo entero (no lo avisamos en cada frame)
	var segundo_actual: int = ceili(tiempo_restante)
	if segundo_actual != _ultimo_segundo_emitido: # Cuando baje uno segundo_actual serán distintos
		_ultimo_segundo_emitido = segundo_actual
		tiempo_actualizado.emit(tiempo_restante)
	

# Función privada que se llama desde _process cuando la cuenta atras llegue a 00:03 para iniciar la secuencia final
func _iniciar_secuencia_final() -> void:
	if secuencia_final_en_curso or tiempo_finalizado or secuencia_victoria_en_curso or _cambiando_escena:
		return
	
	# El estado debe ser el de jugando (por si se encuentra en otro menú)
	if estado_actual != Estado.JUGANDO:
		return
		
	secuencia_final_en_curso = true # Inciamos el bloqueo de la secuencia final
	get_tree().paused = true
	_atenuar_musica_activa(atenuacion_secuencia_final_db)
	secuencia_final_iniciada.emit() # Emitimos la secuencia final 

# Función que llama el HUD cuando el contador llega visualmente a 00:00
func confirmar_tiempo_agotado() -> void:
	if tiempo_finalizado or _cambiando_escena or secuencia_victoria_en_curso:
		return
		
	if estado_actual == Estado.DERROTA or estado_actual == Estado.VICTORIA:
		return
		
	tiempo_restante = 0.0
	tiempo_finalizado = true
	_ultimo_segundo_emitido = 0
	
	tiempo_actualizado.emit(0.0)
	tiempo_agotado.emit()
	
	acelerar_musica_boss()
	

# Función que llama el hud cuando el reloj vuelve visualmente al hud
func finalizar_secuencia_final() -> void:
	if not secuencia_final_en_curso:
		return
		
	if _cambiando_escena or secuencia_victoria_en_curso or estado_actual != Estado.JUGANDO:
		secuencia_final_en_curso = false
		return

	if not tiempo_finalizado:
		confirmar_tiempo_agotado()

	# Volvemos a los valores iniciales
	secuencia_final_en_curso = false
	get_tree().paused = false
	_atenuar_musica_activa(0.0)
	secuencia_final_terminada.emit()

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
	if _cambiando_escena or secuencia_victoria_en_curso or _jugador_esta_muerto() or secuencia_final_en_curso:
		return false
		
	# Si ya está en LEVEL_UP (hemos recogido un orbe grande y subido de nivel varios niveles), devolvemos true
	if estado_actual == Estado.LEVEL_UP:
		return true 
		
	# Si esamos en PAUSA, DERROTA, o VICTORIA no podemos acceder al menú
	if estado_actual != Estado.JUGANDO:
		return false
		
	_cambiar_estado(Estado.LEVEL_UP, true) # Cambiamos el estado para abrir el menu LEVEL_UP
	
	# Gestiones para la musica:
	_superponer_musica_level_up(true)
	
	return true
	
# Se llama desde LevelUpManager cuando hayamos elejido carta para cerrar el menú
func finalizar_level_up() -> void:
	if estado_actual != Estado.LEVEL_UP:
		return
		
	if _jugador_esta_muerto() or secuencia_victoria_en_curso or secuencia_final_en_curso:
		return
		
	_cambiar_estado(Estado.JUGANDO, false) # Volvemos a la pantalla de jugando
	
	# Gestiones para la musica:
	_superponer_musica_level_up(false)

# Función que pide para abrir el menú de pausa mientras estamos jugando
func pausar() -> bool:
	if _cambiando_escena or secuencia_victoria_en_curso or secuencia_final_en_curso:
		return false
	if estado_actual != Estado.JUGANDO:
		return false

	_cambiar_estado(Estado.PAUSA, true)
	
	# Gestiones para la musica:
	_atenuar_musica_activa(atenuacion_pausa_db)
	
	return true
	
# Función que pide reaunar el juego desde el menú de pausa
func reanudar() -> bool:
	if _cambiando_escena:
		return false
	if estado_actual != Estado.PAUSA:
		return false
		
	_cambiar_estado(Estado.JUGANDO, false)
	
	# Gestiones para la musica:
	_atenuar_musica_activa(0.0)
	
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
	
	# Gestiones para la musica
	frenar_musica_con_golpe()
	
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
	
	# Gestiones para la musica
	frenar_musica_con_golpe()
	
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
		if (estado_actual == Estado.JUGANDO or estado_actual == Estado.PAUSA) and not secuencia_victoria_en_curso and not secuencia_final_en_curso:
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
	
	_matar_tween_musica()
	_matar_tween_pitch()
	
	# Cerramos cada reproductor
	if _reproductor_a != null: 
		_reproductor_a.stream_paused = false
		_reproductor_a.stop()
		
	if _reproductor_b != null: 
		_reproductor_b.stream_paused = false
		_reproductor_b.stop()
	
	if _reproductor_sfx != null: 
		_reproductor_sfx.stream_paused = false
		_reproductor_sfx.stop()
		
	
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

# --- Definimos las funciones para la gestión de musica de fondo y efecto de sonido ---

# Función para inicializar los reproductores
func _preparar_reproductores() -> void:
	_reproductor_a = _crear_reproductor("MusicaPlayerA", BUS_MUSICA)
	_reproductor_b = _crear_reproductor("MusicaPlayerB", BUS_MUSICA)
	_reproductor_sfx = _crear_reproductor("SfxFinalPlayer", BUS_SFX)
	
func _crear_reproductor(nombre: String, bus: StringName) -> AudioStreamPlayer:
	var rep: AudioStreamPlayer = AudioStreamPlayer.new()
	
	rep.name = nombre
	rep.process_mode = Node.PROCESS_MODE_ALWAYS
	rep.bus = bus
	rep.volume_db = VOLUMEN_SILENCIO_DB 
	
	add_child(rep)
	return rep

# Para arrancar o reanudar la cancion de fondo en el juego principal
func reproducir_musica_partida() -> void:
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso or secuencia_final_en_curso:
		return
	if musica_partida == null or _reproductor_a == null:
		return

	var pitch_objetivo: float = 1.0
	
	# Le cambiamos el pitch (aceleramos la cancion) si el boss ha sido spawneado a los 10.00 minutos
	if tiempo_finalizado:
		pitch_objetivo = pitch_boss

	_reproductor_a.stream = musica_partida
	_reproductor_a.volume_db = volumen_musica_db
	_reproductor_a.pitch_scale = pitch_objetivo
	_reproductor_a.play()

# Se llama desde _on_tiempo_agotado(), no cambia de cancion solo la acelera con el pitch subido
func acelerar_musica_boss() -> void:
	if _reproductor_a == null or _reproductor_a.stream != musica_partida:
		return
		
	_matar_tween_pitch() # Matamos si hubiese algun tween estorbando
	_tween_pitch = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) 
	_tween_pitch.tween_property(_reproductor_a, "pitch_scale", pitch_boss, duracion_fade * 2.0)

# Se llama al morir o al ganar, coge la musica que este sonando, le baja el pitch y el sonido progresivamente hasta el silencio
func frenar_musica_con_golpe() -> void:
	_matar_tween_musica() # Matamos si hubiese algun tween estorbando
	_matar_tween_pitch()

	if _reproductor_b != null:
		_reproductor_b.stream_paused = false
		_reproductor_b.stop()

	if _reproductor_a == null or not _reproductor_a.playing:
		_reproducir_sonido_final()
		return

	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_tween_musica.tween_property(_reproductor_a, "pitch_scale", 0.1, duracion_frenado_final)
	_tween_musica.tween_property(_reproductor_a, "volume_db", VOLUMEN_SILENCIO_DB, duracion_frenado_final)
	_tween_musica.chain().tween_callback(func():
		_reproductor_a.stop()
		_reproductor_a.pitch_scale = 1.0
		_reproducir_sonido_final() # Al final de la animación suena un sonido final
	)

# Para reproducir el sonido final
func _reproducir_sonido_final() -> void:
	if sonido_final == null or _reproductor_sfx == null:
		return
		
	_reproductor_sfx.volume_db = 0.0
	_reproductor_sfx.stream = sonido_final
	_reproductor_sfx.play()

# Sube o baja el volumen según el parámetro, se usa en pausar() o en reanudar() para subir o bajar el volumen
func _atenuar_musica_activa(offset_db: float) -> void:
	if _reproductor_b != null and _reproductor_b.playing:
		_reproductor_b.stop()
	
	if _reproductor_a == null:
		return
		
	_matar_tween_musica() # Matamos si hubiese algun tween estorbando
	
	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_musica.tween_property(_reproductor_a, "volume_db", volumen_musica_db + offset_db, duracion_fade)

# Para mantener la musica de la partida sonando debajo de la musica del level up menu
func _superponer_musica_level_up(activar: bool) -> void:
	_matar_tween_musica()

	if _reproductor_a == null or _reproductor_b == null:
		return
	if activar and not _reproductor_a.playing and musica_level_up == null:
		return
	if not activar and not _reproductor_a.playing and not _reproductor_b.playing:
		return

	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)

	if activar:
		# Bajamos la cancion principal pero no la pausamos, la ponemos en el reproductor a
		if _reproductor_a.playing:
			_tween_musica.tween_property(_reproductor_a, "volume_db", volumen_musica_db + atenuacion_level_up_db, duracion_fade)

		# Arrancamos la del level uo menu en el reproductor B
		if musica_level_up != null:
			_reproductor_b.stream = musica_level_up
			_reproductor_b.volume_db = VOLUMEN_SILENCIO_DB
			_reproductor_b.pitch_scale = 1.0
			_reproductor_b.play()
			_tween_musica.tween_property(_reproductor_b, "volume_db", volumen_musica_db, duracion_fade)
	else:
		# Devuelve la canción principal a su volumen normal
		if _reproductor_a.playing:
			_tween_musica.tween_property(_reproductor_a, "volume_db", volumen_musica_db, duracion_fade)

		# Baja y detiene la de level up
		if _reproductor_b.playing:
			_tween_musica.tween_property(_reproductor_b, "volume_db", VOLUMEN_SILENCIO_DB, duracion_fade)
			_tween_musica.chain().tween_callback(func():
				if estado_actual != Estado.LEVEL_UP and is_instance_valid(_reproductor_b):
					_reproductor_b.stop()
			)

# Cancela cualquier animación de volumen o pitch que estuviera a medias
func _matar_tween_musica() -> void:
	if _tween_musica != null and _tween_musica.is_running():
		_tween_musica.kill()
		
	_tween_musica = null
	
func _matar_tween_pitch() -> void:
	if _tween_pitch != null and _tween_pitch.is_running():
		_tween_pitch.kill()
	_tween_pitch = null
# -------------------------------------------------------------------------------------
