extends Node3D

# Viaje a la tienda (la concha amarilla). Hay uno por cada lado del mapa: el puente
# SIN conchas que sale de la concha turquesa con metadata evento = "tienda".
# Los hijos Marker3D son los saltos de ida, en orden; el último queda sobre la concha
# amarilla, donde se abre la tienda. La vuelta se hace por los mismos puntos al revés.


## Posiciones (en el mundo) de los saltos de ida, de la concha turquesa a la tienda.
func pasos() -> PackedVector3Array:
	var lista := PackedVector3Array()
	for hijo in get_children():
		if hijo is Marker3D:
			lista.append((hijo as Marker3D).global_position)
	return lista
