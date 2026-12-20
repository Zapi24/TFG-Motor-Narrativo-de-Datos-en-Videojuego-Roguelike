# Diseña una de las cartas seleccionables dentro del menú de subida de niveles
class_name LevelUpCard
extends Control

signal carta_hover(indice: int)
signal carta_clicada(indice: int)

const COLOR_FONDO_ACTIVA: Color = Color(0.090, 0.075, 0.130, 0.98)
const COLOR_FONDO_INACTIVA: Color = Color(0.060, 0.052, 0.088, 0.96)
const COLOR_SOMBRA: Color = Color(0.020, 0.012, 0.032, 0.94)
const COLOR_TEXTO: Color = Color(0.84, 0.87, 0.90, 1.0)
const COLOR_TEXTO_SUAVE: Color = Color(0.769, 0.804, 0.839, 0.72)
const COLOR_OSCURO_TAB: Color = Color(0.047, 0.039, 0.071, 1.0)

# Para configurar resoluciones y tamaños
@export var tamano: Vector2 = Vector2(266.0, 396.0)
@export var elevacion_activa: float = -20.0
@export var elevacion_inactiva: float = 4.0
@export var escala_activa: float = 1.06
@export var escala_inactiva: float = 0.98


# Para las referencias con los elementos de la interfaz
@onready var visual: Control = $Visual
@onready var sombra: Panel = $Visual/Sombra
@onready var marco: Panel = $Visual/MarcoFantasma
@onready var fondo: Panel = $Visual/Fondo
@onready var solapa: PanelContainer = $Visual/SolapaTipo
@onready var txt_tipo: Label = $Visual/SolapaTipo/EtiquetaTipo
@onready var txt_indice: Label = $Visual/Indice
@onready var contenido: VBoxContainer = $Visual/Contenido
@onready var emblema: Control = $Visual/Contenido/Emblema
@onready var rombo_ext: Panel = $Visual/Contenido/Emblema/RomboExterno
@onready var rombo_int: Panel = $Visual/Contenido/Emblema/RomboInterno
@onready var icono_rect: TextureRect = $Visual/Contenido/Emblema/Icono
@onready var txt_titulo: Label = $Visual/Contenido/Titulo
@onready var txt_nivel: Label = $Visual/Contenido/Nivel
@onready var separador: ColorRect = $Visual/Contenido/Separador
@onready var txt_efecto: Label = $Visual/Contenido/Efecto
@onready var txt_desc: Label = $Visual/Contenido/Descripcion
@onready var btn_click: Button = $AreaClick

var datos: Dictionary = {}
var indice: int = 0
var color_acento: Color = Color(0.769, 0.804, 0.839, 1.0)
var angulo_base: float = 0.0

var seleccionada: bool = false
var confirmando: bool = false
var tiempo_flote: float = 0.0

var y_obj: float = 4.0
var y_entrada: float = 0.0
var y_confirmar: float = 0.0
var escala_obj: Vector2 = Vector2.ONE
var rot_obj: float = 0.0

var tween_anim: Tween = null
var lista: bool = false

func _ready() -> void:
	_ignorar_raton(visual)  # Desactuva el ratón para que no bloquee el botón invisibñe
	_preparar_geometria() # Parta colocar con las dimensiones correctas los distintos elementos de la carta
	_preparar_click() # COnfigura el botón invisible que detecta el click y el ratón
	_aplicar_negrita() # Para aplicar negrita al texto y resaltarlo

	if emblema.resized.is_connected(_centrar_emblema) == false:
		emblema.resized.connect(_centrar_emblema)
		
	_centrar_emblema.call_deferred()
	
func _ignorar_raton(nodo: Node) -> void:
	# Si el nodo es un nodo de Interfaz
	if nodo is Control:
		(nodo as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE # Para ignorar los click y el hover del ratón
		
	for hijo in nodo.get_children(): # Se lo aplicacmos aa todos los elementos de la interfaz
		_ignorar_raton(hijo)

# Define posiciones y estilos base	
func _preparar_geometria() -> void:
	# Reservamos el espacio con unas proporciones minimas de: Vector2(266.0, 396.0)
	custom_minimum_size = tamano
	size = tamano
		
	visual.position = Vector2.ZERO
	visual.size = tamano
	visual.pivot_offset = tamano * 0.5

	# Le metemos una sombra coon StyleBoxFlat
	sombra.position = Vector2(7.0, 9.0)
	sombra.size = tamano
	sombra.add_theme_stylebox_override("panel", _crear_estilo(COLOR_SOMBRA, Color.TRANSPARENT, 0, 2))

	# Le metemos 4 píxeles mas grande por cada lado y lo inclinamos 2.8º para crear el marco dobe
	marco.position = Vector2(-4.0, -4.0)
	marco.size = tamano + Vector2(8.0, 8.0)
	marco.pivot_offset = marco.size * 0.5
	marco.rotation_degrees = 2.8

	fondo.position = Vector2.ZERO
	fondo.size = tamano

	# La desplazamos y la inclinamos
	solapa.position = Vector2(-10.0, -14.0)
	solapa.rotation_degrees = -1.6

	# Definimos el estilo del texto com posicion tamaño etc
	txt_indice.position = Vector2(tamano.x - 62.0, 16.0)
	txt_indice.size = Vector2(44.0, 28.0)
	txt_indice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	txt_indice.add_theme_font_size_override("font_size", 18)

	contenido.position = Vector2(24.0, 48.0)
	contenido.size = Vector2(tamano.x - 48.0, tamano.y - 70.0)
	contenido.add_theme_constant_override("separation", 10)

	emblema.custom_minimum_size = Vector2(0.0, 118.0)

	icono_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	# Para el titulo
	txt_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_titulo.add_theme_font_size_override("font_size", 22)

	txt_nivel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt_nivel.add_theme_font_size_override("font_size", 16)
	
	# Le metemos un espacio
	separador.custom_minimum_size = Vector2(0.0, 1.0)

	# Para el texto explicando el efecto
	txt_efecto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt_efecto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_efecto.add_theme_font_size_override("font_size", 16)

	# Para el texto de la descripción
	txt_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	txt_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	txt_desc.add_theme_font_size_override("font_size", 13)

	txt_tipo.add_theme_font_size_override("font_size", 15)

	lista = true # Para avisar en el _process d que ya puede animar la carta

# Posiciona los rombos y el icono en el centro de el emblema (carta)
func _centrar_emblema() -> void:
	var centro: Vector2 = emblema.size * 0.5 # Obtenemos el punto central

	#Obtenemos ambois rombos (cuadrados Panel girados 45º)
	rombo_ext.size = Vector2(74.0, 74.0)
	rombo_ext.pivot_offset = Vector2(37.0, 37.0)
	rombo_ext.position = centro - Vector2(37.0, 37.0)
	rombo_ext.rotation_degrees = 45.0

	rombo_int.size = Vector2(54.0, 54.0)
	rombo_int.pivot_offset = Vector2(27.0, 27.0)
	rombo_int.position = centro - Vector2(27.0, 27.0)
	rombo_int.rotation_degrees = 45.0

	# Lo centramos igual pero sin girarlo
	icono_rect.size = Vector2(58.0, 58.0)
	icono_rect.position = centro - Vector2(29.0, 29.0)

# Convertimos el nodo Button en detectable
func _preparar_click() -> void:
	# EL botón ocupará el 100% de la carta
	btn_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn_click.focus_mode = Control.FOCUS_NONE
	btn_click.mouse_filter = Control.MOUSE_FILTER_STOP # Para que detecte el ratón
	btn_click.flat = true

	# Quitan el diseño de StyleBoxEmpty que viene por defecto de el botón en todos su estados
	var vacio: StyleBoxEmpty = StyleBoxEmpty.new()
	btn_click.add_theme_stylebox_override("normal", vacio)
	btn_click.add_theme_stylebox_override("hover", vacio)
	btn_click.add_theme_stylebox_override("pressed", vacio)
	btn_click.add_theme_stylebox_override("focus", vacio)
	btn_click.add_theme_stylebox_override("disabled", vacio)

	# Lo conectamos con sus señales
	btn_click.mouse_entered.connect(_on_mouse_entered)
	btn_click.pressed.connect(_on_pressed)

# Para aplciar a los 3 tipos de texto distitnos grados de negrita,
func _aplicar_negrita() -> void:
	_engrosar(txt_tipo, 0.55)
	_engrosar(txt_indice, 0.35)
	_engrosar(txt_titulo, 0.25)


func _engrosar(lbl: Label, fuerza: float) -> void:
	var fuente: Font = lbl.get_theme_font("font") # Obtenemos la fuiente del texto
	
	if fuente == null:
		return
	# La variaciond efuente engrosa (aplica negrita) a nuestro texto
	var var_fuente: FontVariation = FontVariation.new()
	var_fuente.base_font = fuente
	var_fuente.variation_embolden = fuerza
	
	lbl.add_theme_font_override("font", var_fuente) # Le aplicamos el efecto a nuestro Label

# Rellena nuestra carta con los datos que encontramos dentro del diccionario (icono, titulo, nivel, efecto, descripcion y color de acento)
func configurar(opcion: Dictionary, idx: int, angulo_grados: float) -> void:
	datos = opcion
	indice = idx
	angulo_base = angulo_grados
	
	# Vamos obteniendo los distintos valores de el diccionario
	
	# Leemos el color de acentro
	color_acento = opcion.get("color_acento", COLOR_TEXTO) as Color
	
	txt_tipo.text = str(opcion.get("etiqueta", "")).to_upper()
	txt_indice.text = "%02d" % (idx + 1)

	# Obtenemos el icono
	var icono: Texture2D = opcion.get("icono", null) as Texture2D
	if icono != null:
		icono_rect.texture = icono
		icono_rect.visible = true
		
	else: # El icono puede ser null
		
		icono_rect.texture = null
		icono_rect.visible = false

	# Obtenemos el texto del titulo
	txt_titulo.text = str(opcion.get("titulo", ""))

	# Obtenemos el nivel si tuviese
	var nivel: String = str(opcion.get("nivel_texto", ""))
	txt_nivel.text = nivel
	
	if nivel.is_empty():
		txt_nivel.visible = false
	else:
		txt_nivel.visible = true
	
	# Obtenemos el efecto
	var efecto: String = str(opcion.get("efecto", ""))
	txt_efecto.text = efecto
	
	if efecto.is_empty():
		txt_efecto.visible = false
	else:
		txt_efecto.visible = true

	# Obtenemos al descripcion
	var desc: String = str(opcion.get("descripcion", ""))
	txt_desc.text = desc
	if desc.is_empty():
		txt_desc.visible = false
	else:
		txt_desc.visible = true

	set_seleccionada(false, true) # Por defecto esta en estado inactivo
	solapa.reset_size() # forzamos al Panel container a reajustar su ancho con el texto


# Para cambiar el estado logico de seleccionar/deseleccionar una cara
func set_seleccionada(activa: bool, inmediato: bool = false) -> void:
	seleccionada = activa
	confirmando = false

	# Estilo cuando esta activa
	if activa == true:
		z_index = 10 # La elevamos con respecto al resto de ccartas
		y_obj = elevacion_activa
		escala_obj = Vector2(escala_activa, escala_activa) # La escalamos
		rot_obj = 0.0 # La ponemso recta
		sombra.position = Vector2(11.0, 14.0) # Separamos la sombra para dar mas altura
		
	# Estilo cuando esta desactivada
	else:
		z_index = 0
		y_obj = elevacion_inactiva
		escala_obj = Vector2(escala_inactiva, escala_inactiva)
		rot_obj = deg_to_rad(angulo_base) # Angulo inclinado base
		sombra.position = Vector2(7.0, 9.0)

	_actualizar_estilos(activa) # Actualizamos los estilos 

	# Aplica la posicion/escala/rotacion de golpe sin esperar el suavizado de _process
	if inmediato == true and lista == true: 
		visual.position.y = y_obj + y_entrada
		visual.scale = escala_obj
		visual.rotation = rot_obj

# Para actualizar los estilos de la carta cuando este activa		
func _actualizar_estilos(activa: bool) -> void:
	var brillo: Color = color_acento.lightened(0.50) # un color con más brillo

	# Cuando este activa:
	if activa == true:
		fondo.add_theme_stylebox_override("panel", _crear_estilo(COLOR_FONDO_ACTIVA, brillo, 2, 2))
		marco.add_theme_stylebox_override("panel", _crear_estilo(Color(brillo.r, brillo.g, brillo.b, 0.88), brillo, 1, 2))
		marco.visible = true

		var estilo_tab: StyleBoxFlat = _crear_estilo(brillo, brillo, 0, 1)
		estilo_tab.skew = Vector2(0.18, 0.0)
		estilo_tab.set_content_margin_all(5)
		estilo_tab.content_margin_left = 14
		estilo_tab.content_margin_right = 14
		solapa.add_theme_stylebox_override("panel", estilo_tab)
		txt_tipo.add_theme_color_override("font_color", COLOR_OSCURO_TAB)

		txt_indice.add_theme_color_override("font_color", color_acento)
		txt_titulo.add_theme_color_override("font_color", COLOR_TEXTO)
		txt_nivel.add_theme_color_override("font_color", color_acento.lightened(0.25))
		separador.color = Color(color_acento.r, color_acento.g, color_acento.b, 0.65)
		txt_efecto.add_theme_color_override("font_color", color_acento.lightened(0.20))
		txt_desc.add_theme_color_override("font_color", COLOR_TEXTO_SUAVE)

		rombo_ext.add_theme_stylebox_override("panel", _crear_estilo(Color(color_acento.r, color_acento.g, color_acento.b, 0.14), color_acento, 2, 1))
		rombo_int.add_theme_stylebox_override("panel", _crear_estilo(Color(color_acento.r, color_acento.g, color_acento.b, 0.06), Color(brillo.r, brillo.g, brillo.b, 0.55), 1, 1))
		visual.modulate = Color(1.0, 1.0, 1.0, 1.0)
		
	# Cuando no esta activa
	else:
		var borde_suave: Color = Color(color_acento.r, color_acento.g, color_acento.b, 0.42)
		fondo.add_theme_stylebox_override("panel", _crear_estilo(COLOR_FONDO_INACTIVA, borde_suave, 2, 2))
		marco.visible = false

		var estilo_tab: StyleBoxFlat = _crear_estilo(Color(0.08, 0.07, 0.12, 0.98), borde_suave, 1, 1)
		estilo_tab.skew = Vector2(0.18, 0.0)
		estilo_tab.set_content_margin_all(5)
		estilo_tab.content_margin_left = 14
		estilo_tab.content_margin_right = 14
		solapa.add_theme_stylebox_override("panel", estilo_tab)
		txt_tipo.add_theme_color_override("font_color", color_acento)

		txt_indice.add_theme_color_override("font_color", Color(color_acento.r, color_acento.g, color_acento.b, 0.65))
		txt_titulo.add_theme_color_override("font_color", Color(COLOR_TEXTO.r, COLOR_TEXTO.g, COLOR_TEXTO.b, 0.88))
		txt_nivel.add_theme_color_override("font_color", color_acento)
		separador.color = Color(color_acento.r, color_acento.g, color_acento.b, 0.30)
		txt_efecto.add_theme_color_override("font_color", color_acento)
		txt_desc.add_theme_color_override("font_color", Color(COLOR_TEXTO_SUAVE.r, COLOR_TEXTO_SUAVE.g, COLOR_TEXTO_SUAVE.b, 0.58))

		rombo_ext.add_theme_stylebox_override("panel", _crear_estilo(Color(color_acento.r, color_acento.g, color_acento.b, 0.06), Color(color_acento.r, color_acento.g, color_acento.b, 0.55), 1, 1))
		rombo_int.add_theme_stylebox_override("panel", _crear_estilo(Color.TRANSPARENT, Color(color_acento.r, color_acento.g, color_acento.b, 0.25), 1, 1))
		visual.modulate = Color(0.84, 0.84, 0.88, 1.0)

# Funcion auxiliar que devueklve un StyleBoxFlat en forma rectangula con los parametros especificados (para no repetir tanto codigo)

func _crear_estilo(color_fondo: Color, color_borde: Color, grosor_borde: int, radio: int) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	
	estilo.bg_color = color_fondo
	estilo.border_color = color_borde
	estilo.set_border_width_all(grosor_borde)
	estilo.set_corner_radius_all(radio)
	
	return estilo

# Para gestioanr las animaciones
func _process(delta: float) -> void:
	if lista == false:
		return

	var factor: float = 1.0 - exp(-14.0 * delta)
	if factor < 0.0:
		factor = 0.0
		
	elif factor > 1.0:
		factor = 1.0

	var y_meta: float = y_obj + y_entrada + y_confirmar

	# Si selecciona hacemos que flote con una pequeña oscilación
	if seleccionada == true and confirmando == false:
		tiempo_flote = tiempo_flote + delta
		y_meta = y_meta + (sin(tiempo_flote * 2.6) * 2.5)

	visual.position.y = lerpf(visual.position.y, y_meta, factor)
	visual.scale = visual.scale.lerp(escala_obj, factor)
	visual.rotation = lerpf(visual.rotation, rot_obj, factor)

# Efecto de aparicion escalonada cuando se abre el menú de Subida de nivel
func animar_entrada(retraso: float) -> void:
	_matar_tween()
	# Empieza transparente y más abajo
	modulate.a = 0.0
	y_entrada = 55.0
	y_confirmar = 0.0
	visual.position.y = y_obj + y_entrada

	tween_anim = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	
	# Hacemos que la opacidad y el desplazamiento ocurran a la vez
	tween_anim.tween_property(self, "modulate:a", 1.0, 0.22).set_delay(retraso).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_anim.tween_property(self, "y_entrada", 0.0, 0.30).set_delay(retraso).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

# Crea un efecto de destello y salto cuando el jugador elige esa carta
func animar_confirmacion() -> void:
	_matar_tween()
	confirmando = true
	z_index = 20 # La agranda un poco más
	escala_obj = Vector2(1.10, 1.10) # La sube un poco 
	
	# Le ponemos un borde blanco
	y_confirmar = -14.0
	fondo.add_theme_stylebox_override("panel", _crear_estilo(COLOR_FONDO_ACTIVA, Color(0.95, 0.96, 0.98, 1.0), 3, 2))

	# Animamos un pequeño flash
	tween_anim = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_anim.tween_property(self, "modulate", Color(1.22, 1.22, 1.26, 1.0), 0.08)
	tween_anim.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.12)

# Desvanece y hunde las cartas que no fueron elegidas
func animar_descarte() -> void:
	_matar_tween()
	confirmando = true
	y_confirmar = 32.0
	tween_anim = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_anim.tween_property(self, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

# PPara cerrar cualquier animación antes de lanzar otras
func _matar_tween() -> void:
	if tween_anim != null and tween_anim.is_running():
		tween_anim.kill()

# Para emitir los efectos del ratón según el valor de la carta seleccionada
func _on_mouse_entered() -> void:
	carta_hover.emit(indice)
	
func _on_pressed() -> void:
	carta_clicada.emit(indice)
