class_name CamaraJuego
extends Camera3D

# Cámara del nivel con dos modos:
#  - Vista general: se ve TODA la isla desde arriba, inclinada (estilo isométrico).
#  - Enfoque: se acerca al jugador que tiene el turno y lo sigue mientras salta.
# Entre un modo y otro se mueve suavemente (como un "zoom" de película), no da un salto brusco.
#
# Uso (lo hace CicloRonda):  camara.enfocar(jugador)   /   camara.vista_general()

@export_group("Vista general")
# Punto del mapa al que mira la cámara general (el centro de la isla).
@export var centro_general: Vector3 = Vector3(0.0, 5.0, 70.0)
# Qué tan lejos está del centro (más grande = se ve más mapa).
@export var distancia_general: float = 230.0
# Inclinación en grados: -90 = desde arriba del todo, -30 = casi de lado.
@export_range(-90.0, 0.0) var cabeceo_general: float = -50.0
# Giro alrededor del mapa en grados (0 = el norte del mapa queda arriba).
@export var giro_general: float = 0.0
@export var fov_general: float = 35.0

@export_group("Enfoque en el jugador")
# Altura sobre el jugador a la que apunta la cámara (para no mirarle los pies).
@export var altura_objetivo: float = 1.2
@export var distancia_enfoque: float = 14.0
@export_range(-90.0, 0.0) var cabeceo_enfoque: float = -40.0
@export var giro_enfoque: float = 0.0
@export var fov_enfoque: float = 45.0

@export_group("Movimiento")
# Qué tan rápido llega la cámara a su sitio (más alto = más rápido).
@export var suavizado: float = 3.0

# Jugador al que se está siguiendo. Si es null, se muestra la vista general.
var _objetivo: Node3D = null


func _ready() -> void:
	# Al empezar arranca directamente en la vista general, sin viaje de cámara.
	ir_ya()


func _process(delta: float) -> void:
	var pose: Dictionary = _pose_deseada()
	# 1 - exp(-k*dt) hace el movimiento suave sin importar los fotogramas por segundo.
	var t: float = 1.0 - exp(-suavizado * delta)
	global_position = global_position.lerp(pose["posicion"], t)
	var actual: Quaternion = global_transform.basis.get_rotation_quaternion()
	global_transform.basis = Basis(actual.slerp(pose["rotacion"], t))
	fov = lerpf(fov, pose["fov"], t)


## La cámara se acerca a este jugador y lo sigue.
func enfocar(jugador: Node3D) -> void:
	_objetivo = jugador


## La cámara vuelve a mostrar toda la isla.
func vista_general() -> void:
	_objetivo = null


## Coloca la cámara ya mismo en la pose actual, sin movimiento suave.
func ir_ya() -> void:
	var pose: Dictionary = _pose_deseada()
	global_position = pose["posicion"]
	global_transform.basis = Basis(pose["rotacion"])
	fov = pose["fov"]


# Calcula dónde debe estar la cámara ahora mismo según el modo.
func _pose_deseada() -> Dictionary:
	var punto: Vector3 = centro_general
	var distancia: float = distancia_general
	var cabeceo: float = cabeceo_general
	var giro: float = giro_general
	var campo: float = fov_general
	if _objetivo != null and is_instance_valid(_objetivo):
		punto = _objetivo.global_position + Vector3(0.0, altura_objetivo, 0.0)
		distancia = distancia_enfoque
		cabeceo = cabeceo_enfoque
		giro = giro_enfoque
		campo = fov_enfoque
	# La cámara mira hacia -Z de su propia base; para "alejarla" del punto
	# la movemos hacia +Z de esa misma base.
	var base := Basis.from_euler(Vector3(deg_to_rad(cabeceo), deg_to_rad(giro), 0.0))
	return {
		"posicion": punto + base.z * distancia,
		"rotacion": base.get_rotation_quaternion(),
		"fov": campo,
	}
