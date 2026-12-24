# Para gestionar la salud, curacion, daño recibido etc del personaje
extends Node


signal vida_cambiada(vida_actual: float, vida_maxima: float) # Avisa a la interfaz cada vez que la vida sube o baja.
signal ha_muerto # Avisa cuando el jugador llega a 0 en vida

@export var vida_maxima: float = 100.0
@export var duracion_invulnerabilidad: float = 0.3 # Periodo de tiempo sin poder recibir daño tras recibir daño

@export var sprite: Sprite2D # El sprite del jugador
@export var hurtbox: Area2D 
@export var timer_invulnerabilidad: Timer

var vida_actual: float = 0.0
var vida_maxima_base: float = 100.0
var regeneracion_por_seg: float = 0.0

var es_invulnerable: bool = false
var esta_muerto: bool = false
var tween_parpadeo: Tween = null

func _ready() -> void:
	vida_maxima_base = vida_maxima
	vida_actual = vida_maxima # Empezamos con toda la vida
	vida_cambiada.emit(vida_actual, vida_maxima) # Para que la barra de vida empiece llena

	if timer_invulnerabilidad != null:
		timer_invulnerabilidad.wait_time = duracion_invulnerabilidad # Establecemos el tiempo al timer
		timer_invulnerabilidad.one_shot = true # Es de un solo uso al activarse
		timer_invulnerabilidad.timeout.connect(_on_timer_invulnerabilidad_timeout)

	if hurtbox != null:
		hurtbox.body_entered.connect(_on_hurtbox_body_entered) # Conectamos la señal body_entered con nuestra función

func _process(delta: float) -> void:
	if esta_muerto == true:
		return
	
	# Para que se vaya curando con regeneración de vida
	if regeneracion_por_seg > 0.0 and vida_actual < vida_maxima:
		curar(regeneracion_por_seg * delta)

# Se ejecuta cuando un enemigo entra en la hutbox del jugador
func _on_hurtbox_body_entered(cuerpo: Node2D) -> void:
	# NO recibe daño si esta en cooldawn o esta muerto
	if es_invulnerable or esta_muerto:
		return

	if cuerpo.is_in_group("enemies"):
		var danio_a_aplicar: float = _obtener_danio_de_enemigo(cuerpo)
		recibir_danio(danio_a_aplicar)

func recibir_danio(cantidad: float) -> void:
	if es_invulnerable or esta_muerto or cantidad <= 0.0:
		return
		
	# Restamos la vida y evitamos que baje de 0 
	vida_actual = vida_actual - cantidad
	if vida_actual < 0:
		vida_actual = 0 

	vida_cambiada.emit(vida_actual, vida_maxima) # Emitimos la vida actual y la maxima
	
	print("Daño recibido: -", cantidad, " | Vida actual: ", vida_actual, "/", vida_maxima) # DEPURACION

	# Comprobamos si ha muerto tras recibir daño
	if vida_actual == 0.0:
		morir()
	else:
		_activar_invulnerabilidad()
	
func curar(cantidad: float) -> void:
	if esta_muerto or cantidad <= 0.0:
		return

	# Sumamoa la vida y evitamos que suba de la vida maxima
	vida_actual = vida_actual + cantidad
	if vida_actual > vida_maxima:
		vida_actual = vida_maxima
		
	vida_cambiada.emit(vida_actual, vida_maxima)

func _activar_invulnerabilidad() -> void:
	es_invulnerable = true

	if timer_invulnerabilidad != null:
		timer_invulnerabilidad.start(duracion_invulnerabilidad) # Iniciamos el timer en el que se encuentra invulnerable
	
	# Iniciamos el efecto de parpadeo en el sprite
	if sprite != null:
		if tween_parpadeo != null and tween_parpadeo.is_running():
			tween_parpadeo.kill()

		# Animamos el valor de opacidad de 0.3 a 1 cada 0.08 segundos
		tween_parpadeo = create_tween().set_loops()
		tween_parpadeo.tween_property(sprite, "modulate:a", 0.3, 0.08)
		tween_parpadeo.tween_property(sprite, "modulate:a", 1.0, 0.08)

# Se ejecuta cuando acabe el periodo de el timeout, nos pueden volver a hacer daño
func _on_timer_invulnerabilidad_timeout() -> void:
	es_invulnerable = false
	
	# Detenemos el parpadeo 
	if tween_parpadeo != null and tween_parpadeo.is_running():
		tween_parpadeo.kill()

	# Le podemos su valor de opacidad al normal
	if sprite != null:
		sprite.modulate.a = 1.0

	# Revisamos si algún enemigo sigue tocando al jugador al acabar la invulnerabilidad
	if hurtbox != null and not esta_muerto:
		var cuerpos_tocando: Array[Node2D] = hurtbox.get_overlapping_bodies()
			
		for cuerpo in cuerpos_tocando: # Para cada uno de los enemigos que nos esté tocando
			if cuerpo.is_in_group("enemies"):
				var danio_a_aplicar: float = _obtener_danio_de_enemigo(cuerpo) # Nos aplciará el daño el primero de ellos
				recibir_danio(danio_a_aplicar)
				break # Salimos del bucle para que no nos dañen 2 enemigos en el mismo frame

func morir() -> void:
	if esta_muerto:
		return
		
	esta_muerto = true
	
	# Para cortar todas las animaciones
	if tween_parpadeo != null and tween_parpadeo.is_running():
		tween_parpadeo.kill()
	# Para que no parpadee al morir
	if sprite != null:
		sprite.modulate.a = 1.0
	
	print("Protagonista muerto (señal ha_muerto emitida)")
	ha_muerto.emit()
	
# Función auxiliar para leer el daño del enemigo que nos ha tocado 
func _obtener_danio_de_enemigo(enemigo: Node2D) -> float:
	if "danio_contacto" in enemigo:
		return float(enemigo.danio_contacto)
	else:
		return 5.0 # Daño por defecto si el enemigo no tiene esa variable definida (no debería xd)
		
func set_bonus_vida_max(bonus_vida: float) -> void:
	var nueva_vida_max: float = vida_maxima_base + bonus_vida
	
	if nueva_vida_max < 1.0:
		nueva_vida_max = 1.0
	
	var diferencia: float = nueva_vida_max - vida_maxima
	vida_maxima = nueva_vida_max
	
	# Al subir la vida maxima con SUdadera sumamos esa diferencia
	if diferencia > 0.0 and esta_muerto == false:
		vida_actual = vida_actual + diferencia
		
	if vida_actual > vida_maxima:
		vida_actual = vida_maxima
		
	vida_cambiada.emit(vida_actual, vida_maxima)
	
func set_regeneracion(nueva_regen: float) -> void:
	if nueva_regen < 0.0:
		regeneracion_por_seg = 0.0
	else:
		regeneracion_por_seg = nueva_regen
	
