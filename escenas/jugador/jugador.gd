extends CharacterBody3D

# Compartido con la selección de jugador para que el color sea el mismo.
const TintePersonaje := preload("res://scripts/globales/tinte_personaje.gd")

@export var camino_node: Node3D
# Duración MÍNIMA de un salto (saltos cortos). Los largos (puentes) duran más:
# se calcula con 'metros_por_segundo' y nunca pasa de 'duracion_salto_maxima'.
@export var duracion_salto: float = 0.5
@export var duracion_salto_maxima: float = 1.6
@export var metros_por_segundo: float = 9.0
# Altura del arco en un salto corto; en saltos largos sube hasta el doble.
@export var altura_salto: float = 1.0
@export var desfase_altura: float = 0.5
@export var habilita_tecla_prueba: bool = true
@export var tecla_salto: StringName = &"ui_accept"
# Número de jugador (1 o 2) cuyo color de selección debe pintar este modelo.
# 0 = no pintar nada. Se asigna en el Inspector de la escena del nivel.
@export var numero_jugador: int = 0

# Nombres exactos de las animaciones configurables desde el Inspector
@export var anim_idle: StringName = &"Idle_Respiracion"
@export var anim_salto_360: StringName = &"Salto_360"
@export var anim_salto: StringName = &"Salto"
@export var anim_victoria: StringName = &"salto_Doble_giro"
@export var anim_negacion: StringName = &"Negacion"

# Malla 3D visual (Robot / ROBOT!_3) para rotar sin afectar la cámara hija
@export var nodo_visual: Node3D

# Cámara dinámica de Haziel (APAGADA: el juego usa las cámaras por personaje de Juan)
@export var camara_dinamica: bool = false
@export var camera_node: Camera3D
@export var velocidad_camara: float = 4.0
@export var distancia_cerca: Vector3 = Vector3(0, 1.8, 2.5)

var camara_activa: bool = false

var _puntos_path: PackedVector3Array = []
var _indice_siguiente: int = 0
var _saltando: bool = false
var _anim_player: AnimationPlayer = null
var _posicion_visual_base: Vector3 = Vector3.ZERO

static var _pos_camara_inicial: Vector3
static var _rot_camara_inicial: Vector3
static var _camara_inicial_guardada: bool = false


func _ready() -> void:
	_anim_player = _buscar_animation_player(self)
	if nodo_visual != null:
		_posicion_visual_base = nodo_visual.position
		_buscar_nombres_animaciones(nodo_visual)
	
	if camino_node != null:
		_puntos_path.clear()
		
		if camino_node is Path3D and (camino_node as Path3D).curve != null:
			var curva := (camino_node as Path3D).curve
			var transform_global := camino_node.global_transform
			for i in range(curva.point_count):
				_puntos_path.append(transform_global * curva.get_point_position(i))
		else:
			for hijo in camino_node.get_children():
				if hijo is Node3D:
					_puntos_path.append(hijo.global_position)

		if _puntos_path.size() > 0:
			global_position = _puntos_path[0] + Vector3(0, desfase_altura, 0)
			_indice_siguiente = 1
			_mirar_hacia_siguiente_punto()

	if camara_dinamica and camera_node == null:
		camera_node = get_viewport().get_camera_3d()

	if camara_dinamica and camera_node != null and not _camara_inicial_guardada:
		_pos_camara_inicial = camera_node.global_position
		_rot_camara_inicial = camera_node.global_rotation
		_camara_inicial_guardada = true

	_reproducir_animacion(anim_idle, 0.0)
	call_deferred("_mirar_hacia_siguiente_punto")


func _process(delta: float) -> void:
	if camara_dinamica and camara_activa and camera_node != null:
		var pos_deseada := global_position + (global_transform.basis * distancia_cerca)
		camera_node.global_position = camera_node.global_position.lerp(pos_deseada, delta * velocidad_camara)

	# Coloreado temporal dentro de la isla (ver tinte_personaje.gd).
	_pintar_modelo()


## Pinta el modelo de este personaje con el color elegido en la selección.
func _pintar_modelo() -> void:
	if numero_jugador <= 0:
		return
	TintePersonaje.aplicar(self, EstadoJuego.color_de(numero_jugador))


func _unhandled_input(event: InputEvent) -> void:
	if not habilita_tecla_prueba or _saltando:
		return

	if event.is_action_pressed(tecla_salto):
		avanzar_siguiente_punto()


## Cuántos saltos tiene su camino (marcadores - 1). Es lo que debe avanzar para ganar.
func total_casillas() -> int:
	return maxi(_puntos_path.size() - 1, 0)


func responder_correcto() -> void:
	camara_activa = camara_dinamica
	await avanzar_siguiente_punto()
	camara_activa = false


func responder_incorrecto() -> void:
	if _saltando:
		return
		
	_saltando = true
	camara_activa = camara_dinamica
	_resetear_posicion_visual()

	if _anim_player != null and _anim_player.has_animation(anim_negacion):
		_reproducir_animacion(anim_negacion, 0.12)
		await _anim_player.animation_finished
	else:
		await get_tree().create_timer(1.0).timeout
		
	_resetear_posicion_visual()
	_saltando = false
	camara_activa = false
	_reproducir_animacion(anim_idle, 0.15)


func avanzar_siguiente_punto() -> void:
	if _saltando or _puntos_path.size() < 2 or _indice_siguiente >= _puntos_path.size():
		return

	var destino := _puntos_path[_indice_siguiente] + Vector3(0, desfase_altura, 0)
	var es_ultimo_punto := (_indice_siguiente == _puntos_path.size() - 1)
	_indice_siguiente += 1
	
	await _realizar_secuencia_salto(destino, es_ultimo_punto)


func _realizar_secuencia_salto(destino: Vector3, es_victoria: bool) -> void:
	_saltando = true
	var origen := global_position

	# 1. Orientar hacia el destino
	_resetear_posicion_visual()
	_orientar_visual_hacia(destino)

	# 2. Celebración acierto (Salto_360 en el sitio)
	if _anim_player != null and _anim_player.has_animation(anim_salto_360):
		var duracion_360 := _anim_player.get_animation(anim_salto_360).length
		_reproducir_animacion(anim_salto_360, 0.08, 1.2)
		var espera_360 := maxf((duracion_360 / 1.2) * 0.82, 0.1)
		await get_tree().create_timer(espera_360).timeout

	_resetear_posicion_visual()
	_orientar_visual_hacia(destino)

	# 3. Salto parabólico con transición temprana a Idle en el punto más alto para aterrizar limpio
	# La duración y la altura dependen de la distancia horizontal (los puentes son largos).
	var distancia := Vector2(destino.x - origen.x, destino.z - origen.z).length()
	var duracion := clampf(distancia / maxf(metros_por_segundo, 0.1), duracion_salto, maxf(duracion_salto, duracion_salto_maxima))
	var altura := altura_salto * clampf(distancia / 6.0, 1.0, 2.0)

	var velocidad_salto := 1.0
	if _anim_player != null and _anim_player.has_animation(anim_salto):
		var duracion_clip := _anim_player.get_animation(anim_salto).length
		if duracion_clip > 0.0 and duracion > 0.0:
			velocidad_salto = (duracion_clip * 0.75) / duracion

	_reproducir_animacion(anim_salto, 0.06, velocidad_salto)
	var tiempo := 0.0
	var empezo_aterrizaje := false

	while tiempo < duracion:
		tiempo += get_process_delta_time()
		var t := clampf(tiempo / duracion, 0.0, 1.0)

		var altura_arco := 4.0 * altura * t * (1.0 - t)
		var pos_base := origen.lerp(destino, t)
		global_position = pos_base + Vector3(0, altura_arco, 0)
		_orientar_visual_hacia(destino)

		# Justo al empezar a descender (t >= 0.55), mezcla hacia Idle para caer con los pies firmes
		if t >= 0.55 and not empezo_aterrizaje:
			empezo_aterrizaje = true
			if not es_victoria:
				_reproducir_animacion(anim_idle, 0.22)

		await get_tree().process_frame

	global_position = destino
	_resetear_posicion_visual()

	# 4. Victoria si llega al final
	if es_victoria:
		if _anim_player != null and _anim_player.has_animation(anim_victoria):
			_reproducir_animacion(anim_victoria, 0.12)
			await _anim_player.animation_finished
			_resetear_posicion_visual()

	_saltando = false
	_mirar_hacia_siguiente_punto()
	if es_victoria:
		_reproducir_animacion(anim_idle, 0.15)


# AMBOS modelos (Robot y ROBOT!_3) tienen su frente en +Z, por eso use_model_front = true en ambos
func _orientar_visual_hacia(punto_objetivo: Vector3) -> void:
	if nodo_visual == null:
		return
	var dir := punto_objetivo - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		nodo_visual.look_at(global_position + dir, Vector3.UP, true)


func _mirar_hacia_siguiente_punto() -> void:
	if _puntos_path.size() > 1 and _indice_siguiente < _puntos_path.size():
		var siguiente := _puntos_path[_indice_siguiente] + Vector3(0, desfase_altura, 0)
		_orientar_visual_hacia(siguiente)


func _buscar_nombres_animaciones(modelo: Node3D) -> void:
	if _anim_player == null:
		_anim_player = _buscar_animation_player(modelo)

	if _anim_player != null:
		var lista := _anim_player.get_animation_list()

		if not _anim_player.has_animation(anim_salto):
			for nombre in lista:
				var lower := String(nombre).to_lower()
				if ("salto" in lower or "jump" in lower) and not ("360" in lower or "720" in lower or "doble" in lower):
					anim_salto = nombre
					break

		if not _anim_player.has_animation(anim_idle):
			for nombre in lista:
				if "idle" in String(nombre).to_lower():
					anim_idle = nombre
					break


func restablecer_camara_principal() -> void:
	camara_activa = false
	if camara_dinamica and camera_node != null and _camara_inicial_guardada:
		var tween := create_tween().set_parallel(true)
		tween.tween_property(camera_node, "global_position", _pos_camara_inicial, 1.2).set_trans(Tween.TRANS_SINE)
		tween.tween_property(camera_node, "global_rotation", _rot_camara_inicial, 1.2).set_trans(Tween.TRANS_SINE)


func _resetear_posicion_visual() -> void:
	if nodo_visual != null:
		nodo_visual.position = _posicion_visual_base


func usar_modelo(modelo: Node3D, _invertir: bool = false) -> void:
	nodo_visual = modelo
	_posicion_visual_base = modelo.position
	_anim_player = _buscar_animation_player(modelo)
	_buscar_nombres_animaciones(modelo)
	_mirar_hacia_siguiente_punto()
	call_deferred("_mirar_hacia_siguiente_punto")
	_reproducir_animacion(anim_idle, 0.0)


func _reproducir_animacion(nombre_anim: StringName, mezcla: float = 0.12, velocidad: float = 1.0) -> void:
	if _anim_player == null:
		_anim_player = _buscar_animation_player(self)

	if _anim_player != null and _anim_player.has_animation(nombre_anim):
		var anim := _anim_player.get_animation(nombre_anim)
		if anim != null:
			if nombre_anim == anim_idle:
				anim.loop_mode = Animation.LOOP_LINEAR
			else:
				anim.loop_mode = Animation.LOOP_NONE

		_anim_player.play(nombre_anim, mezcla, velocidad)


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	
	for hijo in nodo.get_children():
		var res := _buscar_animation_player(hijo)
		if res != null:
			return res
			
	return null
