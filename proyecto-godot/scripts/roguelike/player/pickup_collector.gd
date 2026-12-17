# Se encarga de hacer que los Orbes de autoestima sean atraidos por el jugador, además de reproducir el audio al absolverlas

class_name PickupCollector
extends Area2D

signal experiencia_recogida(cantidad_exp: int)

@export var jugador: Node2D
@export var radio_recogida_base: float = 80.0 # Radio base del imán (se escala con el amuleto Perfume)

# Grupo para gestionar el sonido
@export_group("Sonido de Recogida")
@export var sonido_recogida: AudioStream
@export_range(-40.0, 6.0, 0.5) var volumen_db: float = -8.0
@export_range(0.5, 1.5, 0.01) var pitch_min: float = 0.85 # El más grave
@export_range(0.5, 2.0, 0.01) var pitch_max: float = 1.25 # El más agudo
@export_range(0.0, 0.2, 0.01) var cooldown_sonido: float = 0.04 # Evita que se sobrepongan sonidos al absorber varios a la vez
@export_range(1, 12, 1) var max_voces: int = 6

@onready var colision: CollisionShape2D = $CollisionShape2D

var mult_rango: float = 1.0
var reproductores_sonido: Array[AudioStreamPlayer] = []
var indice_reproductor: int = 0
var ultimo_sonido_ms: int = -1000

func _ready() -> void:
	if jugador == null:
		jugador = get_parent() as Node2D # Inicializamos al jugador
		
	_preparar_forma_colision()
	_preparar_audio()
	area_entered.connect(_on_area_entered)
	
func _preparar_forma_colision() -> void:
	if colision == null or colision.shape == null:
		return
	
	# Creamos un circulo auxiliar para no modificar el activo
	var circulo: CircleShape2D = colision.shape.duplicate() as CircleShape2D
	if circulo == null:
		return

	colision.shape = circulo
	circulo.radius = radio_recogida_base * mult_rango
	
func _preparar_audio() -> void:
	var bus_id: int = AudioServer.get_bus_index("EfectosSonido")
	# Para que varios "pop" seguidos no se corten entre sí
	for i in range(max_voces):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		
		if bus_id != -1:
			player.bus = &"EfectosSonido"
			
		add_child(player)
		reproductores_sonido.append(player)
		
# Para poder escalar el rango de recogida utilizando el amuleto del Perfume
func set_multiplicador_rango(nuevo_mult: float) -> void:
	
	if nuevo_mult < 0.1:
		mult_rango = 0.1
	else:
		mult_rango = nuevo_mult
		
	if colision == null:
		return

	var circulo: CircleShape2D = colision.shape as CircleShape2D
	if circulo != null:
		circulo.radius = radio_recogida_base * mult_rango
	
func _on_area_entered(area: Area2D) -> void:
	var orbe: ExpOrb = area as ExpOrb
	
	if orbe == null:
		return
		
	# Conectamos con la señal una sola vez ejecutando su sonido y sumando la experiencia
	if orbe.recogido.is_connected(_on_orbe_recogido) == false:
		orbe.recogido.connect(_on_orbe_recogido, CONNECT_ONE_SHOT)

	if orbe.esta_en_reposo() and jugador != null:
		orbe.atraer(jugador)
		
func _on_orbe_recogido(cantidad: int) -> void:
	_reproducir_pop()
	experiencia_recogida.emit(cantidad) # Emitimos la cantidad recogida
	
func _reproducir_pop() -> void:
	if sonido_recogida == null or reproductores_sonido.is_empty():
		return

	var ahora_ms: int = Time.get_ticks_msec()
	var espera_ms: int = int(cooldown_sonido * 1000.0)
	if ahora_ms - ultimo_sonido_ms < espera_ms:
		return
	ultimo_sonido_ms = ahora_ms

	var player: AudioStreamPlayer = reproductores_sonido[indice_reproductor]
	indice_reproductor = indice_reproductor + 1
	if indice_reproductor >= reproductores_sonido.size():
		indice_reproductor = 0

	player.stream = sonido_recogida
	player.volume_db = volumen_db
	player.pitch_scale = randf_range(pitch_min, pitch_max)
	player.play()
	
