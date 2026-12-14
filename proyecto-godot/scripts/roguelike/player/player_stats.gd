# Para gestionar la salud, curacion, daño recibido etc del personaje
extends Node

signal vida_cambiada(vida_actual: float, vida_maxima: float)
signal ha_muerto

@export var vida_maxima: float = 100.0
@export var duracion_invulnerabilidad: float = 0.3 # Periodo de tiempo sin poder recibir daño tras recibir daño

@export var sprite: Sprite2D
@export var hurtbox: Area2D
@export var timer_invulnerabilidad: Timer

var vida_actual: float = 0.0
var es_invulnerable: bool = false
var esta_muerto: bool = false
var tween_parpadeo: Tween = null

func _ready() -> void:
	vida_actual = vida_maxima # Empezamos con toda la vida
	vida_cambiada.emit(vida_actual, vida_maxima)

	if timer_invulnerabilidad != null:
		timer_invulnerabilidad.wait_time = duracion_invulnerabilidad # Establecemos el tiempo al timer
		timer_invulnerabilidad.one_shot = true # Es de un solo uso al activarse
		timer_invulnerabilidad.timeout.connect(_on_timer_invulnerabilidad_timeout)

	if hurtbox != null:
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)

func _on_hurtbox_body_entered(cuerpo: Node2D) -> void:
	# NO recibe daño si esta en cooldawn o esta muerto
	if es_invulnerable or esta_muerto:
		return

	if cuerpo.is_in_group("enemies"):
		var danio_crudo: Variant = cuerpo.get("danio_contacto")
		var danio: float = float(danio_crudo) if danio_crudo != null else 5.0 # Si no recibe daño le quitamos 5
		recibir_danio(danio)

func recibir_danio(cantidad: float) -> void:
	if es_invulnerable or esta_muerto or cantidad <= 0.0:
		return

	vida_actual = maxf(0.0, vida_actual - cantidad)
	vida_cambiada.emit(vida_actual, vida_maxima)
	print("Daño recibido: -", cantidad, " | Vida actual: ", vida_actual, "/", vida_maxima)

	if vida_actual <= 0.0:
		morir()
		return

	_activar_invulnerabilidad()

func curar(cantidad: float) -> void:
	if esta_muerto or cantidad <= 0.0:
		return

	vida_actual = minf(vida_maxima, vida_actual + cantidad)
	vida_cambiada.emit(vida_actual, vida_maxima)

func _activar_invulnerabilidad() -> void:
	es_invulnerable = true

	if timer_invulnerabilidad != null:
		timer_invulnerabilidad.start(duracion_invulnerabilidad)

	if sprite != null:
		if tween_parpadeo != null and tween_parpadeo.is_running():
			tween_parpadeo.kill()

		tween_parpadeo = create_tween().set_loops()
		tween_parpadeo.tween_property(sprite, "modulate:a", 0.3, 0.08)
		tween_parpadeo.tween_property(sprite, "modulate:a", 1.0, 0.08)

func _on_timer_invulnerabilidad_timeout() -> void:
	es_invulnerable = false

	if tween_parpadeo != null and tween_parpadeo.is_running():
		tween_parpadeo.kill()

	if sprite != null:
		sprite.modulate.a = 1.0

	# Si un enemigo sigue pegado al terminar la invulnerabilidad, vuelve a aplicar daño
	if hurtbox != null and not esta_muerto:
		for cuerpo: Node2D in hurtbox.get_overlapping_bodies():
			if cuerpo.is_in_group("enemies"):
				var danio_crudo: Variant = cuerpo.get("danio_contacto")
				var danio: float = float(danio_crudo) if danio_crudo != null else 5.0
				recibir_danio(danio)
				break

func morir() -> void:
	esta_muerto = true
	print("Protagonista muerto (señal ha_muerto emitida)")
	ha_muerto.emit()
