# Para definir las estadísticas base, escenas y recetas de fusiones entre armas
class_name WeaponData
extends Resource

# Grupo relacionado con los atributos principales del arma
@export_group("Identidad") 
@export var id_arma: StringName = &"" # Id único del arma
@export var nombre: String = "" # Nombre del arma que el jugador verá en pantalla
@export_multiline var descripcion: String = "" # Texto explicativo del arma
@export var icono: Texture2D # Sprite del arma (icono)

# Grupo de escenas para las armas y proyectiles
@export_group("Escenas")
@export var escena_arma: PackedScene # Escena del arma que se instancia como hija del jugador a equiparla
@export var escena_proyectil: PackedScene # Escena del proyectil o area efecto que genera el arma al atacar

# Grupo para las estadísticas que puede tener un arma (las inicializamos con vaores base)
@export_group("Estadísticas Base")
@export var danio_base: float = 5.0 # PUntos de salud que resta cada impacto del arma de forma base
@export var cooldown_base: float = 0.8 # Teimpo de espera entre ataque/disparo de forma base
@export var rango_base: float = 400.0 # Distancia máxima (píxeles) donde llega el proyectil o el arma detecta enemigos de forma base
@export var velocidad_proyectil_base: float = 450.0 # Rapides (píxeles por segundo) a la que se desplaza el proyectil de forma base
@export var cantidad_proyectiles_base: int = 1 # Número de proyectiles que lanza el arma cada vez que se activa de forma base
@export var escala_area_base: float = 1.0 # Multiplicado del tamaño del proyectil o de la zona de impacto de forma base (1.5 = 50% más grande)
@export var perforacion_base: int = 1 # Cantidad de enemigos que un mismo proyectil puede atravesar antes de destruirse de forma base

# Grupo para definir las fusiones/evoluciones de las armas
@export_group("Evolución / Fusión")
@export var es_evolucionada: bool = false # Para marcar si el erma es un arma evolucionada
@export var id_arma_pareja_fusion: StringName = &"" # El id_arma de la pareja 
@export var arma_evolucionada_resultado: Resource # Referencia del WeaponData al que se transforma al fusionarse
