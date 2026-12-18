extends Node3D

# Moneda decorativa que sale "saltando" del jugador al recibir sucres.
@export var indice: int = 0
@export var posicion_inicial: Vector3 = Vector3.ZERO
@export var altura_salto: float = 0.9
@export var dispersion: float = 0.9
@export var duracion: float = 1.6

const NOMBRE_ANIMACION := &"Vuelta"
const RUTA_BASE_COLOR := "res://recursos/modelos/sucre/textures/Material.001_BaseColor.png"
# Cuatro esquinas alrededor del personaje, en sentido horario.
const DIRECCIONES: Array[Vector2] = [
	Vector2(1.0, 1.0),
	Vector2(1.0, -1.0),
	Vector2(-1.0, -1.0),
	Vector2(-1.0, 1.0),
]

var _tween: Tween


func _ready() -> void:
	global_position = posicion_inicial
	_aplicar_color()
	var animador: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animador != null and animador.has_animation(NOMBRE_ANIMACION):
		var animacion: Animation = animador.get_animation(NOMBRE_ANIMACION)
		animacion.loop_mode = Animation.LOOP_LINEAR
		animador.play(NOMBRE_ANIMACION)

	var direccion: Vector2 = DIRECCIONES[indice % DIRECCIONES.size()]
	var inicio: Vector3 = global_position
	var pico: Vector3 = inicio + Vector3(direccion.x * dispersion * 0.5, altura_salto, direccion.y * dispersion * 0.5)
	var fin: Vector3 = inicio + Vector3(direccion.x * dispersion, -0.4, direccion.y * dispersion)

	scale = Vector3.ONE * 0.8
	_tween = create_tween()
	_tween.tween_property(self, "global_position", pico, duracion * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "global_position", fin, duracion * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# El encogimiento va después de la caída: así se ve cómo bajan antes de desaparecer.
	_tween.tween_property(self, "scale", Vector3.ZERO, duracion * 0.2).set_ease(Tween.EASE_IN)
	_tween.tween_callback(queue_free)


# El glTF del .blend no trae el color dorado: se aplica aquí para que se vean.
func _aplicar_color() -> void:
	var base_color: Texture2D = load(RUTA_BASE_COLOR) as Texture2D
	if base_color == null:
		return
	for nodo in find_children("*", "MeshInstance3D", true, false):
		var malla: MeshInstance3D = nodo as MeshInstance3D
		var original: Material = malla.mesh.surface_get_material(0)
		if original == null:
			continue
		var material: StandardMaterial3D = original.duplicate() as StandardMaterial3D
		if material == null:
			continue
		material.albedo_texture = base_color
		material.emission_texture = null
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		# Sin sombreado para que el dorado se vea aunque el nivel esté oscuro.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		malla.set_surface_override_material(0, material)
