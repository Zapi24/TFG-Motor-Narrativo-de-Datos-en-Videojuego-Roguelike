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
@export var velocidad_giro_anillo: float = 0.85

# Referencias para los nodos visuales
@onready var sombra: Sprite2D = $Sombra
@onready var visual: Node2D = $Visual
@onready var halo: Sprite2D = $Visual/Halo
@onready var anillo_roto: Node2D = $Visual/AnilloRoto
@onready var arco_a: Line2D = $Visual/AnilloRoto/ArcoA
@onready var arco_b: Line2D = $Visual/AnilloRoto/ArcoB
@onready var nucleo: Polygon2D = $Visual/Nucleo
@onready var centro_hueco: Polygon2D = $Visual/CentroHueco


# Definimos los atributos por defecto
var estado: Estado = Estado.REPOSO
var objetivo: Node2D = null
var velocidad_actual: float = 0.0
var tiempo_animacion: float = 0.0
var escala_base: float = 0.85 # Para gestionar el tamaño de la bola si esta contiene más experiencia
var escala_rebote: float = 1.0 # Para ir escalando el tamaño 
var escala_sombra_base: Vector2 = Vector2(0.55, 0.2)
var alfa_sombra_base: float = 0.45
var tween_rebote: Tween = null
var ya_recogido: bool = false


func _ready () -> void:
	# Desfase aleatorio para que los orbes no floten todos a la vez
	tiempo_animacion = randf() * TAU
	
	if sombra != null:
		escala_sombra_base = sombra.scale
		alfa_sombra_base = sombra.modulate.a
	
	_generar_anillo_roto()
	_actualizar_aspecto()
	
func inicializar(cantidad_exp: int) -> void:
	if cantidad_exp < 1:
		valor_exp = 1 # El valor mínimo de experiencia es 1
	else:
		valor_exp = cantidad_exp
		
	_actualizar_aspecto()	
	
func sumar_experiencia(cantidad: int) -> void:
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
	
	var factor_sombra: float = 1.0
	
	if estado == Estado.REPOSO:
		var offset_y: float = sin(tiempo_animacion * velocidad_flotacion) * amplitud_flotacion
		visual.position.y = offset_y
		visual.rotation = sin(tiempo_animacion * 2.0) * 0.1

		# Evitamos dividir entre 0 si amplitud_flotacion fuera 0
		var amplitud_segura: float = amplitud_flotacion
		if amplitud_segura < 0.01:
			amplitud_segura = 0.01
		factor_sombra = 1.0 + (offset_y / amplitud_segura) * 0.15
	else:
		# Cuando es atraido lo centramos y lo giramos hacia el protagonista
		var peso_suavizado: float = delta * 12.0
		if peso_suavizado > 1.0:
			peso_suavizado = 1.0

		visual.position = visual.position.lerp(Vector2.ZERO, peso_suavizado)
		visual.rotation = visual.rotation + (velocidad_giro_atraido * delta)
		factor_sombra = 0.8
	
	if sombra != null:
		sombra.scale = escala_sombra_base * (escala_base * escala_rebote * factor_sombra)

		var alfa_calculado: float = factor_sombra
		if alfa_calculado < 0.7:
			alfa_calculado = 0.7
		elif alfa_calculado > 1.15:
			alfa_calculado = 1.15
		sombra.modulate.a = alfa_sombra_base * alfa_calculado
		
	if anillo_roto != null and anillo_roto.visible == true:
		var mult_giro: float = 1.0
		if estado == Estado.ATRAIDO:
			mult_giro = 2.0
		anillo_roto.rotation = anillo_roto.rotation - (velocidad_giro_anillo * mult_giro * delta)

	if nucleo != null:
		if valor_exp < 5:
			var onda: float = sin(tiempo_animacion * 2.7) * sin(tiempo_animacion * 7.3)
			if onda > 0.75:
				nucleo.modulate.a = 0.78
			else:
				nucleo.modulate.a = 1.0
		else:
			nucleo.modulate.a = 1.0
		
func _physics_process(delta: float) -> void:
	if ya_recogido == true or estado != Estado.ATRAIDO:
		return
	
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
	if ya_recogido == true:
		return

	ya_recogido = true
	recogido.emit(valor_exp)
	queue_free()
	
# Genera las dos curvas del anillo alrededor del núcleo
func _generar_anillo_roto() -> void:
	if arco_a != null:
		arco_a.points = _crear_arco(11.5, deg_to_rad(-25.0), deg_to_rad(130.0), 10)
	if arco_b != null:
		arco_b.points = _crear_arco(11.0, deg_to_rad(165.0), deg_to_rad(305.0), 10)

func _crear_arco(radio: float, angulo_inicio: float, angulo_fin: float, segmentos: int) -> PackedVector2Array:
	var puntos: PackedVector2Array = PackedVector2Array()
	for i in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var angulo: float = lerpf(angulo_inicio, angulo_fin, t)
		puntos.append(Vector2(cos(angulo), sin(angulo)) * radio)
	return puntos
	
func _actualizar_aspecto() -> void:
	var color_tier: Color
	var mostrar_anillo: bool = false
	var color_hueco: Color = Color(0.086, 0.075, 0.122, 0.75) 

	if valor_exp >= 40:
		escala_base = 1.55
		color_tier = Color(0.910, 0.847, 0.659) 
		mostrar_anillo = true
		color_hueco = Color(1.0, 0.973, 0.902, 0.85) 
	elif valor_exp >= 15:
		escala_base = 1.32
		color_tier = Color(0.702, 0.588, 0.710) 
		mostrar_anillo = true
	elif valor_exp >= 5:
		escala_base = 1.08
		color_tier = Color(0.549, 0.651, 0.757) 
	else:
		escala_base = 0.85
		color_tier = Color(0.769, 0.804, 0.839) 

	if nucleo != null:
		nucleo.color = color_tier

	if centro_hueco != null:
		centro_hueco.color = color_hueco

	if halo != null:
		halo.modulate = Color(color_tier.r, color_tier.g, color_tier.b, 0.28)

	if anillo_roto != null:
		anillo_roto.visible = mostrar_anillo
		anillo_roto.modulate = Color(color_tier.r, color_tier.g, color_tier.b, 0.72)


func _reproducir_rebote_fusion() -> void:
	if tween_rebote != null:
		if tween_rebote.is_running():
			tween_rebote.kill()

	escala_rebote = 1.45
	tween_rebote = create_tween()
	tween_rebote.set_trans(Tween.TRANS_BACK)
	tween_rebote.set_ease(Tween.EASE_OUT)
	tween_rebote.tween_property(self, "escala_rebote", 1.0, 0.22)
	
		
	
	
