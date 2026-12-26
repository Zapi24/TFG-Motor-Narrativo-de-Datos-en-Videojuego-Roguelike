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

const BUS_MUSICA: StringName = &"MusicaFondo" # EL nombre del bus de la musica de fondo
const BUS_SFX: StringName = &"EfectosSonido" # El nombre del bus de los efectos de sonido
const VOLUMEN_SILENCIO_DB: float = -45.0  # Decibelios para mutear


@export_group("Audio")
# Las distitnas musicas según el estado
@export var musica_partida: AudioStream 
@export var musica_level_up: AudioStream
@export var sonido_final: AudioStream # Sonido estruendoso al frenar en Derrota/Victoria

@export_range(-40.0, 6.0, 0.5) var volumen_musica_db: float = -6.0
@export_range(-24.0, 0.0, 0.5) var atenuacion_pausa_db: float = -8.0
@export_range(1.0, 2.0, 0.05) var pitch_boss: float = 1.2 # Velocidad cuando sale el boss
@export_range(0.05, 2.0, 0.05) var duracion_fade: float = 0.30
@export_range(0.5, 4.0, 0.1) var duracion_frenado_final: float = 3.0

# Variables para gestionar el estado interno (publicas)
var estado_actual: Estado = Estado.JUGANDO
var tiempo_restante: float = 0.0 # Calcula la cuenta atrás del HUD (10:00 -> 00:00) solo baja mientras el estado sea JUGANDO
var tiempo_supervivencia: float = 0.0 # Es el tiempo real que lleva jugando (puede ser mayor a 10 minutos)
var tiempo_finalizado: bool = false # Para avisar que hemos pasado los 10 minutos
var secuencia_victoria_en_curso: bool = false # Es un estado puente entre el juego y la Victoria donde se realiza una animación


# Variables propias de este script (privadas)
var _ultimo_segundo_emitido: int = -1 # Hace referencia al ultimo segundo que se ha emitido al hud (se emite un por segundo, no 60 por cada frame)
var _cambiando_escena: bool = false # Para gestionar cuando se esta cambiando de pantalla
# Para la gestión de la música y sonidos
var _reproductor_a: AudioStreamPlayer = null # Dos reproductores para que cuando uno baje se pueda subir el otro (crossfade)
var _reproductor_b: AudioStreamPlayer = null
var _reproductor_sfx: AudioStreamPlayer = null # Para el sonido estruendoso final
var _reproductor_activo: AudioStreamPlayer = null # Puntero para saber si el rep a o el b es el activo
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
		
		if _ultimo_segundo_emitido != 0: 
			_ultimo_segundo_emitido = 0
			tiempo_actualizado.emit(0.0)
		_on_tiempo_agotado()


# Función privada que se llama desde _process cuando la cuenta atras llegue a 00:00
func _on_tiempo_agotado() -> void:
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso:
		return
		
	tiempo_agotado.emit() # Avisamos que nos hemos quedado sin tiempo
	
	# Gestiones para la musica:
	acelerar_musica_boss()
	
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
	
	# Gestiones para la musica:
	_cambiar_musica(musica_level_up, volumen_musica_db, true)
	
	return true
	
# Se llama desde LevelUpManager cuando hayamos elejido carta para cerrar el menú
func finalizar_level_up() -> void:
	if estado_actual != Estado.LEVEL_UP:
		return
		
	if _jugador_esta_muerto() or secuencia_victoria_en_curso:
		return
		
	_cambiar_estado(Estado.JUGANDO, false) # Volvemos a la pantalla de jugando
	
	# Gestiones para la musica:
	reproducir_musica_partida()

# Función que pide para abrir el menú de pausa mientras estamos jugando
func pausar() -> bool:
	if _cambiando_escena or secuencia_victoria_en_curso:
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
		
	_reproductor_activo = null # Ya no hay ningun reproductor activo
	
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
	if estado_actual != Estado.JUGANDO or secuencia_victoria_en_curso:
		return

	var pitch_objetivo: float = 1.0
	
	# Le cambiamos el pitch (aceleramos la cancion) si el boss ha sido spawneado a los 10.00 minutos
	if tiempo_finalizado:
		pitch_objetivo = pitch_boss

	_cambiar_musica(musica_partida, volumen_musica_db, false, pitch_objetivo)

# Se llama desde _on_tiempo_agotado(), no cambia de cancion solo la acelera con el pitch subido
func acelerar_musica_boss() -> void:
	if _reproductor_activo == null or _reproductor_activo.stream != musica_partida:
		return
		
	_matar_tween_pitch() # Matamos si hubiese algun tween estorbando
	_tween_pitch = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) 
	_tween_pitch.tween_property(_reproductor_activo, "pitch_scale", pitch_boss, duracion_fade * 2.0)

# Se llama al morir o al ganar, coge la musica que este sonando, le baja el pitch y el sonido progresivamente hasta el silencio
func frenar_musica_con_golpe() -> void:
	_matar_tween_musica() # Matamos si hubiese algun tween estorbando
	_matar_tween_pitch()

	if _reproductor_activo == null:
		if _reproductor_a != null: 
			_reproductor_a.stream_paused = false
			_reproductor_a.stop()
			
		if _reproductor_b != null: 
			_reproductor_b.stream_paused = false
			_reproductor_b.stop()
		_reproducir_sonido_final()
		return
		
	var rep: AudioStreamPlayer = _reproductor_activo
	_reproductor_activo = null
	
	var otro: AudioStreamPlayer = _reproductor_a
	if rep == _reproductor_a:
		otro = _reproductor_b
	if otro != null:
		otro.stream_paused = false
		otro.stop()

	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	
	_tween_musica.tween_property(rep, "pitch_scale", 0.1, duracion_frenado_final)
	_tween_musica.tween_property(rep, "volume_db", VOLUMEN_SILENCIO_DB, duracion_frenado_final)
	
	_tween_musica.chain().tween_callback(func():
		rep.stop()
		rep.pitch_scale = 1.0
		_reproducir_sonido_final() # Al final de la animación ejecutamos un sonido final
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
	if _reproductor_activo == null:
		return
		
	_matar_tween_musica() # Matamos si hubiese algun tween estorbando
	
	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_musica.tween_property(_reproductor_activo, "volume_db", volumen_musica_db + offset_db, duracion_fade)

# Para ejecutar un crossfade entre la canción antigua y nueva, se ejecuta al entrar en Level_up_menu
func _cambiar_musica(nueva_pista: AudioStream, volumen_db: float, pausar_saliente: bool, pitch_objetivo: float = 1.0) -> void:
	_matar_tween_musica()
	_matar_tween_pitch()

	# Si ya está sonando esta misma canción, no la reiniciamos
	if nueva_pista != null and _reproductor_activo != null and _reproductor_activo.stream == nueva_pista and _reproductor_activo.playing and not _reproductor_activo.stream_paused:
		return

	var saliente: AudioStreamPlayer = _reproductor_activo
	var entrante: AudioStreamPlayer = _reproductor_a
	if saliente == _reproductor_a:
		entrante = _reproductor_b
		
	if nueva_pista != null and saliente == null:
		if _reproductor_a != null and _reproductor_a.stream == nueva_pista and (_reproductor_a.playing or _reproductor_a.stream_paused):
			entrante = _reproductor_a
		elif _reproductor_b != null and _reproductor_b.stream == nueva_pista and (_reproductor_b.playing or _reproductor_b.stream_paused):
			entrante = _reproductor_b

	if nueva_pista == null:
		_reproductor_activo = null
		if saliente != null:
			_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_tween_musica.tween_property(saliente, "volume_db", VOLUMEN_SILENCIO_DB, duracion_fade)
			_tween_musica.tween_callback(_finalizar_pista.bind(saliente, pausar_saliente))
		return

	var reanudando: bool = entrante.stream == nueva_pista and (entrante.stream_paused or entrante.playing)
	if reanudando:
		entrante.stream_paused = false
	else:
		entrante.stop()
		entrante.stream = nueva_pista
		entrante.play()

	entrante.pitch_scale = pitch_objetivo
	if not reanudando: 
		entrante.volume_db = VOLUMEN_SILENCIO_DB
	_reproductor_activo = entrante

	_tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_tween_musica.tween_property(entrante, "volume_db", volumen_db, duracion_fade)

	if saliente != null and saliente != entrante and (saliente.playing or saliente.stream_paused):
		_tween_musica.tween_property(saliente, "volume_db", VOLUMEN_SILENCIO_DB, duracion_fade)
		_tween_musica.chain().tween_callback(_finalizar_pista.bind(saliente, pausar_saliente))

# Se ejecuta cuando el fade-out de la cancion h allegado al silencio
func _finalizar_pista(reproductor: AudioStreamPlayer, pausar: bool) -> void:
	if not is_instance_valid(reproductor) or reproductor == _reproductor_activo:
		return
		
	if pausar:
		reproductor.stream_paused = true
	else:
		reproductor.stop()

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
