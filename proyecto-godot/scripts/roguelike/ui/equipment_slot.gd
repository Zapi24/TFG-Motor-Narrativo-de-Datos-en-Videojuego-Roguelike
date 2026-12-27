# Se ecarga de gestionar un slot de arma o amuleto en el inventario de forma visual en el HUD
class_name EquipmentSlot
extends Panel

# TODO: PROVISIONAL, se muestra si no se carga el icono del objeto
const PALABRAS_IGNORADAS: Array[String] = ["de", "del", "sin", "la", "el", "los", "las", "y", "en", "a", "al", "con", "por", "para"]

# Constantes de los colores utilizados que van cambiando dinámicamente
const COLOR_FONDO_ARMA: Color = Color("151024")
const COLOR_FONDO_AMULETO: Color = Color("1a1226")
const COLOR_ACENTO_ARMA: Color = Color("8ca6c1")
const COLOR_ACENTO_AMULETO: Color = Color("b396b5")
const COLOR_ACENTO_MAX: Color = Color("e8d8a8") # Cuando el objeto esta al maximo

# Referencias a los nodos de la escena para acceder a ellos y modificarlos
@export_group("Nodos")
@export var rombo: Panel
@export var icono_rect: TextureRect
@export var iniciales_label: Label
@export var nivel_fondo: PanelContainer
@export var nivel_label: Label

# Para ir copiando el estilo de StyleBoxFlat de los nodos
var _estilo_caja: StyleBoxFlat = null
var _estilo_rombo: StyleBoxFlat = null
var _estilo_nivel: StyleBoxFlat = null

# Variables privadas para los colores de los elementos del fondo, el borde y el texto
var _fondo_vacio: Color
var _borde_vacio: Color
var _color_texto_base: Color

# Variables privadas para gestionar el estado interno del objeto que ocupa ese slot
var _id_actual: StringName = &""
var _nivel_actual: int = 0
var _color_borde_objetivo: Color
var _tween_anim: Tween = null

func _ready() -> void:
	# Obtenemos los estilos que ya hemos definido dentro de la interfaz de godot
	_estilo_caja = (get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	add_theme_stylebox_override(&"panel", _estilo_caja)
	
	_estilo_rombo = (rombo.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	rombo.add_theme_stylebox_override(&"panel", _estilo_rombo)

	_estilo_nivel = (nivel_fondo.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	nivel_fondo.add_theme_stylebox_override(&"panel", _estilo_nivel)
	
	# Leemos los colores 
	_fondo_vacio = _estilo_caja.bg_color
	_borde_vacio = _estilo_caja.border_color
	_color_borde_objetivo = _borde_vacio
	_color_texto_base = iniciales_label.get_theme_color(&"font_color")
	
	resized.connect(func(): pivot_offset = size * 0.5)
	pivot_offset = size * 0.5 # Ponemos el pivote en el centro del slot

# Matamos la animacion
func _exit_tree() -> void:
	if _tween_anim != null:
		_tween_anim.kill()
		
# Deja el estilo del contenedor vacío usando los colores obtenidos a partir del editor
func configurar_vacio(es_arma: bool) -> void:
	_id_actual = &""
	_nivel_actual = 0
	_color_borde_objetivo = _borde_vacio

	_estilo_caja.bg_color = _fondo_vacio
	_estilo_caja.border_color = _borde_vacio

	var acento_vacio: Color = COLOR_ACENTO_ARMA if es_arma else COLOR_ACENTO_AMULETO
	_estilo_rombo.bg_color = Color(acento_vacio.r, acento_vacio.g, acento_vacio.b, 0.08)
	_estilo_rombo.border_color = Color(acento_vacio.r, acento_vacio.g, acento_vacio.b, 0.14)

	icono_rect.visible = false
	iniciales_label.visible = false
	nivel_fondo.visible = false
	
# Obtiene los datos de un nodo arma y los pasamos al pintor
func configurar_arma(arma: Node, animar_cambios: bool) -> bool:
	if arma == null:
		configurar_vacio(true)
		return false

	var datos: Resource = arma.get("datos") as Resource
	var nivel: int = int(arma.get("nivel_actual")) if "nivel_actual" in arma else 1
	var nivel_max: int = int(datos.get("nivel_maximo")) if (datos != null and "nivel_maximo" in datos) else 5
	var nombre: String = _leer_nombre(datos, arma.name)
	var icono: Texture2D = datos.get("icono") as Texture2D if (datos != null and "icono" in datos) else null
	var id_nuevo: StringName = _leer_id(datos, StringName(arma.name))

	return _aplicar_equipo(id_nuevo, nombre, icono, nivel, nivel_max, true, animar_cambios)
	
# Lo mismo extrae los datos de unamuleto y los enciamos al pintor
func configurar_amuleto(datos: Resource, nivel: int, animar_cambios: bool) -> bool:
	if datos == null:
		configurar_vacio(false)
		return false

	var nivel_max: int = int(datos.get("nivel_maximo")) if "nivel_maximo" in datos else 5
	var nombre: String = _leer_nombre(datos, datos.resource_name)
	var icono: Texture2D = datos.get("icono") as Texture2D if "icono" in datos else null
	var id_nuevo: StringName = _leer_id(datos, StringName(datos.resource_path))

	return _aplicar_equipo(id_nuevo, nombre, icono, nivel, nivel_max, false, animar_cambios)

# Se encarga de pintar el slot con los datos y lanzar la animación si se ha generado un cambio
func _aplicar_equipo(id_nuevo: StringName,nombre: String,icono: Texture2D,nivel: int,nivel_max: int,es_arma: bool,animar_cambios: bool) -> bool:
	var cambio_detectado: bool = (id_nuevo != _id_actual) or (nivel != _nivel_actual)
	_id_actual = id_nuevo
	_nivel_actual = nivel

	var es_maximo: bool = nivel >= maxi(1, nivel_max)
	var acento: Color = COLOR_ACENTO_MAX if es_maximo else (COLOR_ACENTO_ARMA if es_arma else COLOR_ACENTO_AMULETO)
	_color_borde_objetivo = Color(acento.r, acento.g, acento.b, 0.88 if es_maximo else 0.78)

	_estilo_caja.bg_color = COLOR_FONDO_ARMA if es_arma else COLOR_FONDO_AMULETO
	_estilo_caja.border_color = _color_borde_objetivo
	_estilo_rombo.bg_color = Color(acento.r, acento.g, acento.b, 0.18 if es_maximo else 0.14)
	_estilo_rombo.border_color = Color(acento.r, acento.g, acento.b, 0.30)
	
	# TODO: PROVISIONAL Si el objeto tiene icono lo mostramos; si no, usamos las iniciales
	if icono != null:
		icono_rect.texture = icono
		icono_rect.visible = true
		iniciales_label.visible = false
	else:
		icono_rect.visible = false
		iniciales_label.text = _calcular_iniciales(nombre)
		iniciales_label.add_theme_color_override(&"font_color", COLOR_ACENTO_MAX if es_maximo else _color_texto_base)
		iniciales_label.visible = true

	nivel_label.text = str(maxi(1, nivel))
	nivel_label.add_theme_color_override(&"font_color", COLOR_ACENTO_MAX if es_maximo else _color_texto_base)
	_estilo_nivel.border_color = Color(acento.r, acento.g, acento.b, 0.65)
	nivel_fondo.visible = true

	if animar_cambios and cambio_detectado:
		_reproducir_golpe_cambio(acento)
		return true

	return false
	
# Crea una animación de glope y destello en el borde al equipar o subir de nivel
func _reproducir_golpe_cambio(acento: Color) -> void:
	if _tween_anim != null:
		_tween_anim.kill()

	scale = Vector2(1.12, 1.12)
	_estilo_caja.border_color = acento.lightened(0.45)

	_tween_anim = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_tween_anim.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween_anim.tween_property(_estilo_caja, "border_color", _color_borde_objetivo, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# Para leer el nombre del arma o el amuleto
func _leer_nombre(datos: Resource, fallback: String) -> String:
	if datos != null and "nombre" in datos:
		var nom: String = String(datos.get("nombre")).strip_edges()
		if not nom.is_empty():
			return nom
	return fallback.replace("_", " ").capitalize() if not fallback.is_empty() else "?"

# Para leer el id del arma o el amuleto
func _leer_id(datos: Resource, fallback: StringName) -> StringName:
	if datos != null:
		for clave in ["id_arma", "id_amuleto", "id_objeto", "id", "nombre"]:
			if clave in datos:
				var valor: String = String(datos.get(clave)).strip_edges()
				if not valor.is_empty():
					return StringName(valor)
		if not datos.resource_path.is_empty():
			return StringName(datos.resource_path)
	return fallback

# TODO: Provisional cuando tengamos los iconos lo quitamos
func _calcular_iniciales(texto: String) -> String:
	var partes: PackedStringArray = texto.strip_edges().split(" ", false)
	if partes.is_empty():
		return "?"

	var relevantes: Array[String] = []
	for parte in partes:
		if parte.to_lower() not in PALABRAS_IGNORADAS:
			relevantes.append(parte)

	if relevantes.is_empty():
		relevantes.append(partes[0])

	if relevantes.size() >= 2:
		return (relevantes[0].left(1) + relevantes[1].left(1)).to_upper()

	return relevantes[0].left(2).to_upper()
