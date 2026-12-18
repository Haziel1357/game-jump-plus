extends SubViewportContainer

# Muestra la moneda sucre girando con la animación "Vuelta" del .blend.
const NOMBRE_ANIMACION := &"Vuelta"

# El glTF dejó como color una textura blanca (Alpha) y como emisión una negra.
# La textura con el dorado real es BaseColor, así que se aplica aquí.
const RUTA_BASE_COLOR := "res://recursos/modelos/sucre/textures/Material.001_BaseColor.png"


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

	var animador: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animador == null or not animador.has_animation(NOMBRE_ANIMACION):
		push_warning("MonedaSucre: el modelo no tiene la animación '%s'" % NOMBRE_ANIMACION)
		return
	var animacion: Animation = animador.get_animation(NOMBRE_ANIMACION)
	animacion.loop_mode = Animation.LOOP_LINEAR
	animador.play(NOMBRE_ANIMACION)
