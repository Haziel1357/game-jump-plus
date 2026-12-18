extends CanvasLayer

# Dos placas, una por jugador (la 1 a la izquierda y la 2 a la derecha). Cada una
# muestra el retrato del personaje elegido, el número de vidas, el nombre y las casillas.

signal tienda_respondida(opcion: int)
# Se emite al pulsar un botón del diálogo: true = el botón de la izquierda ("Sí").
signal dialogo_respondido(acepta: bool)

@onready var _paneles: Dictionary = {1: $VidaJugador1, 2: $VidaJugador2}
@onready var _cartel_sucre: Label = $CartelSucre
@onready var _moneda_cartel: SubViewportContainer = $MonedaSucreCartel
@onready var _aviso: Label = $Aviso
@onready var _tienda: Control = $TiendaSucre
@onready var _saldo_tienda: Label = $TiendaSucre/Saldo
@onready var _boton_corazon_1: Button = $TiendaSucre/BotonCorazon1
@onready var _boton_corazon_2: Button = $TiendaSucre/BotonCorazon2
@onready var _boton_cerrar_tienda: Button = $TiendaSucre/BotonCerrar
@onready var _dialogo: Control = $Dialogo
@onready var _dialogo_titulo: Label = $Dialogo/Centro/Marco/Contenido/Titulo
@onready var _dialogo_texto: Label = $Dialogo/Centro/Marco/Contenido/Texto
@onready var _dialogo_boton_si: Button = $Dialogo/Centro/Marco/Contenido/Botones/BotonSi
@onready var _dialogo_boton_no: Button = $Dialogo/Centro/Marco/Contenido/Botones/BotonNo

var _cartel_sucre_id: int = 0
var _aviso_id: int = 0


func _ready() -> void:
	EstadoJuego.vidas_cambiadas.connect(_on_vidas_cambiadas)
	EstadoJuego.casillas_cambiadas.connect(_on_casillas_cambiadas)
	EstadoJuego.sucres_cambiados.connect(_on_sucres_cambiados)
	_boton_corazon_1.pressed.connect(_responder_tienda.bind(1))
	_boton_corazon_2.pressed.connect(_responder_tienda.bind(2))
	_boton_cerrar_tienda.pressed.connect(_responder_tienda.bind(0))
	_dialogo_boton_si.pressed.connect(_responder_dialogo.bind(true))
	_dialogo_boton_no.pressed.connect(_responder_dialogo.bind(false))
	for jugador in _paneles:
		_poner_icono(jugador)
		_refrescar_jugador(jugador)


# Pone en la placa los datos actuales del jugador.
func _refrescar_jugador(jugador: int) -> void:
	_paneles[jugador].get_node("Vidas").text = str(EstadoJuego.vidas_de(jugador))
	_paneles[jugador].get_node("Nombre").text = EstadoJuego.nombre_de(jugador)
	_refrescar_casillas(jugador)
	_refrescar_sucres(jugador)


# Ejemplo: "Casillas 3/6"
func _refrescar_casillas(jugador: int) -> void:
	_paneles[jugador].get_node("Casillas").text = "Casillas %d/%d" % [EstadoJuego.obtener_casillas(jugador), EstadoJuego.meta_de(jugador)]


# Muestra la cantidad real de sucres (100 por moneda).
func _refrescar_sucres(jugador: int) -> void:
	var total: int = EstadoJuego.valor_sucres_de(jugador)
	_paneles[jugador].get_node("Sucres").text = "Sucres: %d" % total


## Muestra durante un momento cuántos sucres ganó un jugador.
## 'retardo' espera a que termine el banner de la respuesta antes de aparecer.
func mostrar_cartel_sucre(jugador: int, cantidad: int, retardo: float = 0.0) -> void:
	_cartel_sucre_id += 1
	var id_actual: int = _cartel_sucre_id
	# El cartel muestra los sucres reales, no el número de monedas.
	var total: int = cantidad * EstadoJuego.VALOR_SUCRE
	var texto: String = "¡%s gana %d SUCRES!" % [EstadoJuego.nombre_de(jugador), total]
	if retardo > 0.0:
		await get_tree().create_timer(retardo).timeout
	# Si llega otro premio antes, este cartel se descarta.
	if id_actual != _cartel_sucre_id:
		return
	_cartel_sucre.text = texto
	_cartel_sucre.visible = true
	_moneda_cartel.visible = true
	await get_tree().create_timer(2.4).timeout
	if id_actual == _cartel_sucre_id:
		_cartel_sucre.visible = false
		_moneda_cartel.visible = false


## Muestra la tienda con el saldo real del jugador.
func mostrar_tienda(saldo: int) -> void:
	_saldo_tienda.text = "Sucres: %d" % saldo
	_boton_corazon_1.disabled = saldo < 50
	_boton_corazon_2.disabled = saldo < 100
	_tienda.visible = true
	if not _boton_corazon_2.disabled:
		_boton_corazon_2.grab_focus.call_deferred()
	elif not _boton_corazon_1.disabled:
		_boton_corazon_1.grab_focus.call_deferred()
	else:
		_boton_cerrar_tienda.grab_focus.call_deferred()


## Devuelve la opción elegida: 0=cerrar, 1=un corazón, 2=dos corazones.
func _responder_tienda(opcion: int) -> void:
	_tienda.visible = false
	tienda_respondida.emit(opcion)


## Muestra un aviso corto en pantalla (por ejemplo, el efecto de una concha) y espera
## 'segundos' antes de ocultarlo. Se usa con: await hud.mostrar_aviso("texto")
func mostrar_aviso(texto: String, segundos: float = 2.0) -> void:
	_aviso_id += 1
	var id_actual: int = _aviso_id
	_aviso.text = texto
	_aviso.visible = true
	await get_tree().create_timer(segundos).timeout
	# Si llegó otro aviso mientras tanto, ese se encarga de ocultarlo.
	if id_actual == _aviso_id:
		_aviso.visible = false


## Muestra un cuadro de diálogo con título, texto y uno o dos botones.
## Si 'texto_no' está vacío solo sale el botón de la izquierda (un simple "Aceptar").
## Quien lo llama espera el resultado con: await hud.dialogo_respondido
func mostrar_dialogo(titulo: String, texto: String, texto_si: String, texto_no: String = "") -> void:
	_dialogo_titulo.text = titulo
	_dialogo_texto.text = texto
	_dialogo_boton_si.text = texto_si
	_dialogo_boton_no.text = texto_no
	_dialogo_boton_no.visible = not texto_no.is_empty()
	_dialogo.visible = true
	# El foco permite elegir con el teclado (Enter) además del ratón.
	_dialogo_boton_si.grab_focus.call_deferred()


func _responder_dialogo(acepta: bool) -> void:
	_dialogo.visible = false
	dialogo_respondido.emit(acepta)


# El retrato es el icono de vidas del personaje que eligió el jugador (personajes.json).
func _poner_icono(jugador: int) -> void:
	var datos: Dictionary = EstadoJuego.jugador_1 if jugador == 1 else EstadoJuego.jugador_2
	var indice: int = int(datos["personaje"])
	if indice < 0 or indice >= EstadoJuego.personajes.size():
		return
	var ruta: String = str(EstadoJuego.personajes[indice].get("icono_vidas", ""))
	if ruta.is_empty():
		return
	_paneles[jugador].get_node("Icono").texture = load(ruta) as Texture2D


func _on_vidas_cambiadas(jugador: int, vidas: int) -> void:
	_paneles[jugador].get_node("Vidas").text = str(vidas)


# Se llama cada vez que un jugador avanza (o se reinician las casillas).
func _on_casillas_cambiadas(jugador: int, _total: int) -> void:
	_refrescar_casillas(jugador)


# Se llama cuando un jugador gana sucres o se reinicia la partida.
func _on_sucres_cambiados(jugador: int, _total: int) -> void:
	_refrescar_sucres(jugador)
