extends SubViewportContainer

# Muestra la moneda sucre girando en su eje Y mientras esté visible.
# El modelo no trae animación, así que el giro se hace aquí.
@export var velocidad_giro: float = 1.6

# El glTF dejó como color una textura blanca (Alpha) y como emisión una negra.
# La textura con el dorado real es BaseColor, así que se aplica aquí.
const RUTA_BASE_COLOR := "res://recursos/modelos/sucre/textures/Material.001_BaseColor.png"

@onready var _contenedor_moneda: Node3D = $SubViewport/ContenedorMoneda


func _ready() -> void:
	var base_color: Texture2D = load(RUTA_BASE_COLOR) as Texture2D
	if base_color == null:
		push_warning("MonedaSucre: no se pudo cargar " + RUTA_BASE_COLOR)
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
		material.emission = Color.BLACK
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		material.metallic = 0.35
		material.roughness = 0.4
		malla.set_surface_override_material(0, material)


func _process(delta: float) -> void:
	if not visible:
		return
	_contenedor_moneda.rotation.y += velocidad_giro * delta
