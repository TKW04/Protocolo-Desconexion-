## Foto de la galeria del Mundo 6 «La Nube» (paso 4 de docs/propuesta-mundo-6.md §11,
## §3.5; tipo `gallery_photo` de data/world6_objects.json, valores en su seccion
## `gallery_photo`). Plataforma: marco de width_tiles x 1 (3 x 1) desde su celda (x, y)
## con la foto BORROSA del recuerdo (la ilustracion Cache, memory_art_w<n>_cache.png).
## `memory` = "boss_w<n>_l1": ENCENDIDA y SOLIDA (de una via no: solida entera) con el
## marco en el color del Debug de su mundo si el recuerdo esta en GameState.memories; si no,
## contorno discontinuo y SIN colision. Se enciende sola al obtener el recuerdo
## (EventBus.memory_obtained). Aspecto PROVISIONAL por codigo con la ilustracion real.
class_name GalleryPhoto
extends StaticBody2D

const GROUP: StringName = &"gallery_photo"
const LAYER_WORLD: int = 1

## Se enciende (true) o se apaga (false).
signal lit_changed(lit: bool)

@export var object_id: StringName = &""
## Recuerdo de jefe que la enciende (boss_w<n>_l1).
@export var memory: StringName = &"boss_w1_l1"
@export_range(1, 6) var width_tiles: int = 3

var _cfg: Dictionary = World6ObjectsConfig.section("gallery_photo")
var _lit: bool = false
var _shape: CollisionShape2D
var _texture: Texture2D


func _ready() -> void:
	add_to_group(GROUP)
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	_shape.shape = rect
	add_child(_shape)
	var path: String = String(_cfg.get("art_pattern", "res://assets/sprites/ui/memories/memory_art_w%d_cache.png")) \
		% get_memory_world()
	if ResourceLoader.exists(path):
		_texture = load(path) as Texture2D
	EventBus.memory_obtained.connect(_on_memory_obtained)
	refresh()


## Mundo del recuerdo (el n de boss_w<n>_l...); 0 si no se reconoce.
func get_memory_world() -> int:
	var s := String(memory)
	if not s.begins_with("boss_w"):
		return 0
	return int(s.substr(6, 1))


func is_lit() -> bool:
	return _lit


func is_solid() -> bool:
	return collision_layer != 0


func get_size() -> Vector2:
	var t: float = World6ObjectsConfig.tile_size()
	return Vector2(float(width_tiles) * t, float(_cfg.get("height_px", 32.0)))


## Rectangulo global de la plataforma (arriba de su celda).
func get_platform_rect() -> Rect2:
	return Rect2(global_position, get_size())


func get_frame_color() -> Color:
	return HudConfig.shared().debug_color_for_world(get_memory_world())


func is_help_available() -> bool:
	return true


## Vuelve a mirar si el recuerdo esta (al cargar, al obtenerlo y en las pruebas).
func refresh() -> void:
	var lit: bool = GameState.has_memory(memory)
	collision_layer = LAYER_WORLD if lit else 0
	var size: Vector2 = get_size()
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = size * 0.5
	_shape.disabled = not lit
	if lit != _lit:
		_lit = lit
		lit_changed.emit(lit)
	queue_redraw()


func _on_memory_obtained(memory_id: StringName) -> void:
	if memory_id == memory:
		refresh()


func _c(name: String, fallback: String) -> Color:
	return World6ObjectsConfig.color(String(_cfg.get("colors", {}).get(name, name)), Color(fallback))


func _draw() -> void:
	var size: Vector2 = get_size()
	var rect := Rect2(Vector2.ZERO, size)
	if _lit:
		draw_rect(rect, _c("frame_back", "#1e2430"))
		if _texture != null:
			draw_texture_rect(_texture, rect.grow(-4.0), false, Color(1.0, 1.0, 1.0, float(_cfg.get("photo_alpha", 0.85))))
		draw_rect(rect, get_frame_color(), false, float(_cfg.get("frame_px", 3.0)))
		return
	# Apagada: contorno discontinuo y la foto casi invisible (sin colision).
	var dim: Color = _c("frame_off", "#7d8698")
	if _texture != null:
		draw_texture_rect(_texture, rect.grow(-4.0), false, Color(1.0, 1.0, 1.0, float(_cfg.get("photo_off_alpha", 0.15))))
	var dash: float = float(_cfg.get("dash_px", 10.0))
	var gap: float = float(_cfg.get("gap_px", 6.0))
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	for i: int in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length: float = a.distance_to(b)
		var d: float = 0.0
		while d < length:
			draw_line(a.lerp(b, d / length), a.lerp(b, minf(d + dash, length) / length), dim, 2.0)
			d += dash + gap
