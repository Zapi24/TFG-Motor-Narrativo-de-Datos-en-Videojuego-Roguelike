# Aqui gestionamos toda la logica e interfaz visual de la barra de vida situada abajo del personaje
class_name PlayerHealthBar
extends Control

enum TramoVida {
	SALUDABLE, # Cuando tenga > 75% de vida
	REDUCIDA, # Cuando tenga > 25% de vida y < 74% de vida
	CRITICA, # Cuando tenga < 25% de vida
}

# Solo referenciamos a player_stats para obtener la vida del jugador
@export_group("Referencias")
@export var player_stats: Node

# Variables sobre la posicion y geometia de la barra
@export_group("Geometria")
@export var offset_y: float = 45.0 # La separacion vertical con respecto al jugador
@export var tamano_barra: Vector2 = Vector2(65.0, 10.0) # Define el alto y el ancho de la barra
@export_range(0.1, 0.95, 0.01) var umbral_curacion: float = 0.75
@export_range(0.05, 0.5, 0.01) var umbral_critico: float = 0.25

# Para los colores de la barra
@export_group("Colores")
@export var color_saludable: Color = Color("e6e9ef") # Relleno ccon vida alta
@export var color_reducida: Color = Color("e8d8a8") # Relleno con vida intermedia
@export var color_critica: Color = Color("c26a6a") # Relleno con vida intermedia
@export var color_fondo: Color = Color(0.047, 0.039, 0.071, 0.88) # El fondo de la barra 
@export var color_borde: Color = Color("16131f") # EL color del contorno/borde
@export var color_rastro_danio: Color = Color(0.95, 0.88, 0.88, 0.78) # Para el contorno que va dejando al recibir daño

# Definimos las variables privadas de la clase:
var _ratio_actual: float = 1.0 # El procentaje de vida actual
var _ratio_rastro: float = 1.0 # EL procentaje del rastro que queda cuando recibe daño
var _color_actual: Color = Color("e6e9ef") # El color actual de la barra segun _ratio_actual
var _flash_curacion: float = 0.0 # Para la intensidad de un destello cuando recuperamos vida
var _pos_base: Vector2 = Vector2.ZERO # Guarda la pos incial que usamos como ref para colocar la barra

var _tramo_actual: TramoVida = TramoVida.SALUDABLE
var _inicializado: bool = false

# Para los bordes redondeados
var _estilo_borde: StyleBoxFlat
var _estilo_fondo: StyleBoxFlat
var _estilo_relleno: StyleBoxFlat

# Para las animaciones
var _tween_rastro: Tween = null
var _tween_color: Tween = null
var _tween_flash: Tween = null
var _tween_shake: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE # Para que no sea clicable
	focus_mode = Control.FOCUS_NONE # Tampoco por teclado
	z_as_relative = false
	z_index = 20 # Lo ponemos por delante del mapa 
	
	size = tamano_barra 
	pivot_offset = tamano_barra * 0.5 # Ponemos el punto de ref en el centro
	 
	_pos_base = Vector2(-tamano_barra.x * 0.5, offset_y) # POnemos la barra centrada abajo del pj
	position = _pos_base 
	
	_color_actual = color_saludable

	# Configuramos los estilos de los rectangulos con bordes redondeados
	_estilo_borde = StyleBoxFlat.new()
	_estilo_borde.bg_color = color_borde
	_estilo_borde.set_corner_radius_all(3)

	_estilo_fondo = StyleBoxFlat.new()
	_estilo_fondo.bg_color = color_fondo
	_estilo_fondo.set_corner_radius_all(2)

	_estilo_relleno = StyleBoxFlat.new()
	_estilo_relleno.set_corner_radius_all(2)

	# Por si no hemos asignado el player_stats
	if player_stats == null and get_parent() != null:
		player_stats = get_parent().get_node_or_null("PlayerStats")
	
	# Para sincronziar con el signal de el jugador cuando cambide de vida
	if player_stats != null and player_stats.has_signal("vida_cambiada"):
		player_stats.connect("vida_cambiada", Callable(self, "_on_vida_cambiada"))

	# Sincronizamos la vida inicial
	call_deferred("_sincronizar_estado_inicial")
	
func _draw() -> void:
	var rect_ext: Rect2 = Rect2(Vector2.ZERO, size)
	var rect_int: Rect2 = Rect2(Vector2(2, 2), size - Vector2(4, 4)) # Definimos el rectangulo interior, un pixel mas pequelo que el tam total por cada lao
	

	# Le pnemos el borde y el fondo
	draw_style_box(_estilo_borde, rect_ext)
	draw_style_box(_estilo_fondo, rect_int)

	
	# Para el rastro del daño
	if _ratio_rastro > _ratio_actual:
		var ancho_rastro: float = rect_int.size.x * _ratio_rastro

		_estilo_relleno.bg_color = color_rastro_danio
		draw_style_box(_estilo_relleno, Rect2(rect_int.position, Vector2(ancho_rastro, rect_int.size.y)))

	# Le metemos el relleno del color actual
	if _ratio_actual > 0.0:
		var ancho: float = rect_int.size.x * _ratio_actual
		
		_estilo_relleno.bg_color = _color_actual
		draw_style_box(_estilo_relleno, Rect2(rect_int.position, Vector2(ancho, rect_int.size.y)))
		
		# Le metemos el falsh cuando recuperamos la vida
		if _flash_curacion > 0.01:
			_estilo_relleno.bg_color = Color(1.0, 0.98, 0.92, _flash_curacion)
			draw_style_box(_estilo_relleno, Rect2(rect_int.position, Vector2(ancho, rect_int.size.y)))	


func _exit_tree() -> void:
	# Para detener las animaciones cuando eliminamos el nodo (para los 4 tween)
	if _tween_rastro != null:
		_tween_rastro.kill()

	if _tween_color != null:
		_tween_color.kill()

	if _tween_flash != null:
		_tween_flash.kill()

	if _tween_shake != null:
		_tween_shake.kill()

	# Desconectamos la señal
	if player_stats != null and is_instance_valid(player_stats):
		var conexion: Callable = Callable(self, "_on_vida_cambiada")

		if player_stats.is_connected("vida_cambiada", conexion):
			player_stats.disconnect("vida_cambiada", conexion)

# Para que quede sincronizado el estado inicial de la vida antes de dibujar
func _sincronizar_estado_inicial() -> void:
	if player_stats != null:
		_aplicar_vida(player_stats.get("vida_actual"),player_stats.get("vida_maxima"),false)
	else:
		_inicializado = true
		queue_redraw()

# Se ejecuta cada vez que se detecta el emit de la vida cambiada
func _on_vida_cambiada(vida_actual: float, vida_maxima: float) -> void:
	_aplicar_vida(vida_actual, vida_maxima, _inicializado)

# Le aplica el nuevo cambio de vida
func _aplicar_vida(vida_actual: float, vida_maxima: float, animar: bool) -> void:
	var nuevo_ratio: float = clampf(vida_actual / maxf(1.0, vida_maxima), 0.0, 1.0) # Calculamos el nuevo % de vida
	var ratio_anterior: float = _ratio_actual # Para saber si hemos subido o bajado de vida

	_ratio_actual = nuevo_ratio # Le metemos el nuevo porcentaje de vida

	var nuevo_tramo: TramoVida = _obtener_tramo(nuevo_ratio) # Vemos en que tramo de vida estamos
	var color_objetivo: Color = _color_para_tramo(nuevo_tramo) # De que color es ese nuevo tramo
	
	# POr si es la primera vez hay que inicializar
	if not animar:
		_inicializado = true
		_ratio_rastro = nuevo_ratio
		_tramo_actual = nuevo_tramo
		_color_actual = color_objetivo
		queue_redraw()
		return

	# Transicion del color cuando cambia el estado de vida
	if nuevo_tramo != _tramo_actual:
		_tramo_actual = nuevo_tramo

		if _tween_color != null:
			_tween_color.kill()

		_tween_color = create_tween()
		_tween_color.tween_method(_actualizar_color,_color_actual,color_objetivo,0.16)

	# Recibimos daño
	if nuevo_ratio < ratio_anterior:
		if _tween_rastro != null:
			_tween_rastro.kill()

		_tween_rastro = create_tween()
		_tween_rastro.tween_interval(0.10)
		_tween_rastro.tween_method(_actualizar_rastro,_ratio_rastro,nuevo_ratio,0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		_lanzar_micro_shake() # Le metemos una pequeña sacudida lateral 

	# Hemos recuperado vida
	else:
		if _tween_rastro != null:
			_tween_rastro.kill()

		_ratio_rastro = nuevo_ratio

		if (nuevo_ratio - ratio_anterior) >= 0.10:
			_lanzar_flash_curacion() # Lanzamos el brillo

	queue_redraw()

# Para obtener el nuevo tramo de vida en el que estamos y actualiar el estado
func _obtener_tramo(ratio: float) -> TramoVida:
	if ratio >= umbral_curacion:
		return TramoVida.SALUDABLE

	if ratio >= umbral_critico:
		return TramoVida.REDUCIDA

	return TramoVida.CRITICA

# Devolvemos el color del tramo de vida en el que nos encontremos
func _color_para_tramo(tramo: TramoVida) -> Color:
	match tramo:
		TramoVida.SALUDABLE:
			return color_saludable

		TramoVida.REDUCIDA:
			return color_reducida
		_:
			return color_critica


# Actualizamos las variables y solicitamos redibujar la barra
func _actualizar_color(valor: Color) -> void:
	_color_actual = valor
	queue_redraw()


func _actualizar_rastro(valor: float) -> void:
	_ratio_rastro = valor
	queue_redraw()


func _actualizar_flash(valor: float) -> void:
	_flash_curacion = valor
	queue_redraw()


func _lanzar_flash_curacion() -> void:
	if _tween_flash != null:
		_tween_flash.kill()

	_flash_curacion = 0.55

	_tween_flash = create_tween()
	_tween_flash.tween_method(_actualizar_flash,0.55,0.0,0.18)

func _lanzar_micro_shake() -> void:
	if _tween_shake != null:
		_tween_shake.kill()

	_tween_shake = create_tween()

	_tween_shake.tween_property(self, "position:x", _pos_base.x - 1.6, 0.03)
	_tween_shake.tween_property(self, "position:x", _pos_base.x + 1.4, 0.04)
	_tween_shake.tween_property(self, "position:x", _pos_base.x, 0.04)

	
