# Arrma del tipo "aura persistente". Definimos "Burbuja de Silencio" que daña y empuja a los enemigos cercanos
extends BaseWeapon

@export var segmentos: int = 48
@export var grosor_anillo: float = 1.5
@export var amplitud_trazo: float = 1.2 # Genera una imperfeccioin para mejorar la estética
@export var vel_giro: float = 0.45
@export var color_anillo: Color = Color(0.769, 0.804, 0.839, 0.45)  
@export var color_halo: Color = Color(0.549, 0.651, 0.757, 0.14)  

# Para la apertura y cierre en ciclos 
@export_group("Ciclos")
@export var usar_ciclo_activo: bool = true
@export var intervalo_tick: float = 0.55 # Frecuencia de pulsos de daño mientras está abierta
@export var duracion_activa_defecto: float = 4.0 
@export var descanso_minimo: float = 0.6 # Evita aperturas y cierres demasiado bruscos

@export_group("Audio")
@export var tiempo_transicion: float = 0.45 # Tiempo de la transicion al lanzar y esconder el anillo 

const VOLUMEN_SILENCIO_DB: float = -80.0


@onready var area_aura: Area2D = $AreaAura
@onready var colision: CollisionShape2D = $AreaAura/CollisionShape2D
@onready var visual: Node2D = $Visual
@onready var halo: Sprite2D = $Visual/Halo
@onready var anillo: Line2D = $Visual/Anillo

var radio_actual: float = -1.0
var tiempo_anim: float = 0.0
var escala_pulso: float = 1.0
var alfa_pulso: float = 1.0
var tween_pulso: Tween = null
var tamano_halo: float = 128.0

# Timer para los ciclos de apertura y cierre
var tick_timer: Timer = null
var duracion_timer: Timer = null

# Variavles para el despliegue del aura y su sonido 
var aura_activa: bool = false
var escala_despliegue: float = 0.0 # 0.0 = plegada, 1.0 = desplegada al completo
var tween_despliegue: Tween = null
var reproductor_aura: AudioStreamPlayer = null
var volumen_base_db: float = -22.0
var posicion_audio: float = 0.0 # Segundo exacto en el que se apagó la última vez

func _ready() -> void:
	super._ready() # Ejecutamos el ready de base_weapon.gd
	
	_preparar_timers_ciclo()
	_preparar_colision()
	_preparar_anillo()
	_preparar_sonido_aura()
	
	if halo != null and halo.texture != null:
		tamano_halo = halo.texture.get_width()
		if tamano_halo < 1.0:
			tamano_halo = 1.0
			
	if visual != null:
			visual.scale = Vector2.ZERO
			visual.visible = false
			
	if datos == null:
		push_warning("AuraWeapon: falta asignar Datos en " + str(get_path()))
		return
	
	_actualizar_radio()
	activar_aura()
	
# Sobrescribimos el timeout de cooldown_timer
func _on_cooldown_timer_timeout() -> void:
	if aura_activa == false:
		activar_aura()
		
# Sobrescribimos actualizar_cooldown()
func actualizar_cooldown() -> void:
	if datos == null or cooldown_timer == null:
		return
	cooldown_timer.wait_time = get_tiempo_descanso()

# Devuelve el tiempo de descando respetando el minimo
func get_tiempo_descanso() -> float:
	if get_cooldown_final() < descanso_minimo:
		return descanso_minimo
	else:
		return get_cooldown_final()
		
# Devuelve cuánto tiempo permanece abierta el aura
func get_duracion_activa() -> float:
	var duracion: float = get_duracion_final()
	if duracion <= 0.0:
		duracion = duracion_activa_defecto
	return maxf(tiempo_transicion + 0.3, duracion)
	
func _preparar_timers_ciclo() -> void:
	if cooldown_timer != null:
		cooldown_timer.one_shot = true
		cooldown_timer.stop()

	tick_timer = Timer.new()
	tick_timer.wait_time = maxf(0.1, intervalo_tick)
	tick_timer.one_shot = false
	tick_timer.timeout.connect(ejecutar_ataque)
	add_child(tick_timer)

	duracion_timer = Timer.new()
	duracion_timer.one_shot = true
	duracion_timer.timeout.connect(desactivar_aura)
	add_child(duracion_timer)
		
func _process(delta: float) -> void:
	
	tiempo_anim = tiempo_anim + delta
	_actualizar_radio() # Actualizamos el radio de efecto en cada frame
	
	# Para que el aura se inche y se encoja suavemente (efecto respiracion)
	if visual != null:
		var respiracion: float = 1.0 + sin(tiempo_anim * 2.2) * 0.025
		var escala_final: float = respiracion * escala_pulso * escala_despliegue # Cuando el arma hace daño mostramos un efecto
		visual.scale = Vector2(escala_final, escala_final)
		visual.visible = escala_despliegue > 0.01
		
	# Hace girar el borde del anillo despacio y de forma continua
	if anillo != null:
		anillo.rotation = anillo.rotation + (vel_giro * delta)
		anillo.modulate.a = clampf(alfa_pulso * escala_despliegue, 0.0, 1.4) # Cuando el arma hace daño mostramos el efecto (mayor opacidad, brillo)
		
	
	if halo != null:
		halo.modulate.a = color_halo.a * escala_despliegue
	
	
func ejecutar_ataque() -> void:
	if aura_activa == false or datos == null or area_aura == null:
		return
	
	_pulso_tick()
	
	var cuerpos: Array[Node2D] = area_aura.get_overlapping_bodies()
	var danio: float = get_danio_final()
	
	# Para cada uno de los enemigos a lso que afecta
	for cuerpo in cuerpos:
		
		if cuerpo == null or is_instance_valid(cuerpo) == false:
			continue
			
		if cuerpo.is_in_group("enemies") == false: # Solo si son enemigos
			continue
			
		if cuerpo.has_method("recibir_danio"):
			cuerpo.recibir_danio(danio)
		
		# Le metemos el efecto del empuje
		if datos.empuje_base > 0.0 and cuerpo.has_method("aplicar_empuje"):
			var dir_empuje: Vector2 = area_aura.global_position.direction_to(cuerpo.global_position)
			if dir_empuje == Vector2.ZERO:
				dir_empuje = Vector2.RIGHT
			cuerpo.aplicar_empuje(dir_empuje * datos.empuje_base)

# Activa el aura con un fadein y reanuda el audio donde se quedo
func activar_aura() -> void:
	if aura_activa == true:
			return

	aura_activa = true

	if cooldown_timer != null:
		cooldown_timer.stop()

	if tick_timer != null:
		tick_timer.start(maxf(0.1, intervalo_tick))

	if duracion_timer != null and usar_ciclo_activo == true:
		duracion_timer.start(get_duracion_activa())

	if tween_despliegue != null and tween_despliegue.is_running():
		tween_despliegue.kill()

	if reproductor_aura != null and reproductor_aura.stream != null:
		var duracion_audio: float = reproductor_aura.stream.get_length()
		if duracion_audio > 0.0 and posicion_audio >= duracion_audio:
			posicion_audio = 0.0
		if reproductor_aura.playing == false:
			reproductor_aura.play(posicion_audio)

	tween_despliegue = create_tween().set_parallel(true)
	tween_despliegue.tween_property(self, "escala_despliegue", 1.0, tiempo_transicion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if reproductor_aura != null:
		tween_despliegue.tween_property(reproductor_aura, "volume_db", volumen_base_db, tiempo_transicion).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# Oculta el aura don fadeout u baja el volumen hasta pausar el audio
func desactivar_aura() -> void:
	if aura_activa == false:
			return

	aura_activa = false

	if tick_timer != null:
		tick_timer.stop()

	if duracion_timer != null:
		duracion_timer.stop()

	if tween_despliegue != null and tween_despliegue.is_running():
		tween_despliegue.kill()

	tween_despliegue = create_tween().set_parallel(true)
	tween_despliegue.tween_property(self, "escala_despliegue", 0.0, tiempo_transicion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	if reproductor_aura != null:
		tween_despliegue.tween_property(reproductor_aura, "volume_db", VOLUMEN_SILENCIO_DB, tiempo_transicion).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	tween_despliegue.chain().tween_callback(_finalizar_apagado_audio)

# Guarda el segundo exacto del audio deteniendolo al final
func _finalizar_apagado_audio() -> void:
	if aura_activa == true:
		return

	if reproductor_aura != null and reproductor_aura.playing == true:
		posicion_audio = reproductor_aura.get_playback_position()
		reproductor_aura.stop()

	if cooldown_timer != null and usar_ciclo_activo == true:
		cooldown_timer.start(get_tiempo_descanso())

# Crea y configura el AudioStreamPlayer el Aura en el bus EfectosSonido
func _preparar_sonido_aura() -> void:
	if datos == null or datos.sonido == null:
		return

	volumen_base_db = datos.volumen_sonido_db
	reproductor_aura = AudioStreamPlayer.new()
	reproductor_aura.stream = datos.sonido
	reproductor_aura.volume_db = VOLUMEN_SILENCIO_DB

	if AudioServer.get_bus_index("EfectosSonido") != -1:
		reproductor_aura.bus = &"EfectosSonido"

	add_child(reproductor_aura)
	reproductor_aura.finished.connect(_on_aura_audio_finished)

# Cuando se acabe el audio lo resetea para que se mantenga escuchando
func _on_aura_audio_finished() -> void:
	if aura_activa == true and reproductor_aura != null and is_inside_tree() == true:
		posicion_audio = 0.0
		reproductor_aura.play(0.0)

func _preparar_colision() -> void:		
	if colision == null or colision.shape == null:
		return 
	
	var circulo: CircleShape2D = colision.shape.duplicate() as CircleShape2D
	if circulo != null:
		colision.shape = circulo
		
func _preparar_anillo() -> void:
	if anillo != null:
		anillo.closed = true
		anillo.width = grosor_anillo
		anillo.default_color = color_anillo
		anillo.joint_mode = Line2D.LINE_JOINT_ROUND
		anillo.antialiased = true

	if halo != null:
		halo.modulate = color_halo
		
		
func _actualizar_radio() -> void:
	if datos == null:
		return
		
	var radio_obj: float = datos.rango_base * get_area_final()
	if radio_obj < 10.0:
		radio_obj = 10.0
	
	if is_equal_approx(radio_obj, radio_actual):
			return
		
	radio_actual = radio_obj
	
	if colision != null:
		var circulo: CircleShape2D = colision.shape as CircleShape2D
		if circulo != null:
			circulo.radius = radio_obj

	if anillo != null:
		anillo.points = _crear_anillo(radio_obj)
		
	if halo != null:
		var escala_halo: float = (radio_obj * 2.0) / tamano_halo
		halo.scale = Vector2(escala_halo, escala_halo)
		
func _crear_anillo(radio: float) -> PackedVector2Array:
	var puntos: PackedVector2Array = PackedVector2Array()
	
	for i in range(segmentos):
		var angulo: float = (float(i) / float(segmentos)) * TAU
		var variacion: float = sin(angulo * 5.0) * amplitud_trazo
		puntos.append(Vector2(cos(angulo), sin(angulo)) * (radio + variacion))
	return puntos
	
func _pulso_tick() -> void:
	if tween_pulso != null and tween_pulso.is_running():
		tween_pulso.kill()

	escala_pulso = 1.07
	alfa_pulso = 1.4
	tween_pulso = create_tween().set_parallel(true)
	tween_pulso.tween_property(self, "escala_pulso", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween_pulso.tween_property(self, "alfa_pulso", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
