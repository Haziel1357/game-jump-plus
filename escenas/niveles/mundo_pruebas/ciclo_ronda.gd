extends Node

# Coordina el ciclo del juego:
# dados -> pregunta al ganador -> pregunta al otro jugador -> dados otra vez.
# Gana el primer jugador que llegue al final de SU camino (EstadoJuego.meta_de).
# También termina la partida si a un jugador se le acaban las vidas.

const RUTA_MONEDA_SALTO := "res://escenas/objetos/sucre/moneda_salto.tscn"

# Casillas que avanza un jugador cuando su respuesta es correcta.
@export var casillas_por_acierto: int = 1
# Cada cuántas respuestas correctas (acumuladas por jugador) se gana 1 sucre.
# Para probar rápido, bájalo a 1 desde el Inspector (nodo CicloRonda).
@export var aciertos_por_sucre: int = 10
# Casillas visibles con tienda: se ofrece antes de la pregunta.
@export var casillas_tienda: Array[int] = [5, 15, 25, 35]
# Espera antes de mostrar el cartel de sucre: el banner "CORRECTO" dura 1,5 s
# y el cartel debe aparecer después, no encima.
@export var retardo_cartel_sucre: float = 1.5
# Pausa breve al terminar la animación del personaje, antes de seguir con el turno.
@export var pausa_tras_animacion: float = 0.4
# Monedas decorativas que saltan desde el jugador cuando recibe un sucre.
@export var monedas_por_sucre: int = 4

# Los personajes se asignan en el Inspector (así sirve en cualquier nivel,
# sin importar cómo se llamen los nodos). Deben tener el script jugador.gd.
@export var jugador_1: Node
@export var jugador_2: Node

# Cámara general del nivel. Si no se asigna, se queda la última que esté activa.
@export var camara_general: Camera3D

# Los nodos hermanos de este nodo dentro de la escena del nivel.
@onready var dado: Dado = $"../Dado"
# Sin tipo a propósito: preguntas.gd no tiene class_name.
@onready var preguntas = $"../Preguntas"
# La pantalla final es opcional: el nivel de pruebas no la tiene.
@onready var fin_partida: FinPartida = get_node_or_null("../FinPartida") as FinPartida
# El agua es opcional: si el nivel no tiene un nodo "Agua", el juego funciona igual.
@onready var agua: Agua = get_node_or_null("../Agua") as Agua
# El HUD muestra el cartel de sucre ganado; también es opcional.
@onready var hud = get_node_or_null("../Hud")

var _partida_terminada: bool = false
# Los nodos de los personajes, por número de jugador (se llena en _ready).
var _jugadores: Dictionary = {}
var _escena_moneda_salto: PackedScene


func _ready() -> void:
	if jugador_1 == null or jugador_2 == null:
		push_error("CicloRonda: asigna Jugador 1 y Jugador 2 en el Inspector.")
		return
	_jugadores = {1: jugador_1, 2: jugador_2}
	# La meta de cada jugador es el largo de su propio camino (marcadores - 1).
	for jugador in _jugadores:
		if _jugadores[jugador].has_method("total_casillas"):
			EstadoJuego.fijar_meta(jugador, _jugadores[jugador].total_casillas())
	_poner_personajes_elegidos()
	# Los jugadores ya no se mueven con la tecla de prueba: solo al acertar.
	for jugador in _jugadores:
		_jugadores[jugador].set("habilita_tecla_prueba", false)

	dado.ronda_terminada.connect(_al_terminar_dado)
	if camara_general != null:
		camara_general.make_current()
	# call_deferred espera a que todos los nodos estén listos antes de empezar.
	dado.iniciar_ronda.call_deferred()


# Pone en cada jugador el personaje que eligió en la selección: el jugador 1
# (izquierda) recibe su personaje en su nodo, y el 2 (derecha) en el suyo.
# Los datos de cada personaje (modelo, animaciones y posición) están en personajes.json.
func _poner_personajes_elegidos() -> void:
	for jugador in _jugadores:
		var datos: Dictionary = EstadoJuego.jugador_1 if jugador == 1 else EstadoJuego.jugador_2
		var indice: int = int(datos["personaje"])
		if indice < 0 or indice >= EstadoJuego.personajes.size():
			continue

		var personaje: Dictionary = EstadoJuego.personajes[indice]
		var ruta: String = str(personaje.get("modelo", ""))
		var escena: PackedScene = load(ruta) as PackedScene
		if escena == null:
			push_warning("CicloRonda: no se pudo cargar el modelo '%s'" % ruta)
			continue

		var nodo: Node = _jugadores[jugador]
		# El modelo anterior es el hijo que no es colisión ni cámara; lo quitamos.
		for hijo in nodo.get_children():
			if not (hijo is CollisionShape3D or hijo is Camera3D):
				nodo.remove_child(hijo)
				hijo.queue_free()

		var modelo: Node3D = escena.instantiate() as Node3D
		# Cada robot tiene su propio desfase para quedar apoyado sobre la casilla.
		var p: Array = personaje.get("posicion", [0.0, 0.0, 0.0])
		modelo.position = Vector3(p[0], p[1], p[2])
		nodo.add_child(modelo)
		nodo.move_child(modelo, 0)

		# Los nombres de las animaciones cambian de un robot a otro.
		nodo.set("anim_idle", StringName(personaje.get("anim_idle", "Idle")))
		nodo.set("anim_victoria", StringName(personaje.get("anim_victoria", "")))
		nodo.call("usar_modelo", modelo)


# El dado ya decidió quién empieza: preguntamos a ese jugador y luego al otro.
func _al_terminar_dado(ganador: int) -> void:
	var otro: int = 2 if ganador == 1 else 1

	# Empieza el ganador: su cámara es la primera en usarse.
	_poner_camara(ganador)

	await _preguntar(ganador)
	if _partida_terminada:
		return

	await _preguntar(otro)
	if _partida_terminada:
		return

	# Los dos ya jugaron y nadie ganó: volvemos a tirar el dado.
	_poner_camara_general()
	dado.iniciar_ronda()


# Lanza monedas decorativas desde el jugador que acaba de ganar un sucre.
func _lanzar_monedas(jugador: int) -> void:
	var nodo: Node3D = _jugadores.get(jugador) as Node3D
	if nodo == null or monedas_por_sucre <= 0:
		return
	if _escena_moneda_salto == null:
		_escena_moneda_salto = load(RUTA_MONEDA_SALTO) as PackedScene
	if _escena_moneda_salto == null:
		return
	for i in range(monedas_por_sucre):
		var moneda: Node3D = _escena_moneda_salto.instantiate() as Node3D
		moneda.set("indice", i)
		moneda.set("posicion_inicial", nodo.global_position + Vector3(0.0, 1.2, 0.0))
		get_parent().add_child(moneda)


# Pregunta a un jugador y aplica el resultado.
func _preguntar(jugador: int) -> void:
	# La cámara se cambia al jugador que está respondiendo.
	_poner_camara(jugador)
	var casilla_visible: int = EstadoJuego.obtener_casillas(jugador) + 1

	# Tienda: 1 corazón por 50 sucres o 2 por 100, antes de la pregunta.
	if hud != null and casillas_tienda.has(casilla_visible):
		hud.mostrar_tienda(EstadoJuego.valor_sucres_de(jugador))
		var opcion: int = await hud.tienda_respondida
		if opcion == 1 and EstadoJuego.gastar_valor_sucres(jugador, 50):
			EstadoJuego.sumar_vida(jugador, 1)
		elif opcion == 2 and EstadoJuego.gastar_valor_sucres(jugador, 100):
			EstadoJuego.sumar_vida(jugador, 2)

	preguntas.mostrar_pregunta(jugador)
	# Mientras la pregunta está en pantalla suena su loop y baja la música de fondo.
	Sonidos.pregunta_empezar()
	# Esperamos a que marquen Correcto/Incorrecto; la señal trae la respuesta.
	var es_correcto: bool = await preguntas.resultado_marcado
	Sonidos.pregunta_terminar()
	Sonidos.sfx("correcto" if es_correcto else "incorrecto")

	if es_correcto:
		# Cada acierto se cuenta; al llegar a un múltiplo de 'aciertos_por_sucre' (10, 20...)
		# el jugador gana 1 sucre y sale el cartel en el HUD.
		var total_aciertos: int = EstadoJuego.sumar_acierto(jugador)
		if aciertos_por_sucre > 0 and total_aciertos % aciertos_por_sucre == 0:
			EstadoJuego.ganar_sucres(jugador, 1)
			_lanzar_monedas(jugador)
			if hud != null:
				hud.mostrar_cartel_sucre(jugador, 1, retardo_cartel_sucre)
		EstadoJuego.avanzar(jugador, casillas_por_acierto)
		# El personaje celebra y salta a la siguiente casilla. 'await' espera a que
		# terminen sus animaciones antes de seguir con el turno.
		await _jugadores[jugador].avanzar_siguiente_punto()
	else:
		# preguntas.gd ya le restó 1 vida. El personaje niega con la cabeza (animación
		# "Negacion") y se espera a que termine.
		await _jugadores[jugador].responder_incorrecto()

	await get_tree().create_timer(pausa_tras_animacion, false).timeout

	# ¿Llegó a la meta? Gana ese jugador, aunque el otro no haya contestado aún.
	if EstadoJuego.obtener_casillas(jugador) >= EstadoJuego.meta_de(jugador):
		await _terminar_partida(jugador)
	# ¿Se quedó sin vidas? Gana el otro y el agua se lleva a este jugador.
	elif EstadoJuego.vidas_de(jugador) <= 0:
		await _terminar_partida(2 if jugador == 1 else 1, jugador)


# Muestra las pantallas finales: "¡Ganaste!" para uno y "Perdiste" para el otro.
# Si 'jugador_ahogado' no es 0, antes el agua sube hasta su casilla.
func _terminar_partida(ganador: int, jugador_ahogado: int = 0) -> void:
	_partida_terminada = true
	# Volvemos a la vista general para ver toda la isla (y las dos ventanas).
	_poner_camara_general()

	if jugador_ahogado != 0 and agua != null:
		var nodo: Node3D = _jugadores[jugador_ahogado]
		# Esperamos a que el agua termine de subir antes de mostrar la pantalla final.
		await agua.inundar_hasta(nodo.global_position.y)

	if fin_partida != null:
		fin_partida.mostrar(ganador)


# Activa la cámara hija del personaje indicado ("Camera3D" dentro del nodo).
func _poner_camara(jugador: int) -> void:
	var nodo: Node = _jugadores.get(jugador)
	if nodo == null:
		return
	var camara := nodo.get_node_or_null("Camera3D") as Camera3D
	if camara != null:
		camara.make_current()


# Vuelve a la cámara general (si el nivel tiene una asignada).
func _poner_camara_general() -> void:
	if camara_general != null:
		camara_general.make_current()


# Si se sale del nivel a mitad de una pregunta (por ejemplo, al reiniciar desde la
# pausa), hay que devolver la música a su volumen y apagar el loop.
func _exit_tree() -> void:
	Sonidos.pregunta_terminar()
