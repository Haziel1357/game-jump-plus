extends Node

# Coordina el ciclo del juego. SIEMPRE empieza el jugador 1 y los turnos se alternan:
#   1) el jugador tira el dado y avanza tantas casillas como marque;
#   2) según el COLOR de la concha donde cae:
#        - turquesa: decisión (elegir camino, ir a la estatua de George o a la tienda);
#        - verde, morada, naranja o rosada: se hace la pregunta de Correcto/Incorrecto y
#          se aplica la recompensa (si acierta) o el castigo (si falla) de ese color.
#          Además, fallar cualquier pregunta quita siempre 1 corazón.
# Si un jugador se queda sin corazones tiene una segunda oportunidad (ver _segunda_oportunidad).
# Gana el primer jugador que llegue al final de SU camino (EstadoJuego.meta_de).

const RUTA_MONEDA_SALTO := "res://escenas/objetos/sucre/moneda_salto.tscn"
# Colores de concha que hacen pregunta. Cada marcador del mapa guarda su color en
# metadata/color (la turquesa no está aquí porque solo ofrece decisiones).
const COLORES_CON_PREGUNTA: Array[String] = ["verde", "azul", "naranja", "rosa"]
# Cómo se llama cada color en los mensajes (el "azul" del mapa es la concha morada).
const NOMBRE_COLOR := {"verde": "verde", "azul": "morada", "naranja": "naranja", "rosa": "rosada"}

# --- Efectos de las conchas de color ---
# Verde: casillas que avanza (si acierta) o retrocede (si falla).
@export var casillas_verde: int = 1
# Morada: casillas que avanza (si acierta) o retrocede (si falla).
@export var casillas_morada: int = 3
# Naranja: sucres que gana (si acierta) o pierde (si falla).
@export var sucres_naranja: int = 50
# Rosada: corazones que gana si acierta (si falla pierde 1, como en todas).
@export var corazones_rosada: int = 1

# --- Segunda oportunidad (cuando un jugador se queda sin corazones) ---
# 1) Comprar un corazón por este precio (en sucres).
@export var precio_corazon: int = 100
# 2) Si no lo compra: lanzar el dado dos veces y sacar el mismo número. Probabilidad de éxito.
@export_range(0.0, 1.0, 0.05) var probabilidad_dado_igual: float = 0.25
# 3) Si falla el dado: acertar esta cantidad de preguntas seguidas.
@export var preguntas_seguidas: int = 2

# Segundos que se ve toda la isla al empezar la partida, antes del primer turno.
@export var pausa_vista_inicial: float = 2.5
# Pausa breve al terminar la animación del personaje, antes de seguir con el turno.
@export var pausa_tras_animacion: float = 0.4
# Segundos que dura el aviso con el efecto de una concha.
@export var duracion_aviso: float = 3.0
# Monedas decorativas que saltan desde el jugador cuando recibe sucres.
@export var monedas_por_sucre: int = 4

# Los personajes se asignan en el Inspector (así sirve en cualquier nivel,
# sin importar cómo se llamen los nodos). Deben tener el script jugador.gd.
@export var jugador_1: Node
@export var jugador_2: Node

# Cámara general del nivel. Si no se asigna, se queda la última que esté activa.
@export var camara_general: Camera3D
# Cámara "de película" (vista general + enfoque al jugador de turno). Es opcional:
# si el nivel no la tiene, se usan las cámaras hijas de cada personaje como antes.
@export var camara_juego: Camera3D  # lleva el script camara_juego.gd

# Las dos ramas del camino después de la bifurcación (primera concha turquesa).
# Son opcionales: un nivel sin ramas funciona con un solo camino.
@export var rama_izquierda: Node3D
@export var rama_derecha: Node3D
# Desvíos hacia la estatua del solitario George y hacia la tienda, uno por lado.
@export var desvio_estatua_izquierda: Node3D  # lleva el script desvio_estatua.gd
@export var desvio_estatua_derecha: Node3D
@export var desvio_tienda_izquierda: Node3D  # lleva el script desvio_tienda.gd
@export var desvio_tienda_derecha: Node3D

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
# La estatua de George solo se ofrece una vez por jugador.
var _estatua_ofrecida: Dictionary = {1: false, 2: false}


func _ready() -> void:
	if jugador_1 == null or jugador_2 == null:
		push_error("CicloRonda: asigna Jugador 1 y Jugador 2 en el Inspector.")
		return
	_jugadores = {1: jugador_1, 2: jugador_2}
	# Mientras un jugador no elige rama, su meta provisional es la de la rama más larga
	# (así no "gana" al llegar a la bifurcación). Al elegir se fija la meta exacta.
	for jugador in _jugadores:
		var personaje = _jugadores[jugador]
		if not personaje.has_method("total_casillas"):
			continue
		var total: int = personaje.total_casillas()
		if rama_izquierda != null and rama_derecha != null:
			total = maxi(personaje.total_con_rama(rama_izquierda), personaje.total_con_rama(rama_derecha))
		EstadoJuego.fijar_meta(jugador, total)
	_poner_personajes_elegidos()
	# Los jugadores ya no se mueven con la tecla de prueba: solo al acertar.
	for jugador in _jugadores:
		_jugadores[jugador].set("habilita_tecla_prueba", false)

	if camara_general != null:
		camara_general.make_current()
	# call_deferred espera a que todos los nodos estén listos antes de empezar.
	_jugar.call_deferred()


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


# Bucle principal: un turno tras otro hasta que la partida termine.
func _jugar() -> void:
	# Al empezar se ve toda la isla unos segundos.
	_poner_camara_general()
	await get_tree().create_timer(pausa_vista_inicial, false).timeout

	# Siempre empieza el jugador 1; después se van alternando.
	var jugador: int = 1
	while not _partida_terminada:
		await _turno(jugador)
		jugador = 2 if jugador == 1 else 1
	# La partida terminó: la vista general se pone en _terminar_partida().


# Un turno completo: dado -> avance -> efecto de la concha donde cae.
func _turno(jugador: int) -> void:
	# La cámara se acerca al jugador al que le toca.
	_poner_camara(jugador)
	# El número del dado es cuántas casillas avanza.
	var casillas: int = await dado.tirar(jugador)
	await _mover(jugador, casillas)
	if _partida_terminada or await _revisar_meta(jugador):
		return

	await get_tree().create_timer(pausa_tras_animacion, false).timeout
	# Si cayó en una concha de color: pregunta y recompensa o castigo.
	await _efecto_concha(jugador)
	if _partida_terminada:
		return
	await _revisar_meta(jugador)


# Si el jugador llegó al final de su camino, termina la partida y gana. Devuelve true si ganó.
func _revisar_meta(jugador: int) -> bool:
	if not _llego_a_meta(jugador):
		return false
	await get_tree().create_timer(pausa_tras_animacion, false).timeout
	await _terminar_partida(jugador)
	return true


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


# ¿El jugador ya recorrió todo su camino?
func _llego_a_meta(jugador: int) -> bool:
	return EstadoJuego.obtener_casillas(jugador) >= EstadoJuego.meta_de(jugador)


# Marcador (Marker3D) de la casilla donde está parado el jugador; null si no hay.
func _marcador_de(jugador: int) -> Node:
	var personaje = _jugadores[jugador]
	if personaje.has_method("marcador_actual"):
		return personaje.marcador_actual()
	return null


# Mueve al jugador 'casillas' casillas, de una en una. Se detiene al llegar a la meta.
# Cada vez que pisa una concha turquesa pasa algo (decisión); las demás solo se cruzan.
func _mover(jugador: int, casillas: int) -> void:
	var personaje = _jugadores[jugador]
	var restantes: int = casillas
	var es_el_primero: bool = true
	while restantes > 0 and not _llego_a_meta(jugador):
		# Solo el primer salto lleva la celebración (Salto_360); los demás son seguidos.
		await personaje.avanzar_siguiente_punto(es_el_primero)
		es_el_primero = false
		EstadoJuego.avanzar(jugador, 1)
		restantes -= 1
		if _llego_a_meta(jugador):
			break
		await _al_pisar_casilla(jugador)
		if _partida_terminada:
			return


# Salta 'casillas' casillas hacia atrás (se detiene en la salida). No dispara decisiones.
func _retroceder(jugador: int, casillas: int) -> void:
	var personaje = _jugadores[jugador]
	for i in range(casillas):
		if EstadoJuego.obtener_casillas(jugador) <= 0:
			break
		var se_movio: bool = await personaje.retroceder_un_punto()
		if not se_movio:
			break
		EstadoJuego.avanzar(jugador, -1)


# Avanza (casillas > 0) o retrocede (casillas < 0).
func _desplazar(jugador: int, casillas: int) -> void:
	if casillas > 0:
		await _mover(jugador, casillas)
	elif casillas < 0:
		await _retroceder(jugador, -casillas)


# ============================================================================
#  CONCHAS TURQUESA: decisiones (guardan metadata/evento y metadata/lado)
# ============================================================================

# Lo que ocurre cuando un jugador pisa una casilla durante su avance.
func _al_pisar_casilla(jugador: int) -> void:
	var marcador: Node = _marcador_de(jugador)
	if marcador == null:
		return
	var lado: String = str(marcador.get_meta("lado", ""))
	match str(marcador.get_meta("evento", "")):
		"camino":
			await _decidir_camino(jugador)
		"estatua":
			await _ofrecer_desvio_estatua(jugador, lado)
		"tienda":
			await _ofrecer_tienda(jugador, lado)


# Primera turquesa (isla inicial): el jugador elige por cuál camino quiere ir.
func _decidir_camino(jugador: int) -> void:
	if rama_izquierda == null or rama_derecha == null or hud == null:
		return
	hud.mostrar_dialogo(
		"¡Dos caminos!",
		"Llegaste a una bifurcación. ¿Por cuál camino quieres ir?",
		"Camino izquierdo",
		"Camino derecho")
	var izquierda: bool = await hud.dialogo_respondido
	var personaje = _jugadores[jugador]
	personaje.usar_rama(rama_izquierda if izquierda else rama_derecha)
	# Cada camino mide distinto: la meta de este jugador es el largo del que eligió.
	EstadoJuego.fijar_meta(jugador, personaje.total_casillas())


# Tercera turquesa: pregunta si quiere ir a la tienda. Si acepta, cruza el puente SIN
# conchas hasta la concha amarilla, compra lo que quiera y vuelve a la misma casilla.
func _ofrecer_tienda(jugador: int, lado: String) -> void:
	var desvio: Node3D = desvio_tienda_izquierda if lado == "izquierda" else desvio_tienda_derecha
	if desvio == null or hud == null:
		return
	hud.mostrar_dialogo(
		"La tienda",
		"Desde aquí sale un puente hacia la tienda de la concha amarilla. ¿Quieres ir a la tienda?",
		"Sí, ir a la tienda",
		"No, seguir mi camino")
	var acepta: bool = await hud.dialogo_respondido
	if not acepta:
		return

	var personaje = _jugadores[jugador]
	var pasos: PackedVector3Array = desvio.pasos()
	var inicio: Vector3 = personaje.posicion_en_suelo()

	# Ida: cruza el puente saltando hasta la concha amarilla.
	await personaje.recorrer_puntos(pasos)

	# Compra: 1 corazón por 50 sucres o 2 por 100. Puede comprar varias veces.
	while true:
		hud.mostrar_tienda(EstadoJuego.valor_sucres_de(jugador))
		var opcion: int = await hud.tienda_respondida
		if opcion == 1 and EstadoJuego.gastar_valor_sucres(jugador, 50):
			EstadoJuego.sumar_vida(jugador, 1)
		elif opcion == 2 and EstadoJuego.gastar_valor_sucres(jugador, 100):
			EstadoJuego.sumar_vida(jugador, 2)
		else:
			break

	# Vuelta: por los mismos puntos, al revés, hasta la concha turquesa.
	var vuelta := PackedVector3Array()
	for i in range(pasos.size() - 2, -1, -1):
		vuelta.append(pasos[i])
	vuelta.append(inicio)
	await personaje.recorrer_puntos(vuelta)


# Segunda turquesa (inicio del camino de George): pregunta si quiere ir a hablar con la
# estatua. Si acepta: cruza el puente saltando, habla con George (que le regala vidas y
# sucres) y elige: volver a la misma casilla o salir por el otro lado de la isla y seguir
# por la otra rama. El desvío en sí no cuenta como avance.
func _ofrecer_desvio_estatua(jugador: int, lado: String) -> void:
	var desvio: Node3D = desvio_estatua_izquierda if lado == "izquierda" else desvio_estatua_derecha
	var desvio_otro: Node3D = desvio_estatua_derecha if lado == "izquierda" else desvio_estatua_izquierda
	var rama_otra: Node3D = rama_derecha if lado == "izquierda" else rama_izquierda
	if desvio == null or hud == null or _estatua_ofrecida[jugador]:
		return
	_estatua_ofrecida[jugador] = true

	hud.mostrar_dialogo(
		"Un camino misterioso",
		"Este puente lleva a la estatua del solitario George. ¿Quieres ir a hablar con ella?",
		"Sí, ir a la estatua",
		"No, seguir mi camino")
	var acepta: bool = await hud.dialogo_respondido
	if not acepta:
		return

	var personaje = _jugadores[jugador]
	var pasos: PackedVector3Array = desvio.pasos()
	var inicio: Vector3 = personaje.posicion_en_suelo()

	# Ida: salta por las conchas del puente hasta quedar frente a la estatua.
	await personaje.recorrer_puntos(pasos)
	personaje.mirar_hacia(desvio.posicion_estatua())
	await get_tree().create_timer(0.4, false).timeout

	# George habla y entrega el regalo.
	var vidas: int = int(desvio.get("vidas_regalo"))
	var sucres: int = int(desvio.get("sucres_regalo"))
	hud.mostrar_dialogo(
		"George",
		"¡Por fin alguien me visita! Toma %d vidas y %d sucres. ¡Cuídalos mucho!" % [vidas, sucres],
		"¡Gracias, George!")
	await hud.dialogo_respondido
	EstadoJuego.sumar_vida(jugador, vidas)
	EstadoJuego.sumar_valor_sucres(jugador, sucres)
	_lanzar_monedas(jugador)
	await personaje.celebrar()

	# George pregunta por dónde quiere salir de la isla.
	hud.mostrar_dialogo(
		"George",
		"¿Quieres regresar por el camino por el que viniste o prefieres salir por el otro lado de la isla?",
		"Volver por donde vine",
		"Ir por el otro lado")
	var volver: bool = await hud.dialogo_respondido

	# El otro lado necesita el otro desvío y la otra rama, con su concha turquesa de George.
	var indice_otro: int = _indice_con_evento(rama_otra, "estatua")
	var puede_cruzar: bool = desvio_otro != null and rama_otra != null and indice_otro >= 0

	if volver or not puede_cruzar:
		# Vuelta: por las mismas conchas (al revés) hasta la casilla donde estaba.
		var vuelta := PackedVector3Array()
		for i in range(pasos.size() - 2, -1, -1):
			vuelta.append(pasos[i])
		vuelta.append(inicio)
		await personaje.recorrer_puntos(vuelta)
		return

	# Cruce: rodea la estatua, baja por el puente del otro lado (al revés que la ida de
	# ese lado) y queda en la concha turquesa de George de la otra rama.
	var marcador_otro: Node3D = rama_otra.get_child(indice_otro) as Node3D
	var pasos_otro: PackedVector3Array = desvio_otro.pasos()
	var salida: PackedVector3Array = desvio.rodeo()
	for i in range(pasos_otro.size() - 2, -1, -1):
		salida.append(pasos_otro[i])
	salida.append(marcador_otro.global_position)
	await personaje.recorrer_puntos(salida)

	# Desde aquí el jugador sigue por la otra rama: cambia su camino, su casilla y su meta.
	personaje.usar_rama(rama_otra, indice_otro)
	EstadoJuego.fijar_casillas(jugador, personaje.indice_actual())
	EstadoJuego.fijar_meta(jugador, personaje.total_casillas())


# Posición (entre los hijos) del primer marcador de la rama con ese metadata/evento; -1 si no hay.
func _indice_con_evento(rama: Node3D, evento: String) -> int:
	if rama == null:
		return -1
	var indice: int = 0
	for hijo in rama.get_children():
		if hijo is Node3D:
			if str(hijo.get_meta("evento", "")) == evento:
				return indice
			indice += 1
	return -1


# ============================================================================
#  CONCHAS DE COLOR: pregunta + recompensa o castigo
# ============================================================================

# Si el jugador cayó en una concha verde, morada, naranja o rosada: hace la pregunta y
# aplica el premio (acierta) o el castigo (falla) de ese color.
func _efecto_concha(jugador: int) -> void:
	var marcador: Node = _marcador_de(jugador)
	if marcador == null:
		return
	var color: String = str(marcador.get_meta("color", ""))
	if not COLORES_CON_PREGUNTA.has(color):
		return

	var correcto: bool = await _hacer_pregunta(jugador)
	await _aplicar_efecto(jugador, color, correcto)

	# Un castigo (concha rosada) pudo dejarlo sin corazones: segunda oportunidad.
	if _partida_terminada:
		return
	if EstadoJuego.vidas_de(jugador) <= 0:
		var sigue: bool = await _segunda_oportunidad(jugador)
		if not sigue:
			await _terminar_partida(2 if jugador == 1 else 1, jugador)


# Muestra la pregunta de Correcto/Incorrecto y devuelve lo que marcaron.
func _hacer_pregunta(jugador: int) -> bool:
	_poner_camara(jugador)
	preguntas.mostrar_pregunta(jugador)
	# Mientras la pregunta está en pantalla suena su loop y baja la música de fondo.
	Sonidos.pregunta_empezar()
	# Esperamos a que marquen Correcto/Incorrecto; la señal trae la respuesta.
	var es_correcto: bool = await preguntas.resultado_marcado
	Sonidos.pregunta_terminar()
	Sonidos.sfx("correcto" if es_correcto else "incorrecto")
	# Cuenta para el resumen final (incluye las preguntas de la segunda oportunidad).
	EstadoJuego.registrar_respuesta(jugador, es_correcto)
	return es_correcto


# Aplica la recompensa o el castigo del color de la concha.
func _aplicar_efecto(jugador: int, color: String, correcto: bool) -> void:
	var nombre: String = "Concha %s" % NOMBRE_COLOR[color]
	# Regla general: fallar cualquier pregunta quita 1 corazón, sea cual sea el color.
	# Después se aplica, además, el castigo propio del color (casillas o sucres).
	if not correcto:
		EstadoJuego.restar_vida(jugador)
	match color:
		"verde", "azul":
			var n: int = casillas_verde if color == "verde" else casillas_morada
			var texto_casillas: String = "1 casilla" if n == 1 else "%d casillas" % n
			if correcto:
				await _avisar("%s: ¡avanzas %s más!" % [nombre, texto_casillas])
				await _desplazar(jugador, n)
			else:
				await _avisar("%s: pierdes 1 corazón y retrocedes %s" % [nombre, texto_casillas])
				await _desplazar(jugador, -n)
		"naranja":
			if correcto:
				# Primero el premio y las monedas, para que se vean con la cámara todavía
				# enfocada en este jugador; el aviso se muestra después.
				EstadoJuego.sumar_valor_sucres(jugador, sucres_naranja)
				_lanzar_monedas(jugador)
				await _avisar("%s: ¡ganas %d sucres!" % [nombre, sucres_naranja])
			elif EstadoJuego.valor_sucres[jugador] <= 0:
				# Sin sucres que perder: solo el corazón de la regla general.
				await _avisar("%s: pierdes 1 corazón" % nombre)
			else:
				var perdidos: int = EstadoJuego.restar_valor_sucres(jugador, sucres_naranja)
				await _avisar("%s: pierdes 1 corazón y %d sucres" % [nombre, perdidos])
		"rosa":
			var n_c: int = corazones_rosada
			var texto_corazones: String = "1 corazón" if n_c == 1 else "%d corazones" % n_c
			if correcto:
				await _avisar("%s: ¡ganas %s!" % [nombre, texto_corazones])
				EstadoJuego.sumar_vida(jugador, n_c)
			else:
				# Aquí el castigo del color es el mismo corazón de la regla general.
				await _avisar("%s: pierdes 1 corazón" % nombre)


# Muestra un aviso en el HUD y espera a que termine (si el nivel no tiene HUD, no hace nada).
func _avisar(texto: String) -> void:
	if hud != null:
		await hud.mostrar_aviso(texto, duracion_aviso)


# ============================================================================
#  SEGUNDA OPORTUNIDAD (cuando un jugador se queda sin corazones)
# ============================================================================

# En orden, cada paso solo si falla el anterior:
#   1) comprar un corazón por 'precio_corazon' sucres (si le alcanza y quiere);
#   2) lanzar el dado dos veces y sacar el mismo número (probabilidad_dado_igual);
#   3) acertar 'preguntas_seguidas' preguntas seguidas.
# Si lo logra, sigue jugando con 1 corazón. Devuelve false si pierde definitivamente.
func _segunda_oportunidad(jugador: int) -> bool:
	_poner_camara(jugador)
	if hud == null:
		return false

	# 1) Comprar un corazón.
	if EstadoJuego.valor_sucres_de(jugador) >= precio_corazon:
		hud.mostrar_dialogo(
			"¡Sin corazones!",
			"Te quedaste sin corazones. ¿Quieres comprar uno por %d sucres para seguir jugando?" % precio_corazon,
			"Sí, comprarlo",
			"No, probar suerte")
		var compra: bool = await hud.dialogo_respondido
		if compra and EstadoJuego.gastar_valor_sucres(jugador, precio_corazon):
			EstadoJuego.sumar_vida(jugador, 1)
			await _avisar("¡Compraste un corazón y sigues en el juego!")
			return true

	# 2) El dado: dos tiradas seguidas con el mismo número.
	hud.mostrar_dialogo(
		"Segunda oportunidad",
		"Lanza el dado dos veces seguidas. Si sacas el MISMO número las dos veces, sigues jugando.",
		"¡A lanzar!")
	await hud.dialogo_respondido
	var exito: bool = randf() < probabilidad_dado_igual
	var salio_igual: bool = await dado.intentar_pareja(jugador, exito)
	if salio_igual:
		EstadoJuego.sumar_vida(jugador, 1)
		await _avisar("¡Mismo número! Recuperas un corazón y sigues en el juego")
		return true

	# 3) Preguntas seguidas: basta una incorrecta para perder.
	hud.mostrar_dialogo(
		"Última oportunidad",
		"No salió igual. Para seguir jugando debes contestar bien %d preguntas seguidas. Si fallas una, pierdes." % preguntas_seguidas,
		"Empezar")
	await hud.dialogo_respondido
	for i in range(preguntas_seguidas):
		var acerto: bool = await _hacer_pregunta(jugador)
		if not acerto:
			return false
	EstadoJuego.sumar_vida(jugador, 1)
	await _avisar("¡Lo lograste! Recuperas un corazón y sigues en el juego")
	return true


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


# Enfoca al jugador indicado: con la cámara de película se acerca a él; si el nivel
# no la tiene, activa la cámara hija del personaje ("Camera3D" dentro del nodo).
func _poner_camara(jugador: int) -> void:
	var nodo: Node = _jugadores.get(jugador)
	if nodo == null:
		return
	if camara_juego != null and camara_juego.has_method("enfocar"):
		camara_juego.call("enfocar", nodo)
		return
	var camara := nodo.get_node_or_null("Camera3D") as Camera3D
	if camara != null:
		camara.make_current()


# Vuelve a la cámara general (si el nivel tiene una asignada).
func _poner_camara_general() -> void:
	if camara_juego != null and camara_juego.has_method("vista_general"):
		camara_juego.call("vista_general")
		return
	if camara_general != null:
		camara_general.make_current()


# Si se sale del nivel a mitad de una pregunta (por ejemplo, al reiniciar desde la
# pausa), hay que devolver la música a su volumen y apagar el loop.
func _exit_tree() -> void:
	Sonidos.pregunta_terminar()
