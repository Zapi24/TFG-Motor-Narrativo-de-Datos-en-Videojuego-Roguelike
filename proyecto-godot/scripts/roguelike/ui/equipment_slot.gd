# Se ecarga de gestionar un slot de arma o amuleto en el inventario de forma visual en el HUD
class_name EquipmentSlot
extends Panel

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
