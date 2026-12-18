# Para definir los datos estadisticas y compatibilidades de los amuletos pasivos dentro del .tres

class_name ItemData
extends Resource

enum TipoStat {
	VELOCIDAD_MOVIMIENTO,       # valor_por_nivel: 0.10 = +10%
	REGENERACION_HP,            # valor_por_nivel: 0.8 = +0.8 HP/seg
	REDUCCION_COOLDOWN,         # valor_por_nivel: 0.08 = -8% cooldown
	RANGO_RECOGIDA,             # valor_por_nivel: 0.25 = +25% radio del imán
	VIDA_MAXIMA,                # valor_por_nivel: 20.0 = +20 HP máx.
	DANIO_GLOBAL,               # valor_por_nivel: 0.12 = +12% daño
	AREA_GLOBAL,                # valor_por_nivel: 0.12 = +12% área/radio (condicional)
	VELOCIDAD_PROYECTIL_GLOBAL, # valor_por_nivel: 0.15 = +15% velocidad (condicional)
	CANTIDAD_GLOBAL,            # valor_por_nivel: 1.0 = +1 proyectil/carga (condicional)
	DURACION_GLOBAL             # valor_por_nivel: 0.5 = +0.5 s persistencia (condicional)
}

@export_group("Identidad")

@export_group("Identidad")
@export var id_objeto: StringName = &""
@export var nombre: String = ""
@export_multiline var descripcion: String = ""
@export var icono: Texture2D

@export_group("Efecto")
@export var tipo_stat: TipoStat = TipoStat.VELOCIDAD_MOVIMIENTO
@export var valor_por_nivel: float = 0.1
@export var nivel_maximo: int = 5
# Si queda vacío (&""), el amuleto es universal (valido para todas las mejoras).
# Si indica una etiqueta (ej. &"area"), solo sale si alguna arma equipada la incluye en mejoras_disponibles.
@export var requiere_mejora_arma: StringName = &""
