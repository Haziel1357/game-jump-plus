extends Node3D

# Desvío opcional hacia la estatua del solitario George. Hay uno por cada lado del mapa
# (izquierda y derecha). Se activa cuando el jugador cae en la concha turquesa que tiene
# metadata evento = "estatua" (y lado = "izquierda" o "derecha"). Si acepta, salta por los
# marcadores de este nodo (en el orden del árbol), habla con George y sale por donde elija.
#
# Estructura (todos los hijos son Marker3D):
#   Paso 1, Paso 2, ... -> los saltos de ida, el último queda frente a la estatua.
#   Estatua             -> la estatua en sí (el personaje la mira). No es un paso.
#   Rodeo 1, Rodeo 2... -> puntos para rodear la estatua cuando el personaje sale por el
#                          OTRO lado de la isla. Tampoco son pasos de ida.

# Premio de George: vidas y sucres reales (cada moneda vale 100 sucres).
@export var vidas_regalo: int = 3
@export var sucres_regalo: int = 300
# Nombre del marcador que representa a la estatua.
@export var nombre_estatua: StringName = &"Estatua"


## Posiciones (en el mundo) de los saltos de ida, sin contar la estatua ni los rodeos.
func pasos() -> PackedVector3Array:
	var lista := PackedVector3Array()
	for hijo in get_children():
		if hijo is Marker3D and hijo.name != nombre_estatua and not String(hijo.name).begins_with("Rodeo"):
			lista.append((hijo as Marker3D).global_position)
	return lista


## Posición de la estatua (hacia donde mira el personaje al hablar con ella).
func posicion_estatua() -> Vector3:
	var estatua := get_node_or_null(NodePath(nombre_estatua)) as Node3D
	if estatua == null:
		push_warning("DesvioEstatua: falta el marcador '%s'." % nombre_estatua)
		return global_position
	return estatua.global_position


## Puntos para rodear la estatua al cruzar hacia el otro lado de la isla.
func rodeo() -> PackedVector3Array:
	var lista := PackedVector3Array()
	for hijo in get_children():
		if hijo is Marker3D and String(hijo.name).begins_with("Rodeo"):
			lista.append((hijo as Marker3D).global_position)
	return lista
