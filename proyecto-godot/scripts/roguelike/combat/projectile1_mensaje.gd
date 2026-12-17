# Proyectil específico del arma "Mensajes sin Enviar" 
# Envía palabras legibles en cualquier angulo como ataque
extends BaseProjectile

@export var palabras_posibles: Array[String] = [
	"quiero verte",
	"perdoname",
	"ojalá",
	"espérame",
	"lo siento",
	"¿por qué?",
	"no me entiendo"
]

@onready var label_texto: Label = $LabelTexto

func _ready() -> void:
	super._ready() # Ejecuta el ready de las clases padre
	if label_texto != null and not palabras_posibles.is_empty():
		label_texto.text = palabras_posibles.pick_random()

func al_inicializar() -> void:
	# Si el proyectil apunta hacia la izquierda giramos el label 180º para que no se lea boca abajo
	if label_texto != null:
		if absf(rotation) > PI * 0.5:
			label_texto.rotation = PI
		else:
			label_texto.rotation = 0.0
