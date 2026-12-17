# Clase base para todas las amras, se encarga de gestionar el nivel el cooldawn, calculo de estaditicas etc
class_name BaseWeapon
extends Node2D

@export var datos: WeaponData #Cargamos los datos de las armas 	

@onready var cooldown_timer: Timer = $CooldownTimer

var nivel_actual: int = 1 # Empezamos con el nivel1
var reproductor_sonido: AudioStreamPlayer = null

# Para los bonificadores que iran aumentando al subir de nivel
var bonus_danio: float = 0.0
var multiplicador_cooldown: float = 1.0
var multiplicador_velocidad_proyectil: float = 1.0
var bonus_cantidad: int = 0
var bonus_area: float = 0.0
var bonus_perforacion: int = 0
var bonus_duracion: float = 0.0

func _ready() -> void:
	# Creamos el reproductor en el bus de efectos de sonido
	reproductor_sonido = AudioStreamPlayer.new()
	reproductor_sonido.max_polyphony = 4 # Permite que los sonidos de una ráfaga se solapen sin cortarse
	if AudioServer.get_bus_index("EfectosSonido") != -1:
		reproductor_sonido.bus = &"EfectosSonido"
	add_child(reproductor_sonido)
	
	if cooldown_timer != null:
		cooldown_timer.timeout.connect(_on_cooldown_timer_timeout)
		actualizar_cooldown()
		cooldown_timer.start()
		
# Ejecutamos el ataque cada vez que el timer indique		
func _on_cooldown_timer_timeout() -> void:
	if datos == null:
		return

	ejecutar_ataque()
	
# Para que las armas hijas lo hereden y sobreescriban su propia forma de atacar
func ejecutar_ataque() -> void:
	pass
	
# Reproduce el efecto de sonido 
func reproducir_sonido_ataque() -> void:
	if datos == null or datos.sonido == null or reproductor_sonido == null:
		return
	reproductor_sonido.stream = datos.sonido
	reproductor_sonido.volume_db = datos.volumen_sonido_db
	reproductor_sonido.pitch_scale = randf_range(0.95, 1.08) # Evita que el disparo repetido suene monótono
	reproductor_sonido.play()
	
func actualizar_cooldown() -> void:
	if datos == null or cooldown_timer == null:
		return

	var tiempo_espera: float = get_cooldown_final()

	# Evitamos que el temporizador baje de 0.05 segundos para no saturar el juego
	if tiempo_espera < 0.05:
		tiempo_espera = 0.05

	cooldown_timer.wait_time = tiempo_espera
	
# Getters de estadísticas finales, devuelve el valor base + la mejora
func get_danio_final() -> float:
	return datos.danio_base + bonus_danio

func get_cooldown_final() -> float:
	return datos.cooldown_base * multiplicador_cooldown
	
func get_velocidad_proyectil_final() -> float:
	return datos.velocidad_proyectil_base * multiplicador_velocidad_proyectil

func get_cantidad_final() -> int:
	return datos.cantidad_proyectiles_base + bonus_cantidad

func get_area_final() -> float:
	return datos.escala_area_base + bonus_area

func get_perforacion_final() -> int:
	return datos.perforacion_base + bonus_perforacion

func get_duracion_final() -> float:
	return datos.duracion_base + bonus_duracion
	
# Los distintos tipos de mejora que podemos aplicar al subir de nivel
func aplicar_mejora(tipo_mejora: StringName) -> void:
	if datos == null or nivel_actual >= datos.nivel_maximo: # Si tenemos el nivel maximo no dejamos seguir mejorando
		return

	match tipo_mejora:
		&"danio":
			bonus_danio += 3.0
		&"cooldown":
			multiplicador_cooldown *= 0.88 # Reduce el cooldown un 12%
			actualizar_cooldown()
		&"velocidad_proyectil":
			multiplicador_velocidad_proyectil *= 1.15 # Aumenta la velocidad un 15%
		&"cantidad":
			bonus_cantidad += 1
		&"area":
			bonus_area += 0.25 # Aumenta el tamaño un 25%
		&"perforacion":
			bonus_perforacion += 1
		&"duracion":
			bonus_duracion += 0.5

	nivel_actual += 1 # Aumentamos el nivel
