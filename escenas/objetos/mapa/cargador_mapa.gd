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
	add_child(escena.instantiate())
