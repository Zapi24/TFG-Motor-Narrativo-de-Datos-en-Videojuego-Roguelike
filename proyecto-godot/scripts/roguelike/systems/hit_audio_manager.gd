# Reproduce un sonido de impacto global corto y sutil cada vez que cualquier arma daña a un enemigo
extends Node

@export var contenedor_enemigos: Node2D # Arrastra Entities/Enemies
@export var sonido_golpe: AudioStream # Arrastra el SFX corto de impacto cuando lo tengas

@export_group("Ajustes de Audio")
@export_range(-40.0, 6.0, 0.5) var volumen_db: float = -18.0
@export_range(0.5, 1.5, 0.01) var pitch_min: float = 0.90 # Variación más grave
@export_range(0.5, 2.0, 0.01) var pitch_max: float = 1.12 # Variación más aguda
@export_range(0.0, 0.25, 0.01) var cooldown_sonido: float = 0.06 # Evita saturar al golpear varios a la vez
@export_range(1, 12, 1) var max_voces: int = 5

var reproductores: Array[AudioStreamPlayer] = []
var indice_reproductor: int = 0
var ultimo_sonido_ms: int = -1000

func _ready() -> void:
	_preparar_audio()

	if contenedor_enemigos == null:
		return

	for hijo in contenedor_enemigos.get_children():
		_conectar_enemigo(hijo)

	contenedor_enemigos.child_entered_tree.connect(_conectar_enemigo)

func _preparar_audio() -> void:
	var bus_id: int = AudioServer.get_bus_index("EfectosSonido")
	for i: int in range(max_voces):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		if bus_id != -1:
			player.bus = &"EfectosSonido"
		add_child(player)
		reproductores.append(player)

func _conectar_enemigo(nodo: Node) -> void:
	if nodo == null or nodo.has_signal("recibio_danio") == false:
		return

	if nodo.recibio_danio.is_connected(_on_enemigo_recibio_danio) == false:
		nodo.recibio_danio.connect(_on_enemigo_recibio_danio)

func _on_enemigo_recibio_danio() -> void:
	if sonido_golpe == null or reproductores.is_empty():
		return

	var ahora_ms: int = Time.get_ticks_msec()
	var espera_ms: int = int(cooldown_sonido * 1000.0)
	if ahora_ms - ultimo_sonido_ms < espera_ms:
		return
	ultimo_sonido_ms = ahora_ms

	var player: AudioStreamPlayer = reproductores[indice_reproductor]
	indice_reproductor = indice_reproductor + 1
	if indice_reproductor >= reproductores.size():
		indice_reproductor = 0

	player.stream = sonido_golpe
	player.volume_db = volumen_db
	player.pitch_scale = randf_range(pitch_min, pitch_max)
	player.play()
