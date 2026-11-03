## Zona remix del Mundo 6 «La Nube» (paso 4 de docs/propuesta-mundo-6.md §11, §3.4;
## tipo `remix_zone` de data/world6_objects.json, valores en su seccion `remix_zone`).
## Region del nivel: `zone` = [columna, fila, ancho, alto] en celdas y `world` = 1-5.
## Con Isak (su centro) dentro:
## - el DEBUG toma el color de ese mundo (debug_colors de data/hud.json): el tinte de la
##   pantalla (DebugOverlay) y el contorno de lo revelado (HiddenPlatform) lo leen con
##   RemixZone.debug_world() / debug_color(); EventBus.remix_world_changed avisa al entrar
##   y salir (0 = fuera de toda zona: el Lavanda del Mundo 6);
## - la MUSICA anade el fragmento de ese tema: senales layer_started / layer_stopped con el
##   id mus_w6_layer_w<n> (el enlace con AudioManager llega con el audio, paso 25;
##   archivo ausente = silencio).
## Siempre (este o no Isak dentro), el FONDO deja ver por glitches el de ese mundo: franjas
## horizontales que cambian cada glitch_s con la textura o el color de `backgrounds`, al
## glitch_alpha (30 %), detras de lo jugable.
## SOLO ESTETICO (A16, decision del usuario 2026-11-03): ni el Debug ni nada mas cambia de
## comportamiento dentro; las piezas de ese mundo las coloca el nivel. Aspecto PROVISIONAL
## por codigo hasta el arte del paso 7.
class_name RemixZone
extends Node2D

const GROUP: StringName = &"remix_zone"

## Isak entra (true) o sale (false) de esta zona.
signal isak_inside_changed(inside: bool)
## Empieza / acaba la capa de musica de su mundo (mus_w6_layer_w<n>).
signal layer_started(music_id: StringName)
signal layer_stopped(music_id: StringName)

@export var object_id: StringName = &""
## [columna, fila, ancho, alto] en celdas (coordenadas del nivel).
@export var zone: Array = [0, 0, 1, 1]
## Mundo de origen (1-5).
@export_range(1, 5) var world: int = 1

## Isak (si es null se busca en el nivel).
var target: Isak

var _cfg: Dictionary = World6ObjectsConfig.section("remix_zone")
var _inside: bool = false
var _time: float = 0.0
var _texture: Texture2D
## Mundo de la zona con Isak dentro (0 = ninguna); lo comparten todas las zonas.
static var _active_world: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	z_as_relative = false
	z_index = int(_cfg.get("z_index", -40))
	var bg: Dictionary = (_cfg.get("backgrounds", {}) as Dictionary).get(str(world), {})
	var path: String = String(bg.get("texture", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		_texture = load(path) as Texture2D
	_update_inside()


func _exit_tree() -> void:
	if _inside:
		_inside = false
		layer_stopped.emit(get_music_id())
		_refresh_active()


func _physics_process(delta: float) -> void:
	advance(WorldTime.scaled_delta(delta))


## Avanza `dt` (tiempo del mundo): glitches y si Isak esta dentro.
func advance(dt: float) -> void:
	_time += dt
	_update_inside()
	queue_redraw()


# --- Consultas ---

func get_zone_rect() -> Rect2:
	var t: float = World6ObjectsConfig.tile_size()
	if zone.size() < 4:
		return Rect2()
	return Rect2(float(zone[0]) * t, float(zone[1]) * t, float(zone[2]) * t, float(zone[3]) * t)


func contains_point(point: Vector2) -> bool:
	return get_zone_rect().has_point(point)


func is_isak_inside() -> bool:
	return _inside


func get_music_id() -> StringName:
	return StringName(String(_cfg.get("music_prefix", "mus_w6_layer_w")) + str(world))


func get_debug_color() -> Color:
	return HudConfig.shared().debug_color_for_world(world)


func get_glitch_alpha() -> float:
	return float(_cfg.get("glitch_alpha", 0.3))


## Franjas del glitch de ahora (rectangulos locales), deterministas por el tiempo.
func get_glitch_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var rect: Rect2 = get_zone_rect()
	rect.position -= global_position
	var bands: int = int(_cfg.get("glitch_bands", 4))
	var step: int = int(floor(_time / maxf(float(_cfg.get("glitch_s", 0.5)), 0.05)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world, int(zone[0]) if zone.size() > 0 else 0, step])
	var band_h: float = float(_cfg.get("glitch_band_px", 24.0))
	for i: int in bands:
		var y: float = rect.position.y + rng.randf() * maxf(rect.size.y - band_h, 0.0)
		var w: float = rect.size.x * rng.randf_range(0.3, 1.0)
		var x: float = rect.position.x + rng.randf() * (rect.size.x - w)
		out.append(Rect2(x, y, w, band_h))
	return out


## Mundo cuyo Debug se usa ahora: el de la zona con Isak dentro, o 0 si ninguna.
static func debug_world() -> int:
	return _active_world


## Color del Debug ahora: el de la zona con Isak dentro o el del mundo actual.
static func debug_color() -> Color:
	var w: int = _active_world if _active_world > 0 else GameState.current_world
	return HudConfig.shared().debug_color_for_world(w)


## Zona remix que contiene `point` (null si ninguna).
static func zone_at(tree: SceneTree, point: Vector2) -> RemixZone:
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var z := node as RemixZone
		if z != null and z.contains_point(point):
			return z
	return null


# --- Interno ---

func _find_isak() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _update_inside() -> void:
	var isak: Isak = _find_isak()
	var inside: bool = isak != null and contains_point(isak.global_position + Vector2(0.0, -48.0))
	if inside == _inside:
		return
	_inside = inside
	isak_inside_changed.emit(inside)
	if inside:
		layer_started.emit(get_music_id())
	else:
		layer_stopped.emit(get_music_id())
	_refresh_active()


func _refresh_active() -> void:
	var w: int = 0
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var z := node as RemixZone
			if z != null and z.is_isak_inside():
				w = z.world
				break
	if w != _active_world:
		_active_world = w
		EventBus.remix_world_changed.emit(w)


func _draw() -> void:
	var alpha: float = get_glitch_alpha()
	var bg: Dictionary = (_cfg.get("backgrounds", {}) as Dictionary).get(str(world), {})
	var color := Color(String(bg.get("color", "#000000")), alpha)
	for r: Rect2 in get_glitch_rects():
		if _texture != null:
			draw_texture_rect(_texture, r, true, Color(1.0, 1.0, 1.0, alpha))
		else:
			draw_rect(r, color)
		# Filo de la franja en el color del Debug de ese mundo (se lee de un vistazo).
		draw_line(r.position, Vector2(r.end.x, r.position.y), Color(get_debug_color(), alpha), 2.0)
