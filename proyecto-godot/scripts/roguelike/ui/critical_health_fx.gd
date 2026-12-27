class_name CriticalHealthFX
extends CanvasLayer

const VOLUMEN_SILENCIO_DB: float = -48.0 # Volumen para silenciar


@export_group("Referencias")
@export var capa_shader: ColorRect # Para obtener el shader visual del corazon
@export var latido_player: AudioStreamPlayer # Para obtener el sonido 
@export var player_stats: Node # PROVISIONAL HABRA QUE QUITARLO

@export_group("Umbrales e intensidad")
@export_range(0.05, 0.5, 0.01) var porcentaje_vida_critica: float = 0.25 # Porcentaje de vida por el cual se ejecuta el efecto
@export_range(0.0, 0.1, 0.01) var margen_desactivacion: float = 0.02 # Margen para evitar que el efecto entre y salga continuamente del umbral

@export_range(-30.0, 0.0, 0.5) var volumen_latido: float = -16.0 # Volumen del latido
@export_range(0.2, 3.0, 0.01) var duracion_ciclo_latido: float = 0.85 # Duracion exacta del audio en segundos
@export_range(-0.5, 0.5, 0.01) var desfase_visual: float = 0.0 # Ajuste fino si el pulso visual va adelantado o atrasado respecto al sonido

@export_range(0.05, 0.6, 0.02) var intensidad_vineta_base: float = 0.11 # Intensidad min de la viñeta
@export_range(0.05, 0.6, 0.02) var intensidad_vineta_maxima: float = 0.27 # La maxima

@export var activar_desenfoque: bool = true # Para activar o desactivar el desenfoque
@export_range(0.0, 3.0, 0.1) var intensidad_desenfoque: float = 1.4 # INtensidad max del desenfoque


var _run_state_manager: RunStateManager = null
var _material_vineta: ShaderMaterial = null

var _vida_critica_detectada: bool = false
var _intensidad_efecto: float = 0.0
var _fase_ciclo_latido: float = 0.0
var _tween_fade: Tween = null


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS # El nodo se sigue procesando aunque este pausado

	# Si el shader es correcto 	
	if capa_shader != null:
		_material_vineta = capa_shader.material as ShaderMaterial # Obtenemos el material del shader

		capa_shader.visible = false # Inicialmente esta oculto en la pantalla
		_aplicar_parametros_shader(0.0, 0.0) # Intensidad de la viñeta y el desenfoque inicialmente 0 

	# El latido empieza en silencio
	if latido_player != null:
			latido_player.volume_db = VOLUMEN_SILENCIO_DB

	# Conecramos con la funcion para ver cuando le cambia la vida y asi activar o desactivar el efecto
	if player_stats != null and player_stats.has_signal("vida_cambiada"):
		player_stats.vida_cambiada.connect(_on_vida_cambiada)
		call_deferred("_sincronizar_estado_inicial")
		
func configurar(run_state_manager: RunStateManager, stats: Node) -> void:
	_desconectar_senales()
	_run_state_manager = run_state_manager
	player_stats = stats

	if player_stats != null and player_stats.has_signal("vida_cambiada"):
		player_stats.vida_cambiada.connect(_on_vida_cambiada)

	if _run_state_manager != null:
		_run_state_manager.estado_cambiado.connect(_on_estado_cambiado)
		_run_state_manager.secuencia_final_iniciada.connect(_on_bloqueo_fx)
		_run_state_manager.secuencia_final_terminada.connect(_on_desbloqueo_fx)
		_run_state_manager.secuencia_victoria_iniciada.connect(_on_fin_de_run_fx)

	call_deferred("_sincronizar_estado_inicial")
	
func _exit_tree() -> void:
	if _tween_fade != null:
		_tween_fade.kill()
	_desconectar_senales()
	if latido_player != null:
		latido_player.stop()


func _process(delta: float) -> void:
	if _intensidad_efecto <= 0.001:
		if capa_shader != null and capa_shader.visible:
			capa_shader.visible = false
		return

	if capa_shader != null and not capa_shader.visible:
		capa_shader.visible = true

	# Sincronizacion directa con el audio (o fallback por duracion_ciclo_latido)
	if latido_player != null and latido_player.playing:
		_fase_ciclo_latido = fposmod(latido_player.get_playback_position() / duracion_ciclo_latido + desfase_visual, 1.0)
	else:
		_fase_ciclo_latido = fmod(_fase_ciclo_latido + (delta / duracion_ciclo_latido), 1.0)

	# Doble pulsacion organica "lub-dub"
	var primer_latido: float = exp(-pow((_fase_ciclo_latido - 0.14) / 0.085, 2.0))
	var segundo_latido: float = 0.58 * exp(-pow((_fase_ciclo_latido - 0.34) / 0.075, 2.0))
	var intensidad_latido: float = clampf(primer_latido + segundo_latido, 0.0, 1.0)

	var intensidad_actual: float = lerpf(intensidad_vineta_base, intensidad_vineta_maxima, intensidad_latido) * _intensidad_efecto
	var desenfoque_actual: float = 0.0
	if activar_desenfoque:
		desenfoque_actual = intensidad_desenfoque * (0.72 + 0.28 * intensidad_latido) * _intensidad_efecto

	_aplicar_parametros_shader(intensidad_actual, desenfoque_actual)


func _sincronizar_estado_inicial() -> void:
	if player_stats != null:
		_actualizar_vida(float(player_stats.get("vida_actual")), float(player_stats.get("vida_maxima")))


func _on_vida_cambiada(vida_actual: float, vida_maxima: float) -> void:
	_actualizar_vida(vida_actual, vida_maxima)


func _actualizar_vida(vida_actual: float, vida_maxima: float) -> void:
	var ratio: float = clampf(vida_actual / maxf(1.0, vida_maxima), 0.0, 1.0)

	if vida_actual <= 0.0:
		_vida_critica_detectada = false
		_actualizar_estado_fx(0.15)
		return

	# Histeresis: entra < 25%, sale >= 27%
	if not _vida_critica_detectada and ratio < porcentaje_vida_critica:
		_vida_critica_detectada = true
	elif _vida_critica_detectada and ratio >= (porcentaje_vida_critica + margen_desactivacion):
		_vida_critica_detectada = false

	_actualizar_estado_fx(0.35)


func _on_estado_cambiado(_anterior: RunStateManager.Estado, nuevo: RunStateManager.Estado) -> void:
	if nuevo == RunStateManager.Estado.DERROTA or nuevo == RunStateManager.Estado.VICTORIA:
		_vida_critica_detectada = false
		_actualizar_estado_fx(0.15)
	elif nuevo == RunStateManager.Estado.JUGANDO or nuevo == RunStateManager.Estado.PAUSA:
		_actualizar_estado_fx(0.30)
	else:
		_actualizar_estado_fx(0.22)


func _on_bloqueo_fx() -> void:
	_actualizar_estado_fx(0.20)


func _on_desbloqueo_fx() -> void:
	_actualizar_estado_fx(0.30)


func _on_fin_de_run_fx() -> void:
	_vida_critica_detectada = false
	_actualizar_estado_fx(0.15)


func _debe_estar_activo() -> bool:
	if not _vida_critica_detectada:
		return false
	if _run_state_manager == null:
		return true
	# Se mantiene activo tanto jugando como en pausa
	if _run_state_manager.estado_actual != RunStateManager.Estado.JUGANDO and _run_state_manager.estado_actual != RunStateManager.Estado.PAUSA:
		return false
	if _run_state_manager.secuencia_final_en_curso or _run_state_manager.secuencia_victoria_en_curso:
		return false
	return true


func _actualizar_estado_fx(duracion: float) -> void:
	var activar: bool = _debe_estar_activo()
	if _tween_fade != null:
		_tween_fade.kill()

	_tween_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)

	if activar:
		if capa_shader != null:
			capa_shader.visible = true
		if latido_player != null and latido_player.stream != null and not latido_player.playing:
			latido_player.volume_db = VOLUMEN_SILENCIO_DB
			latido_player.play()

		_tween_fade.tween_property(self, "_intensidad_efecto", 1.0, duracion)
		if latido_player != null and latido_player.playing:
			_tween_fade.tween_property(latido_player, "volume_db", volumen_latido, duracion)
	else:
		_tween_fade.tween_property(self, "_intensidad_efecto", 0.0, duracion)
		if latido_player != null and latido_player.playing:
			_tween_fade.tween_property(latido_player, "volume_db", VOLUMEN_SILENCIO_DB, duracion)
		_tween_fade.chain().tween_callback(func():
			if not _debe_estar_activo():
				if latido_player != null:
					latido_player.stop()
				if capa_shader != null:
					capa_shader.visible = false
				_aplicar_parametros_shader(0.0, 0.0)
		)


func _aplicar_parametros_shader(intensidad: float, desenfoque: float) -> void:
	if _material_vineta == null:
		return
	_material_vineta.set_shader_parameter(&"intensidad_vineta", intensidad)
	_material_vineta.set_shader_parameter(&"fuerza_blur", desenfoque)


func _desconectar_senales() -> void:
	if player_stats != null and is_instance_valid(player_stats) and player_stats.has_signal("vida_cambiada"):
		if player_stats.vida_cambiada.is_connected(_on_vida_cambiada):
			player_stats.vida_cambiada.disconnect(_on_vida_cambiada)

	if _run_state_manager != null and is_instance_valid(_run_state_manager):
		if _run_state_manager.estado_cambiado.is_connected(_on_estado_cambiado):
			_run_state_manager.estado_cambiado.disconnect(_on_estado_cambiado)
		if _run_state_manager.secuencia_final_iniciada.is_connected(_on_bloqueo_fx):
			_run_state_manager.secuencia_final_iniciada.disconnect(_on_bloqueo_fx)
		if _run_state_manager.secuencia_final_terminada.is_connected(_on_desbloqueo_fx):
			_run_state_manager.secuencia_final_terminada.disconnect(_on_desbloqueo_fx)
		if _run_state_manager.secuencia_victoria_iniciada.is_connected(_on_fin_de_run_fx):
			_run_state_manager.secuencia_victoria_iniciada.disconnect(_on_fin_de_run_fx)
