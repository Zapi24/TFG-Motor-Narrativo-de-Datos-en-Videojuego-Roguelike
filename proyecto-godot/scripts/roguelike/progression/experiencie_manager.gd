# Gestiona la experiencia (Autoestima), el aumento progresivo de esta y las subidas de nivel
extends Node

signal exp_cambiada(exp_actual: int, exp_requerida: int, nivel: int)
signal nivel_subido(nuevo_nivel: int)

@export var exp_base: float = 10.0
@export var factor_crecimiento: float = 1.25
@export var recolector: PickupCollector 

var nivel: int = 1
var exp_actual: int = 0
var exp_requerida: int = 10
var exp_total: int = 0

func _ready() -> void:
	exp_requerida = _calcular_exp_requerida(nivel)
	_conectar_recolector()
	exp_cambiada.emit(exp_actual, exp_requerida, nivel)
	
func _conectar_recolector() -> void:
	if recolector == null:
		var jugador: Node = get_tree().get_first_node_in_group("player")
		if jugador != null:
			recolector = jugador.get_node_or_null("PickupArea") as PickupCollector

	if recolector == null:
		print("Aviso: ExperienceManager no encontró el nodo PickupArea") # DEPURACION
		return

	if recolector.experiencia_recogida.is_connected(sumar_exp) == false:
		recolector.experiencia_recogida.connect(sumar_exp)

func sumar_exp(cantidad: int) -> void:
	if cantidad <= 0:
		return

	exp_actual = exp_actual + cantidad
	exp_total = exp_total + cantidad

	# Por si un orbe fusionado muy grande sube varios niveles a la vez
	while exp_actual >= exp_requerida:
		exp_actual = exp_actual - exp_requerida
		nivel = nivel + 1
		exp_requerida = _calcular_exp_requerida(nivel)
		print("Subida de nivel -> Nivel ", nivel, " | Siguiente: ", exp_requerida, " | Total: ", exp_total) # DEPURACION
		nivel_subido.emit(nivel)

	print("EXP +", cantidad, " | Nivel ", nivel, ": ", exp_actual, "/", exp_requerida) # DEPURACION
	exp_cambiada.emit(exp_actual, exp_requerida, nivel)


func _calcular_exp_requerida(nivel_obj: int) -> int:
	var requerido: int = roundi(exp_base * pow(factor_crecimiento, float(nivel_obj - 1)))
	if requerido < 1:
		return 1
	return requerido
