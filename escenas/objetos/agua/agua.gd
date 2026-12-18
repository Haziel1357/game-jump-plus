class_name Agua
extends MeshInstance3D

# Capa de agua decorativa. Va en un MeshInstance3D con una malla plana (PlaneMesh) grande.
# El nivel del agua se MANTIENE fijo durante toda la partida: ya no sube cuando alguien
# pierde una vida. Lo único que la mueve es la inundación final (ver inundar_hasta).

# Altura (eje Y) del agua durante toda la partida.
@export var altura_inicial: float = 0.1
# Si está activado, cuando un jugador se queda sin vidas el agua sube hasta él
# (animación de derrota). Desactívalo para que el agua no se mueva nunca.
@export var inundar_al_perder: bool = true
# Segundos que tarda la inundación final (cuando un jugador pierde todas sus vidas).
@export var duracion_inundacion: float = 2.5
# Cuánto por encima de la casilla del jugador debe llegar el agua al inundar.
@export var margen_inundacion: float = 0.4
# Color temporal del agua (celeste/mar). Si el nodo ya tiene un material, se usa ese.
@export var color_agua: Color = Color(0.1, 0.5, 0.75, 0.65)

var _tween: Tween


func _ready() -> void:
	_crear_material_si_falta()
	global_position.y = altura_inicial


# Si no le pusiste material en el editor, creamos uno azul transparente.
func _crear_material_si_falta() -> void:
	if material_override != null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = color_agua
	# TRANSPARENCY_ALPHA deja ver a través del agua.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.1
	material_override = material


# Inundación final: sube hasta la altura de la casilla de un jugador.
# Usa 'await' para que quien la llame pueda esperar a que termine.
func inundar_hasta(altura_casilla: float) -> void:
	if not inundar_al_perder:
		return
	# maxf evita que el agua baje si la casilla está más abajo del nivel actual.
	var altura: float = maxf(altura_casilla + margen_inundacion, global_position.y)
	await _mover_a(altura, duracion_inundacion)


# Sube (o baja) suavemente hasta 'altura' en 'segundos'.
func _mover_a(altura: float, segundos: float) -> void:
	# Si ya había una subida en curso, la cancelamos para no pelear con ella.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "global_position:y", altura, segundos)
	await _tween.finished
