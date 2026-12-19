extends Node

# Datos de la partida actual. Se rellena en la selección de jugador
# y se lee al empezar el nivel. Sobrevive a cambio de escenas (autoload).

signal vidas_cambiadas(jugador: int, vidas: int)
# Se emite cuando un jugador cambia su número de casillas recorridas.
signal casillas_cambiadas(jugador: int, total: int)
# Se emite cuando un jugador gana o pierde sucres (moneda del juego).
signal sucres_cambiados(jugador: int, total: int)

const VIDAS_INICIALES := 3
# Tope alto para que los corazones se puedan acumular sin límite práctico.
const VIDAS_MAXIMAS := 99
# Casillas por defecto para ganar si el nivel no dice otra cosa.
const CASILLAS_PARA_GANAR := 6
# Valor de una moneda sucre. La tienda cobra 50 por 1 corazón y 100 por 2.
const VALOR_SUCRE := 100

var personajes: Array = []

# Casillas que lleva recorridas cada jugador. La llave es el número de jugador.
var casillas_recorridas: Dictionary[int, int] = {1: 0, 2: 0}

# Casillas que le faltan a cada jugador para ganar. Cada camino del mapa mide
# distinto, así que el nivel lo fija con fijar_meta() al empezar.
var casillas_meta: Dictionary[int, int] = {1: CASILLAS_PARA_GANAR, 2: CASILLAS_PARA_GANAR}

# Monedas sucre que lleva cada jugador. La llave es el número de jugador.
var sucres: Dictionary[int, int] = {1: 0, 2: 0}

# Cantidad real de sucres: cada moneda vale VALOR_SUCRE (100).
var valor_sucres: Dictionary[int, int] = {1: 0, 2: 0}

# Preguntas contestadas bien y mal por cada jugador (salen en la pantalla final).
var aciertos: Dictionary[int, int] = {1: 0, 2: 0}
var fallos: Dictionary[int, int] = {1: 0, 2: 0}

# Vidas que ha perdido cada jugador en la partida (para el agua y el resumen).
var vidas_perdidas: Dictionary[int, int] = {1: 0, 2: 0}

var jugador_1: Dictionary = {
	"nombre": "Jugador 1",
	"personaje": 0,
	"listo": false,
	"vidas": VIDAS_INICIALES,
}

var jugador_2: Dictionary = {
	"nombre": "Jugador 2",
	"personaje": 1,
	"listo": false,
	"vidas": VIDAS_INICIALES,
}


func _ready() -> void:
	cargar_personajes()


func cargar_personajes() -> void:
	var archivo := FileAccess.open("res://escenas/jugador/personajes.json", FileAccess.READ)
	if archivo == null:
		push_error("No se pudo abrir res://escenas/jugador/personajes.json")
		return
	var datos: Dictionary = JSON.parse_string(archivo.get_as_text())
	personajes = datos.get("personajes", [])


func reiniciar_seleccion() -> void:
	jugador_1 = {"nombre": "Jugador 1", "personaje": 0, "listo": false, "vidas": VIDAS_INICIALES}
	jugador_2 = {"nombre": "Jugador 2", "personaje": 1, "listo": false, "vidas": VIDAS_INICIALES}
	reiniciar_casillas()
	reiniciar_sucres()
	reiniciar_aciertos()
	reiniciar_vidas_perdidas()


# Vuelve a empezar la partida conservando nombres y personajes elegidos.
func reiniciar_partida() -> void:
	jugador_1["vidas"] = VIDAS_INICIALES
	jugador_2["vidas"] = VIDAS_INICIALES
	reiniciar_casillas()
	reiniciar_sucres()
	reiniciar_aciertos()
	reiniciar_vidas_perdidas()


func ambos_listos() -> bool:
	return jugador_1["listo"] and jugador_2["listo"]


func restar_vida(jugador: int) -> void:
	var datos: Dictionary = _datos_jugador(jugador)
	if datos.is_empty():
		return
	var actual: int = int(datos["vidas"])
	if actual > 0:
		vidas_perdidas[jugador] += 1
	datos["vidas"] = maxi(0, actual - 1)
	vidas_cambiadas.emit(jugador, datos["vidas"])


# Suma vidas al jugador indicado, sin pasar del máximo permitido.
func sumar_vida(jugador: int, cantidad: int = 1) -> void:
	var datos: Dictionary = _datos_jugador(jugador)
	if datos.is_empty():
		return
	datos["vidas"] = mini(VIDAS_MAXIMAS, int(datos["vidas"]) + cantidad)
	vidas_cambiadas.emit(jugador, datos["vidas"])


func vidas_de(jugador: int) -> int:
	return int(_datos_jugador(jugador).get("vidas", 0))


# Vidas perdidas por un jugador y total de la partida.
func vidas_perdidas_de(jugador: int) -> int:
	return vidas_perdidas[jugador]


func total_vidas_perdidas() -> int:
	return vidas_perdidas[1] + vidas_perdidas[2]


# Deja a todos los jugadores sin vidas perdidas registradas.
func reiniciar_vidas_perdidas() -> void:
	for jugador in vidas_perdidas:
		vidas_perdidas[jugador] = 0


func nombre_de(jugador: int) -> String:
	return str(_datos_jugador(jugador).get("nombre", ""))


## Color del personaje elegido por el jugador en la selección.
## Devuelve blanco si el jugador no existe o el índice no está en la lista.
func color_de(jugador: int) -> Color:
	var datos: Dictionary = _datos_jugador(jugador)
	if datos.is_empty() or personajes.is_empty():
		return Color.WHITE

	var indice: int = clampi(int(datos.get("personaje", 0)), 0, personajes.size() - 1)
	var personaje: Dictionary = personajes[indice]
	return Color(str(personaje.get("color", "#ffffff")))


## Nombre del personaje elegido por el jugador en la selección.
func personaje_de(jugador: int) -> String:
	var datos: Dictionary = _datos_jugador(jugador)
	if datos.is_empty() or personajes.is_empty():
		return ""

	var indice: int = clampi(int(datos.get("personaje", 0)), 0, personajes.size() - 1)
	var personaje: Dictionary = personajes[indice]
	return str(personaje.get("nombre", ""))


func _datos_jugador(jugador: int) -> Dictionary:
	if jugador == 1:
		return jugador_1
	if jugador == 2:
		return jugador_2
	return {}


# Suma 'casillas' al jugador indicado (por ejemplo: EstadoJuego.avanzar(1, 1)).
func avanzar(jugador: int, casillas: int) -> void:
	casillas_recorridas[jugador] += casillas
	casillas_cambiadas.emit(jugador, casillas_recorridas[jugador])


# Pone directamente las casillas recorridas (por ejemplo, al cambiar de camino).
func fijar_casillas(jugador: int, total: int) -> void:
	casillas_recorridas[jugador] = maxi(total, 0)
	casillas_cambiadas.emit(jugador, casillas_recorridas[jugador])


# Devuelve cuántas casillas lleva recorridas el jugador.
func obtener_casillas(jugador: int) -> int:
	return casillas_recorridas[jugador]


# Fija cuántas casillas debe recorrer el jugador para ganar (el largo de su camino).
# Avisa por 'casillas_cambiadas' para que el HUD muestre el nuevo "x/total".
func fijar_meta(jugador: int, total: int) -> void:
	if total <= 0:
		return
	casillas_meta[jugador] = total
	casillas_cambiadas.emit(jugador, casillas_recorridas[jugador])


# Casillas que debe recorrer ese jugador para ganar.
func meta_de(jugador: int) -> int:
	return casillas_meta[jugador]


# Deja a todos los jugadores en la casilla de salida.
func reiniciar_casillas() -> void:
	for jugador in casillas_recorridas:
		casillas_recorridas[jugador] = 0
		casillas_cambiadas.emit(jugador, 0)


# Suma monedas sucre al jugador indicado y su valor real (100 por moneda).
func ganar_sucres(jugador: int, cantidad: int = 1) -> void:
	sucres[jugador] += cantidad
	valor_sucres[jugador] += cantidad * VALOR_SUCRE
	sucres_cambiados.emit(jugador, valor_sucres[jugador])


# Suma una cantidad real de sucres (por ejemplo 50) sin pasar por monedas enteras.
func sumar_valor_sucres(jugador: int, cantidad: int) -> void:
	valor_sucres[jugador] += cantidad
	sucres[jugador] = valor_sucres[jugador] / VALOR_SUCRE
	sucres_cambiados.emit(jugador, valor_sucres[jugador])


# Resta hasta 'cantidad' sucres (nunca baja de 0) y devuelve cuántos perdió de verdad.
func restar_valor_sucres(jugador: int, cantidad: int) -> int:
	var perdidos: int = mini(cantidad, valor_sucres[jugador])
	valor_sucres[jugador] -= perdidos
	sucres[jugador] = valor_sucres[jugador] / VALOR_SUCRE
	sucres_cambiados.emit(jugador, valor_sucres[jugador])
	return perdidos


# Quita una cantidad real de sucres (50 o 100) y recalcula las monedas enteras.
func gastar_valor_sucres(jugador: int, cantidad: int) -> bool:
	if valor_sucres[jugador] < cantidad:
		return false
	valor_sucres[jugador] -= cantidad
	sucres[jugador] = valor_sucres[jugador] / VALOR_SUCRE
	sucres_cambiados.emit(jugador, valor_sucres[jugador])
	return true


# Devuelve cuántas monedas sucre lleva el jugador.
func sucres_de(jugador: int) -> int:
	return sucres[jugador]


# Devuelve la cantidad real de sucres del jugador (por ejemplo, 100 por moneda).
func valor_sucres_de(jugador: int) -> int:
	return valor_sucres[jugador]


# Anota una pregunta contestada (bien o mal) por el jugador.
func registrar_respuesta(jugador: int, correcta: bool) -> void:
	if correcta:
		aciertos[jugador] += 1
	else:
		fallos[jugador] += 1


func aciertos_de(jugador: int) -> int:
	return aciertos[jugador]


func fallos_de(jugador: int) -> int:
	return fallos[jugador]


# Deja a todos los jugadores sin respuestas contadas.
func reiniciar_aciertos() -> void:
	for jugador in aciertos:
		aciertos[jugador] = 0
		fallos[jugador] = 0


# Deja a todos los jugadores sin sucres.
func reiniciar_sucres() -> void:
	for jugador in sucres:
		sucres[jugador] = 0
		valor_sucres[jugador] = 0
		sucres_cambiados.emit(jugador, 0)
