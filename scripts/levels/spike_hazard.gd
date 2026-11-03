## Pinchos (tipo `^` del level-builder): Area de dano que coloca
## tools/build_level.py sobre cada tramo horizontal de pinchos del grid (el tile
## del TileSet no tiene colision). Al tocar a Isak le quita `damage` de Sync Rate
## con su golpe normal (retroceso e invulnerabilidad de 1 s); si sigue dentro,
## vuelve a danar cuando acaba la invulnerabilidad. Valores en data/hazards.json.
## Pinchos ocultos por un filtro del Mundo 3 (2026-10-26, FilterZone,
## docs/propuesta-mundo-3.md §3.2): hidden_by_filter y knockback_direction (el
## retroceso va siempre hacia la entrada del filtro: -1 izquierda, 1 derecha);
## el dano (10) lo pone tools/build_level.py desde la seccion filter_zone.
class_name SpikeHazard
extends Area2D

const DATA_PATH: String = "res://data/hazards.json"
const GROUP: StringName = &"hazard"
## Forma del diente del tile (tools/gen_tileset_mundo1.py): base a TOOTH_BASE y punta a
## TOOTH_APEX del alto de la celda, dos dientes de media celda por celda.
const TOOTH_BASE: float = 56.0 / 64.0
const TOOTH_APEX: float = 24.0 / 64.0

## Dano en puntos de Sync Rate (negativo = el de data/hazards.json).
@export var damage: float = -1.0
## Oculto bajo un filtro (solo informativo: la Area dana igual).
@export var hidden_by_filter: bool = false
## Direccion fija del retroceso (0 = hacia atras de Isak, lo de siempre).
@export var knockback_direction: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	if damage < 0.0:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if data is Dictionary:
			damage = float((data as Dictionary).get("spikes", {}).get("damage", 0.0))
		else:
			push_error("SpikeHazard: no se pudo leer %s" % DATA_PATH)
			damage = 0.0


func _physics_process(_delta: float) -> void:
	for body: Node2D in get_overlapping_bodies():
		if body is Isak:
			hit(body as Isak)


## Golpea a Isak (si no es invulnerable). Devuelve verdadero si le ha danado.
func hit(isak: Isak) -> bool:
	var direction: float = knockback_direction if not is_zero_approx(knockback_direction) else -isak.facing
	if not isak.take_hit(direction):
		return false
	GameState.apply_sync_damage(damage)
	return true


## Rectangulos globales de las Areas de dano de este tramo (sus CollisionShape2D
## rectangulares activas).
func get_damage_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for child: Node in get_children():
		var cs := child as CollisionShape2D
		if cs != null and cs.shape is RectangleShape2D and not cs.disabled:
			var size: Vector2 = (cs.shape as RectangleShape2D).size
			out.append(Rect2(cs.global_position - size * 0.5, size))
	return out


## Silueta global de los pinchos de este tramo: un triangulo por diente.
func get_teeth(tile: float = 64.0) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for rect: Rect2 in get_damage_rects():
		out.append_array(teeth_of_rect(rect, tile))
	return out


## Silueta de los pinchos que cubre el Area de dano `rect` (global; 2026-11-03, bug
## del usuario: por encima de un velo —Modo oscuro del Mundo 4, flash del Influencer
## del Mundo 3— se veia el RECUADRO del Area, no el pincho). Un triangulo por diente
## con la forma del tile; volteados en los de techo (Area pegada al techo de su celda).
## Quien dibuje lo que dana por encima de un velo usa esto, nunca el rectangulo.
static func teeth_of_rect(rect: Rect2, tile: float = 64.0) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var t: float = maxf(tile, 1.0)
	var ceiling: bool = is_zero_approx(fposmod(rect.position.y, t)) \
			and not is_zero_approx(fposmod(rect.end.y, t))
	var cell_top: float = floorf(rect.position.y / t) * t
	var base_y: float = cell_top + (t * (1.0 - TOOTH_BASE) if ceiling else t * TOOTH_BASE)
	var apex_y: float = cell_top + (t * (1.0 - TOOTH_APEX) if ceiling else t * TOOTH_APEX)
	var half: float = t * 0.5
	var x: float = rect.position.x
	while x + half <= rect.end.x + 0.5:
		out.append(PackedVector2Array([Vector2(x, base_y), Vector2(x + half * 0.5, apex_y),
				Vector2(x + half, base_y)]))
		x += half
	return out
