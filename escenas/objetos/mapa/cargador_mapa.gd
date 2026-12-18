@tool
class_name CargadorMapa
extends Node3D

# Carga el mapa del nivel POR CÓDIGO, en vez de dejarlo guardado dentro de mundo.tscn.
#
# ¿Por qué? El mapa nuevo (Mapa Isla Base7.blend) pesa más de 100 MB y GitHub no lo
# acepta, así que no está en el repositorio: cada persona lo descarga aparte y lo
# copia en la carpeta mapa/. Si mundo.tscn lo tuviera "pegado" y el archivo faltara,
# la escena entera dejaría de abrirse. Así, si falta, el juego abre igual y avisa.

# Archivo del mapa. Si algún día cambia de nombre, se cambia aquí o en el Inspector.
@export_file("*.blend", "*.glb", "*.tscn") var ruta_mapa: String = "res://mapa/Mapa Isla Base7.blend"
# Si está activo, el mapa también se ve dentro del editor para poder colocar cosas.
# En el editor el mapa no se guarda en mundo.tscn (no tiene "dueño").
@export var mostrar_en_editor: bool = true
# Objetos que en Blender están OCULTOS (el ojito cerrado) pero que Godot importa igual:
# maquetas blancas ("bloking"), conchas sin terminar, plantas y cristales de plantilla...
# Se esconden al cargar el mapa. Los nombres van con "_" en vez de "." (Plane.094 -> Plane_094).
# Si Haziel borra esos objetos del .blend, esta lista deja de hacer falta.
@export var nodos_ocultos: PackedStringArray = PackedStringArray([
	"Cuarzo", "Cuarzo_002", "Cuarzomorado_005", "Cube_031", "Cube_045", "Cube_046", "Cube_cell_005", "Cube_cell_272",
	"Cube_cell_299", "Plane_001", "Plane_002", "Plane_003", "Plane_004", "Plane_005", "Plane_006", "Plane_007",
	"Plane_008", "Plane_009", "Plane_010", "Plane_011", "Plane_012", "Plane_013", "Plane_014", "Plane_015",
	"Plane_016", "Plane_017", "Plane_018", "Plane_019", "Plane_020", "Plane_021", "Plane_022", "Plane_023",
	"Plane_024", "Plane_025", "Plane_026", "Plane_027", "Plane_028", "Plane_031", "Plane_037", "Plane_047",
	"Plane_061", "Plane_073", "Plane_074", "Plane_076", "Plane_077", "Plane_119", "Plane_121", "isla_001",
	# Plano de agua del propio .blend: ya tenemos el agua del juego (Agua) y se transparentaba debajo.
	"agua",
])


func _ready() -> void:
	if Engine.is_editor_hint() and not mostrar_en_editor:
		return
	_cargar_mapa()


func _cargar_mapa() -> void:
	# Evita duplicar el mapa si el script se vuelve a ejecutar en el editor.
	for hijo in get_children():
		hijo.queue_free()

	if not ResourceLoader.exists(ruta_mapa):
		push_warning("CargadorMapa: falta el mapa '%s'. Descárgalo y cópialo en la carpeta mapa/ del proyecto; Godot lo importará solo." % ruta_mapa)
		return

	var escena: PackedScene = load(ruta_mapa) as PackedScene
	if escena == null:
		push_warning("CargadorMapa: no se pudo abrir '%s'. ¿Terminó Godot de importarlo?" % ruta_mapa)
		return
	var mapa: Node = escena.instantiate()
	add_child(mapa)
	_ocultar_sobrantes(mapa)


# Esconde los objetos de 'nodos_ocultos' que existan dentro del mapa recién cargado.
func _ocultar_sobrantes(mapa: Node) -> void:
	for nombre in nodos_ocultos:
		var nodo := mapa.find_child(nombre, true, false) as Node3D
		if nodo != null:
			nodo.visible = false
