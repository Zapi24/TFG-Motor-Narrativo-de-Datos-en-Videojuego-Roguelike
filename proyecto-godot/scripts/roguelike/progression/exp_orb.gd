# COntrola el comportamiento, el aspecto, la fusión y la atracción de los Orbes de Autoestima (Experiencia)
class_name ExpOrb
extends Area2D

# Para ir avisando de cuando se recoja autoestima (exp)
signal recogido(cantidad_exp: int)

enum Estado {REPOSO, ATRAIDO} # Los dos estados posibles de la bolas de autoestima

@export var valor_exp: int = 1

# Grupo para gestionar la atraccion del protagonista al recoger las volar
@export_group("Atracción")
@export var velocidad_retroceso :float = -60.0  # Pequeño retroceso inicial que comienza la recogida de la experiencia
@export var aceleracion_atraccion: float = 1100.0 
@export var velocidad_atraccion_max: float = 550.0
@export var distancia_recogida: float = 18.0 # Distancia a partir de la cual podemos recoger las esferas	

# Grupo para gestionar la animación al recoger bolas
@export_group("Animación")
@export var amplitud_flotacion: float = 2.5
@export var velocidad_flotacion: float = 3.2
@export var velocidad_giro_atraido: float = 7.0

@onready var visual: Node2D = $Visual
@onready var halo: Sprite2D = $Visual/Halo
@onready var nucleo: Polygon2D = $Visual/Nucleo

# Definimos los atributos por defecto
var estado: Estado = Estado.REPOSO
var objetivo: Node2D = null
var velocidad_actual: float = 0.0
var tiempo_animacion: float = 0.0
var escala_base: float = 0.85 # Para gestionar el tamaño de la bola si esta contiene más experiencia
var escala_rebote: float = 1.0 # Para ir escalando el tamaño 
var tween_rebote: Tween = null
var ya_recogido: bool = false

func ready () -> void:
	# Desfase aleatorio para que los orbes no floten todos a la vez
	tiempo_animacion = randf() * TAU
	_actualizar_aspecto()
	
func inicializar(cantidad_exp: float) -> void:
	if cantidad_exp < 1:
		valor_exp = 1 # El valor mínimo de experiencia es 1
	else:
		valor_exp = cantidad_exp
		
	_actualizar_aspecto()	
	
func sumar_experiencia(cantidad: float) -> void:
	if ya_recogido == true or cantidad <= 0: # No hace falta sumarlo si ya se ha recodigo o simplemente la cantidad es nula
		return
		
	valor_exp = valor_exp + cantidad
	_actualizar_aspecto()
	_reproducir_rebote_fusion()
	
func esta_en_reposo() -> bool:
	if estado == Estado.REPOSO and ya_recogido == false:
		return true
	else:
		return false
		
func atraer(nuevo_objetivo: Node2D) -> void:
	if ya_recogido == true or nuevo_objetivo == null or estado == Estado.ATRAIDO: # SI ha sido recogido, no hay objetivo o ya esta atraido no lo atraemos
		return 
	
	estado = Estado.ATRAIDO
	objetivo = nuevo_objetivo
	velocidad_actual = velocidad_retroceso

func _process(delta: float) -> void:
	if ya_recogido == true or visual == null:
		return 
		
	tiempo_animacion = tiempo_animacion + delta
	
	# Pulso suave combinado con el posible rebote al fusionarse con otro orbe
	var pulso: float = 1.0 + sin(tiempo_animacion * 4.0) * 0.06
	var escala_final: float = escala_base * pulso * escala_rebote
	visual.scale = Vector2(escala_final, escala_final)
	
	if estado == Estado.REPOSO:
		visual.position.y = sin(tiempo_animacion * velocidad_flotacion) * amplitud_flotacion
		visual.rotation = sin(tiempo_animacion * 2.0) * 0.1
	else:
		# Cuando es atraido lo centramos y lo giramos hacia el protagonista
		var peso_suavizado: float = delta * 12.0
		if peso_suavizado > 1.0:
			peso_suavizado = 1.0

		visual.position = visual.position.lerp(Vector2.ZERO, peso_suavizado)
		visual.rotation = visual.rotation + (velocidad_giro_atraido * delta)
		
func _physics_process(delta: float) -> void:
	if ya_recogido == true or estado != Estado.ATRAIDO:
		true
	
	if objetivo == null or is_instance_valid(objetivo) == false:
		estado = Estado.REPOSO
		objetivo = null
		return
		
	# Aceleramos poco a poco sin superar la velocidad max
	velocidad_actual = velocidad_actual + (aceleracion_atraccion * delta)
	
	if velocidad_actual > velocidad_atraccion_max:
		velocidad_actual = velocidad_atraccion_max # Para no superar la velocidad maxima
		
	var distancia: float = global_position.distance_to(objetivo.global_position)
	var distancia_paso: float = velocidad_actual * delta
	
	# Evita que el orbe se pase de largo si va muy rapido xd
	if velocidad_actual > 0.0:
		if distancia <= distancia_recogida or distancia <= distancia_paso:
			_completar_recogida()
			return
	# Vamos actualizando su posicion
	if distancia > 0.001:
		var direccion: Vector2 = global_position.direction_to(objetivo.global_position)
		global_position = global_position + (direccion * distancia_paso)
		
func _completar_recogida() -> void:
	var color_tier: Color 
	
	# Definimos los distintos colores según el valor de experiencia
	if valor_exp >= 40:
		escala_base = 1.6
		color_tier = Color(1.0, 0.93, 0.42) 
	elif valor_exp >= 15:
		escala_base = 1.35
		color_tier = Color(0.92, 0.62, 0.88) 
	elif valor_exp >= 5:
		escala_base = 1.1
		color_tier = Color(1.0, 0.84, 0.52) 
	else:
		escala_base = 0.85
		color_tier = Color(0.82, 0.93, 1.0) 
		
	if nucleo != null:
		nucleo.color = color_tier
		
	if halo != null:
		halo.modulate = Color(color_tier.r, color_tier.g, color_tier.b, 0.45)
		
func _reproducir_rebote_fusion() -> void:
	if tween_rebote != null:
		if tween_rebote.is_running():
			tween_rebote.kill()

	escala_rebote = 1.45
	tween_rebote = create_tween()
	tween_rebote.set_trans(Tween.TRANS_BACK)
	tween_rebote.set_ease(Tween.EASE_OUT)
	tween_rebote.tween_property(self, "escala_rebote", 1.0, 0.22)
	
		
	
	
