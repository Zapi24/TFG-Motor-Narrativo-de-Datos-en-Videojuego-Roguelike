# Para controlar Level up Menu cuando se pausa el juego al subir de nivel 
class_name LevelUpMenu
extends CanvasLayer

# Para avisar de la opción elegida
signal opcion_elegida(opcion: Dictionary)

const COLOR_VELO: Color = Color(0.047, 0.039, 0.071, 0.84)          
const COLOR_BANDA_OSC: Color = Color(0.025, 0.018, 0.045, 0.90)
const COLOR_BANDA_DIAG: Color = Color(0.118, 0.094, 0.173, 0.34)
const COLOR_HUESO: Color = Color(0.902, 0.914, 0.937, 1.0)          
const COLOR_OSCURO: Color = Color(0.047, 0.039, 0.071, 1.0)

const CANTIDAD_SFX: int = 4 # Para controlar el número de efectos especiales distintos tenemos en el menú

@export_group("Diseño")
@export var escena_carta: PackedScene # Arrastra level_up_card.tscn
@export var duracion_bloqueo: float = 0.22 # Evita pulsar por accidente al esquivar en combate
@export var separacion_cartas: int = 45
@export var textura_fondo: Texture2D # Textura sutil de grano / papel opcional

@export_group("Audio")
@export var sonido_apertura: AudioStream
@export var sonido_hover: AudioStream
@export var sonido_confirmar: AudioStream
@export var musica_fondo: AudioStream
@export_range(-40.0, 6.0, 0.5) var volumen_sfx_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volumen_musica_db: float = -6.0

# Referencias a los nodos de la interfaz
@onready var raiz: Control = $Raiz
@onready var fondo: ColorRect = $Raiz/Fondo
@onready var tex_fondo: TextureRect = $Raiz/TexturaFondo
@onready var banda_diag: ColorRect = $Raiz/BandaDiagonal
@onready var cabecera: Control = $Raiz/Cabecera
@onready var banda_osc: ColorRect = $Raiz/Cabecera/BandaOscura
@onready var sombra_titulo: Panel = $Raiz/Cabecera/SombraTitulo
@onready var banda_titulo: PanelContainer = $Raiz/Cabecera/BandaTitulo
@onready var txt_titulo: Label = $Raiz/Cabecera/BandaTitulo/Titulo
@onready var txt_nivel: Label = $Raiz/Cabecera/NivelLabel
@onready var contenedor_cartas: HBoxContainer = $Raiz/ContenedorCartas

# Para el estado y la lógica del menú
var cartas: Array[LevelUpCard] = []
var indice_sel: int = 1
var abierto: bool = false
var confirmando: bool = false
var bloqueo_restante: float = 0.0

# Animaciones
var tween_entrada: Tween = null
var tween_salida: Tween = null
var tween_musica: Tween = null

# Para el audio en tiempo de ejecución
var audios_sfx: Array[AudioStreamPlayer] = []
var id_sfx: int = 0
var musica: AudioStreamPlayer = null

func _ready() -> void:
	# Para poner el modo en pausa, le decimos a Godot que este nodo si siga reciciendo datos de teclado y raton ejecutando el _process
	process_mode = Node.PROCESS_MODE_ALWAYS 
	
	visible = false # Empieza oculto hasta que LevelUpManager lo abra
	_preparar_layout() # Posiciona y da estilo al menui
	_preparar_audio() # Para los distintos audios del menu

# Define posiciones, colores y estilos base del menú
func _preparar_layout() -> void:
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # Estiramos el ancho al 100% de tamaño de la pantalla
	raiz.clip_contents = true # Recorta todo lo que sobresalga

	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # Velo que tapa el combate
	fondo.color = COLOR_VELO
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP # Para que los click fueras de la cartas no se detecten
	
	# Para las texturas opcionales, si no se añaden se ocultan automáticamente
	tex_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	if textura_fondo != null:
		tex_fondo.texture = textura_fondo
		tex_fondo.modulate = Color(1.0, 1.0, 1.0, 0.14)
		tex_fondo.visible = true
		
	else:
		tex_fondo.visible = false

	banda_diag.position = Vector2(-120.0, 96.0)
	banda_diag.size = Vector2(1580.0, 290.0)
	banda_diag.rotation_degrees = -6.5
	banda_diag.color = COLOR_BANDA_DIAG
	banda_diag.mouse_filter = Control.MOUSE_FILTER_IGNORE


	# Construye el cartel inclinado superior de "Subiste de nivel"
	cabecera.position = Vector2(0.0, 0.0)
	cabecera.size = Vector2(1280.0, 145.0)
	cabecera.mouse_filter = Control.MOUSE_FILTER_IGNORE

	banda_osc.position = Vector2(-60.0, 200.0)
	banda_osc.size = Vector2(1420.0, 76.0)
	banda_osc.rotation_degrees = -12.0
	banda_osc.color = COLOR_BANDA_OSC
	banda_osc.mouse_filter = Control.MOUSE_FILTER_IGNORE

	txt_titulo.text = "SUBISTE DE NIVEL"
	txt_titulo.add_theme_font_size_override("font_size", 36)
	txt_titulo.add_theme_color_override("font_color", COLOR_OSCURO)
	_engrosar(txt_titulo, 0.75)

	var estilo_titulo: StyleBoxFlat = StyleBoxFlat.new()
	
	estilo_titulo.bg_color = COLOR_HUESO
	estilo_titulo.skew = Vector2(0.18, 0.0)
	
	estilo_titulo.content_margin_left = 26
	estilo_titulo.content_margin_right = 26
	estilo_titulo.content_margin_top = 8
	estilo_titulo.content_margin_bottom = 8
	
	banda_titulo.add_theme_stylebox_override("panel", estilo_titulo)
	banda_titulo.position = Vector2(82.0, 150.0)
	banda_titulo.rotation_degrees = -12.0
	banda_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var estilo_sombra: StyleBoxFlat = StyleBoxFlat.new()
	
	estilo_sombra.bg_color = Color(0.01, 0.005, 0.02, 0.92)
	estilo_sombra.skew = Vector2(0.18, 0.0)
	
	sombra_titulo.add_theme_stylebox_override("panel", estilo_sombra)
	sombra_titulo.rotation_degrees = -12.0
	
	sombra_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE

	txt_nivel.add_theme_font_size_override("font_size", 40)
	txt_nivel.add_theme_color_override("font_color", COLOR_HUESO)
	txt_nivel.add_theme_color_override("font_shadow_color", Color(0.01, 0.005, 0.02, 0.92))
	txt_nivel.add_theme_constant_override("shadow_offset_x", 4)
	txt_nivel.add_theme_constant_override("shadow_offset_y", 4)
	txt_nivel.rotation_degrees = -12.0
	txt_nivel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_engrosar(txt_nivel, 0.45)

	# Contenedor central de las 3 cartas
	contenedor_cartas.anchor_left = 0.0
	contenedor_cartas.anchor_right = 1.0
	contenedor_cartas.anchor_top = 0.5
	contenedor_cartas.anchor_bottom = 0.5
	contenedor_cartas.offset_top = -238.0
	contenedor_cartas.offset_bottom = 238.0
	contenedor_cartas.offset_left = 0.0
	contenedor_cartas.offset_right = 0.0
	
	contenedor_cartas.alignment = BoxContainer.ALIGNMENT_CENTER
	contenedor_cartas.add_theme_constant_override("separation", separacion_cartas)
	contenedor_cartas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
func _preparar_audio() -> void:
	audios_sfx.clear()
	
	# Instanciamos cada sfx:
	for i in range(CANTIDAD_SFX):
		var rep : AudioStreamPlayer = AudioStreamPlayer.new()
		rep.bus = &"EfectosSonido"
		rep.volume_db = volumen_sfx_db
		add_child(rep)
		audios_sfx.append(rep)

	musica = AudioStreamPlayer.new()
	musica.bus = &"MusicaFondo"
	musica.volume_db = volumen_musica_db
	add_child(musica)


func _sonar(sonido: AudioStream, pitch: float = 1.0) -> void:
	if sonido == null or audios_sfx.is_empty():
		return
		
	var rep : AudioStreamPlayer = audios_sfx[id_sfx]
	id_sfx = (id_sfx + 1) % audios_sfx.size() # Actualizamos el indice
	
	rep.stream = sonido
	rep.volume_db = volumen_sfx_db
	rep.pitch_scale = pitch
	rep.play()


func _iniciar_musica() -> void:
	if musica_fondo == null or musica == null:
		return

	# Por si estuviese sonando algo de antes
	if tween_musica != null and tween_musica.is_running():
		tween_musica.kill()

	if musica.stream != musica_fondo:
		musica.stream = musica_fondo

	# Le aplicamos la canción de fondo
	if musica.playing == false:
		musica.volume_db = -30.0 # Ajustamos su volumen
		musica.play()

	# Para que aparezca con un crossfade
	tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_musica.tween_property(musica, "volume_db", volumen_musica_db, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# Para detener kla canción de fondo
func _detener_musica() -> void:
	if musica == null or musica.playing == false:
		return

	if tween_musica != null and tween_musica.is_running():
		tween_musica.kill() 

	# La detenemos copn un crossfade
	tween_musica = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_musica.tween_property(musica, "volume_db", -40.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween_musica.tween_callback(_finalizar_parada_musica) # La quitamos


# Para quitar la cancion de fondo
func _finalizar_parada_musica() -> void:
	if abierto == false and musica != null:
		musica.stop()


# Para simular el efecto de negrita
func _engrosar(lbl: Label, fuerza: float) -> void:
	var fuente: Font = lbl.get_theme_font("font")
	
	if fuente == null:
		return

	var var_fuente: FontVariation = FontVariation.new()
	
	var_fuente.base_font = fuente
	var_fuente.variation_embolden = fuerza
	lbl.add_theme_font_override("font", var_fuente)

# Reajusta la posición de la sombra y de "NIVEL X" según el ancho real de banda_titulo
func _actualizar_cabecera() -> void:
	banda_titulo.reset_size() # Recalcula al ancho del texto actualç
	txt_nivel.reset_size()
	
	var tam: Vector2 = banda_titulo.size
	
	sombra_titulo.position = banda_titulo.position + Vector2(8.0, 9.0) # Desplazamos la sombra
	sombra_titulo.size = tam
	txt_nivel.position = Vector2(banda_titulo.position.x + tam.x + 28.0, 104.0) 

# Solo descontamos del temporizados de bloqueo restante
func _process(delta: float) -> void:
	# Esto hace que sin queremos mientras se abre el menu y seguimos jugando, el jugador pulse enter o click pasando rapido
	if abierto == true and bloqueo_restante > 0.0:
		bloqueo_restante = bloqueo_restante - delta

# Captura el teclado 
func _input(event: InputEvent) -> void:
	 # Si el menu no esta abierto o ya se esta confirmando el bloqueo ignoramos las teclas
	if abierto == false or confirmando == true or bloqueo_restante > 0.0:
		return
	
	# Por si no se hubiesen inicializado las cartas
	if cartas.is_empty() == true:
		return

	if event is InputEventKey:
		# Para detectar cuando se pulsa la tecla (no reacciona ni al mantenerla ni al soltarla)
		var ev_tecla: InputEventKey = event as InputEventKey
		
		if ev_tecla.pressed == false or ev_tecla.echo == true:
			return

		var tecla_fisica: Key = ev_tecla.physical_keycode
		
		if tecla_fisica == KEY_NONE:
			tecla_fisica = ev_tecla.keycode
		
		# Detectamos que tecla hemos tocado y actuamos conforme a ello:
		if tecla_fisica == KEY_A or ev_tecla.keycode == KEY_LEFT:
			_mover_seleccion(-1)
			get_viewport().set_input_as_handled()
			
		elif tecla_fisica == KEY_D or ev_tecla.keycode == KEY_RIGHT:
			_mover_seleccion(1)
			get_viewport().set_input_as_handled()
			
		elif ev_tecla.keycode == KEY_ENTER or ev_tecla.keycode == KEY_KP_ENTER:
			_confirmar_seleccion()
			get_viewport().set_input_as_handled()

# Es la función que abre el menu instanciando las cartas e iniciando la animación de entrada
func abrir(opciones: Array[Dictionary], nivel_actual: int) -> void:
	# Verifica que escena_carta este asignada en el inspector
	if escena_carta == null:
		push_warning("LevelUpMenu: falta asignar escena_carta en el Inspector.")
		return

	_matar_tweens()
	_limpiar_cartas()

	txt_nivel.text = "NIVEL " + str(nivel_actual) + " de Autoestima."
	_actualizar_cabecera.call_deferred()

	var total: int = opciones.size()
	
	# Para cada una de las cartas
	
	for i in range(total):
		# Instanciamos la carta
		var instancia: Node = escena_carta.instantiate()
		var carta: LevelUpCard = instancia as LevelUpCard
		
		if carta == null:
			instancia.queue_free()
			continue

		contenedor_cartas.add_child(carta)
		carta.configurar(opciones[i], i, _calcular_angulo(i, total))
		carta.carta_hover.connect(_on_carta_hover)
		carta.carta_clicada.connect(_on_carta_clicada)
		cartas.append(carta)

	if cartas.size() >= 3:
		indice_sel = 1 # Seleccionamos la carta de en medio 
	else:
		indice_sel = 0

	# Actualizamos varialbes de estado
	abierto = true
	confirmando = false
	
	bloqueo_restante = duracion_bloqueo
	visible = true

	# Aplicamos la seleccion inicial de la carta del medio y lanzamos la animacion de entrada
	_actualizar_seleccion(true)
	_animar_entrada()
	
	# Para el efecto de sonido y la musica de fondo
	_sonar(sonido_apertura)
	_iniciar_musica()

# Reseteamos variables de estado y matamos todos los tweens
func cerrar() -> void:
	_matar_tweens()
	
	abierto = false
	confirmando = false
	bloqueo_restante = 0.0
	visible = false
	
	_detener_musica()
	_limpiar_cartas()

# Devuelve la inclinación en reposo de cada carta
func _calcular_angulo(idx: int, total: int) -> float:
	# Para las 3 cartas
	if total == 3:
		
		# La de la izquierda
		if idx == 0:
			return -2.5
			
		# La de la derecha
		elif idx == 2:
			return 2.5
			
		# Para la central
		return 0.0
		
	# Para dos cartas
	elif total == 2:
		
		# Para la de la izquierda
		if idx == 0:
			return -1.8
			
		# Para la de la derecha
		return 1.8
		
	# Para una carta
	return 0.0

# Mueve el cursor circularmente
func _mover_seleccion(direccion: int) -> void:
	if cartas.size() <= 1:
		return
		
	indice_sel = posmod(indice_sel + direccion, cartas.size())
	_actualizar_seleccion(false)
	_sonar(sonido_hover, randf_range(0.95, 1.05)) # Para que suene efecto de sonido en el hover
# Rcorre las cartas y va llamando a set_seleccionada en cada instante coindiciendo con el indice que almacena el valor
func _actualizar_seleccion(inmediato: bool) -> void:
	for i in range(cartas.size()):
		cartas[i].set_seleccionada(i == indice_sel, inmediato)

 # Anima la entrada del menú
func _animar_entrada() -> void:
	fondo.modulate.a = 0.0
	cabecera.position.x = -90.0
	cabecera.modulate.a = 0.0
	
	banda_diag.position = Vector2(-380.0, 128.0)
	banda_diag.modulate.a = 0.0
	
	if tex_fondo.visible == true:
		tex_fondo.modulate.a = 0.0

	tween_entrada = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween_entrada.tween_property(fondo, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_entrada.tween_property(cabecera, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween_entrada.tween_property(cabecera, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_entrada.tween_property(banda_diag, "position", Vector2(-120.0, 96.0), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_entrada.tween_property(banda_diag, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if tex_fondo.visible == true:
		tween_entrada.tween_property(tex_fondo, "modulate:a", 0.14, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	for i in range(cartas.size()):
		cartas[i].animar_entrada(float(i) * 0.06)

# CUando el raon entra en una carta, si menu esta activo y la carta estaba como no seleccionada, actualizamos el indice y su estado visual
func _on_carta_hover(idx: int) -> void:
	if abierto == false or confirmando == true or bloqueo_restante > 0.0:
		return
		
	if idx == indice_sel:
		return
		
	indice_sel = idx
	_actualizar_seleccion(false)
	_sonar(sonido_hover, randf_range(0.95, 1.05)) 

# Selecciona esa carta y confirmamos la seleccion
func _on_carta_clicada(idx: int) -> void:
	if abierto == false or confirmando == true or bloqueo_restante > 0.0:
		return
		
	indice_sel = idx
	
	_actualizar_seleccion(false)
	_confirmar_seleccion()

func _confirmar_seleccion() -> void:
	if confirmando == true or indice_sel < 0 or indice_sel >= cartas.size():
		return

	# Actualizamos las variables de estado para bloquear cualquier segundo click
	confirmando = true
	abierto = false
	_sonar(sonido_confirmar)

	# Guardamos la carta elegida
	var opcion: Dictionary = cartas[indice_sel].datos 
	
	# Para cada carta
	for i in range(cartas.size()):
		if i == indice_sel:
			cartas[i].animar_confirmacion() # ANimamos la carta elegida
		else:
			cartas[i].animar_descarte() # Aimamos las cartas desechadas

	tween_salida = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_salida.tween_interval(0.20)
	tween_salida.tween_callback(_emitir_confirmacion.bind(opcion))

# Emite la señas de que se ha elegido una opcion
func _emitir_confirmacion(opcion: Dictionary) -> void:
	if confirmando == false:
		return
	opcion_elegida.emit(opcion)

# Vacia el array de cartas
func _limpiar_cartas() -> void:
	cartas.clear()
	
	for hijo in contenedor_cartas.get_children():
		hijo.queue_free()

# Mata todas las animacions tween
func _matar_tweens() -> void:
	if tween_entrada != null and tween_entrada.is_running():
		tween_entrada.kill()
		
	if tween_salida != null and tween_salida.is_running():
		tween_salida.kill()
