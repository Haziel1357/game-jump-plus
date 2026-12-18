class_name Dado
extends CanvasLayer

# Dado de turnos: en cada turno tira UN solo jugador y el número que saca es la
# cantidad de casillas que avanzará si acierta la pregunta.
# Uso desde quien coordina los turnos:  var numero: int = await dado.tirar(1)

# Duración total de la animación y cada cuánto cambia la cara (en segundos).
@export var duracion_animacion: float = 2.0
@export var intervalo_numeros: float = 0.08

# Las 6 imágenes del dado, EN ORDEN: la posición 0 es la cara del 1,
# la 1 es la cara del 2... y la 5 es la cara del 6. Se asignan en el Inspector.
@export var caras: Array[Texture2D] = []

# Referencias a los nodos hijos ($ significa "busca este hijo por su nombre").
@onready var dado_1: TextureRect = $DadoJugador1
@onready var boton_lanzar_1: Button = $BotonLanzar
@onready var dado_2: TextureRect = $DadoJugador2
@onready var boton_lanzar_2: Button = $BotonLanzar2
@onready var etiqueta_resultado: Label = $EtiquetaResultado
@onready var ventana_resultado: Panel = $VentanaResultado
@onready var boton_continuar: Button = $VentanaResultado/BotonOmitir


func _ready() -> void:
	if caras.size() != 6:
		push_error("Dado: asigna las 6 caras del dado en el Inspector (hay %d)." % caras.size())
	# El dado solo aparece cuando le toca tirar a alguien.
	_ocultar_todo()
	visible = false


## Le toca tirar al jugador indicado (1 o 2): muestra su botón, espera a que lo pulse,
## anima el dado y devuelve el número (1 a 6). Hay que llamarla con 'await'.
func tirar(jugador: int) -> int:
	var numero: int = await _tirada(jugador, "¡Jugador %d sacó un %%d!" % jugador, 0)
	_ocultar_todo()
	visible = false
	return numero


## Segunda oportunidad: el jugador lanza el dado DOS veces seguidas y debe sacar el mismo
## número. 'exito' ya viene decidido (así la probabilidad es exactamente la que se
## configure): si es true las dos tiradas salen iguales, si no salen distintas.
## Devuelve 'exito'. Hay que llamarla con 'await'.
func intentar_pareja(jugador: int, exito: bool) -> bool:
	var primero: int = await _tirada(jugador, "Primera tirada: ¡un %d!", 0)
	# El segundo número se elige para que cumpla (o no) lo decidido.
	var segundo: int = primero
	if not exito:
		segundo = (primero + randi_range(1, 5) - 1) % 6 + 1
	var texto_final: String = "Segunda tirada: ¡un %d! "
	texto_final += "¡Son iguales!" if exito else "No son iguales..."
	await _tirada(jugador, texto_final, segundo)
	_ocultar_todo()
	visible = false
	return exito


# Una tirada completa: botón -> animación -> resultado -> "Continuar".
# 'formato' lleva un %d donde va el número. Si 'numero_forzado' es 0 sale al azar.
func _tirada(jugador: int, formato: String, numero_forzado: int) -> int:
	_ocultar_todo()
	visible = true

	var boton: Button = boton_lanzar_1 if jugador == 1 else boton_lanzar_2
	var dado: TextureRect = dado_1 if jugador == 1 else dado_2

	boton.show()
	await boton.pressed
	boton.hide()

	dado.show()
	var numero: int = await _animar_dado(dado, numero_forzado)

	# Se muestra el resultado y se espera a que el jugador pulse "Continuar".
	etiqueta_resultado.text = formato % numero
	boton_continuar.text = "Continuar"
	etiqueta_resultado.show()
	ventana_resultado.show()
	await boton_continuar.pressed
	return numero


# Esconde todos los elementos del dado (cada turno se vuelven a mostrar los necesarios).
func _ocultar_todo() -> void:
	dado_1.hide()
	dado_2.hide()
	boton_lanzar_1.hide()
	boton_lanzar_2.hide()
	etiqueta_resultado.hide()
	ventana_resultado.hide()


# Muestra caras al azar en el dado durante 'duracion_animacion' segundos
# y devuelve el número final (el forzado, si se indicó). Usa 'await', así que es una
# función que "espera".
func _animar_dado(dado: TextureRect, numero_forzado: int = 0) -> int:
	var tiempo: float = 0.0
	Sonidos.iniciar_loop("lanzar_dado")
	while tiempo < duracion_animacion:
		_mostrar_cara(dado, randi_range(1, 6))
		# Esperamos un ratito sin congelar el juego.
		await get_tree().create_timer(intervalo_numeros, false).timeout
		tiempo += intervalo_numeros

	var numero_final: int = numero_forzado if numero_forzado > 0 else randi_range(1, 6)
	_mostrar_cara(dado, numero_final)
	# Termina de rodar: se corta el loop y suena el sonido del número final.
	Sonidos.detener_loop("lanzar_dado")
	Sonidos.sfx("resultado")
	return numero_final


# Pone en el dado la imagen del número indicado (1 a 6).
# Como la lista empieza en 0, la cara del número N está en la posición N - 1.
func _mostrar_cara(dado: TextureRect, numero: int) -> void:
	if caras.size() == 6:
		dado.texture = caras[numero - 1]


# Si se sale de la escena a mitad de una tirada (por ejemplo, al reiniciar desde la
# pausa), el loop de los dados no debe quedarse sonando.
func _exit_tree() -> void:
	Sonidos.detener_loop("lanzar_dado")
