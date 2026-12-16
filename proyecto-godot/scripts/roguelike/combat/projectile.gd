# Controla todo lo que tiene que ver con proyectiles, trayectoria tiempo de vida e impacto
class_name BaseProjectile
extends Area2D

@onready var life_timer: Timer = $LifeTimer # Para que si el proyectil no choca con nada desaparezca pasado el timer

var direccion: Vector2 = Vector2.RIGHT
var velocidad: float = 450.0
var danio: float = 5.0
var area: float = 1.0
var perforaciones_restantes: int = 1
var enemigos_golpeados: Array[Node2D] = [] # Para ir guardando los enemigos que ese proyectil a golpeado
var ya_destruido: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	
	if life_timer != null:
		life_timer.timeout.connect(_destruir)
		
func inicializar(nueva_direccion: Vector2, nueva_velocidad: float, nuevo_danio: float, nueva_area: float = 1.0, perforacion: int = 1) -> void:
	
		direccion = nueva_direccion.normalized()
		velocidad = nueva_velocidad
		danio = nuevo_danio
		area = nueva_area
		
		if perforacion < 1:
			perforaciones_restantes = 1
		else:
			perforaciones_restantes = perforacion
		
		scale = Vector2(area, area) # Para el tamapo en x (ancho) e y (alto)
		rotation = direccion.angle() # Rotamos el proyectil para que apunte hacia donde avanza
		al_inicializar()

# Para el estilo de cada una de las subclases de los distintos proyectiles
func al_inicializar() -> void:
	pass # Lo sobrecargarán las clases hijas
		
func _physics_process(delta: float) -> void:
	if ya_destruido == true: # No tiene que seguir avanzando si ya es destruido
		return
	
	# Calculamos el avance en este frame y lo sumamos a su posicion actual
	var des: Vector2 = direccion * velocidad * delta
	global_position = global_position + des

func _on_body_entered(cuerpo: Node2D) -> void:
	if ya_destruido == true:
		return
	
	# Calculamos el daño a los enemigos
	if cuerpo.is_in_group("enemies"):
		# Para que no golpee al mismo enemigo en dos framse continuos con el mismo ataque, si ya ha sido golpeado antes lo ignoramos
		if cuerpo in enemigos_golpeados:
			return
			
		enemigos_golpeados.append(cuerpo)
		
		if cuerpo.has_method("recibir_danio"):
			cuerpo.recibir_danio(danio)
			
		perforaciones_restantes -= 1
		if perforaciones_restantes <= 0:
			_destruir() # Por si no puede perforar mas
		
	else:
		# Si choca contra un obstáculo se destruye al instante
		_destruir()
		
# Permite limpiar nuestro array de enemigos golpeados para projectiles con multiples ataques (boomeranj con ida y vuelta)
func reiniciar_impactos() -> void:
	enemigos_golpeados.clear()
	
func _destruir() -> void:
	if ya_destruido == true:
		return
	ya_destruido = true
	queue_free()

		
