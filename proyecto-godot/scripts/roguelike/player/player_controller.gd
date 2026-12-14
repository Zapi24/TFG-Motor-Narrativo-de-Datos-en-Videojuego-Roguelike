# Controla el desplazamiento en 8 direcciones y la orientación del asset del personaje 
extends CharacterBody2D

@export var velocidad: float = 250.0 # Para controlar la velocidad del personaje
@onready var sprite: Sprite2D = $Sprite2D



func _physics_process(_delta: float) -> void:
	# Leemos los inputs predefinidos para el movimiento (wasd y flechas)
	var direccion: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = direccion * velocidad # Cargamos la variable velocity de CharacterBody2D
	move_and_slide()

	# Para que de la vuelta horizontalmente el sprite
	if direccion.x != 0.0:
		sprite.flip_h = direccion.x < 0.0
