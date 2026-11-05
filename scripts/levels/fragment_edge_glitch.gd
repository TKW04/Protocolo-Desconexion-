## Senal de un fragmento del mensaje sellado en el nivel (tanda K2 de
## docs/propuesta-kernel.md §4.2, 2026-11-04; PROPUESTA): franjas de glitch en los
## cuatro bordes de la pantalla cuando Isak esta a menos de radius_tiles del
## fragmento, mas fuertes al acercarse (intensity 0..1). Solo visual: no tapa el
## centro ni el HUD (capa por debajo de los avisos) y nunca usa rojo. Con «Reducir
## efectos» (GameState.reduce_low_sync_effects) las franjas no parpadean y se quedan
## en reduced_alpha. Eco no la ve (no es una ayuda). Ajustes en edge de la seccion
## memory_pickup.fragment de data/world1_objects.json. La crea MemoryPickup.
class_name FragmentEdgeGlitch
extends CanvasLayer

const TILE_PX: float = 64.0

## Punto del fragmento (global) que mide la distancia.
var source: Node2D
var _cfg: Dictionary = {}
var _canvas: Node2D
var _intensity: float = 0.0
var _time: float = 0.0
var _seed: int = 0
var _isak: Isak


func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	layer = int(_cfg.get("layer", 11))


func _ready() -> void:
	_canvas = Node2D.new()
	_canvas.name = "Canvas"
	_canvas.draw.connect(_draw_edges)
	add_child(_canvas)


func _process(delta: float) -> void:
	_time += delta
	var period: float = maxf(float(_cfg.get("period_s", 0.12)), 0.01)
	var step: int = floori(_time / period)
	var level: float = _measure()
	if not is_equal_approx(level, _intensity) or step != _seed:
		_intensity = level
		_seed = step
		_canvas.queue_redraw()


## 0 fuera del radio; 1 encima del fragmento.
func get_intensity() -> float:
	return _intensity


func is_reduced() -> bool:
	return GameState.reduce_low_sync_effects


## Alfa de las franjas con la intensidad actual (0 = no se ve).
func get_alpha() -> float:
	if _intensity <= 0.0:
		return 0.0
	if is_reduced():
		return float(_cfg.get("reduced_alpha", 0.18))
	return float(_cfg.get("alpha_max", 0.55)) * _intensity


func _measure() -> float:
	if source == null or not is_instance_valid(source) or not source.is_inside_tree():
		return 0.0
	if _isak == null or not is_instance_valid(_isak) or not _isak.is_inside_tree():
		_isak = LevelLookup.find_isak(source)
	if _isak == null:
		return 0.0
	var radius: float = float(_cfg.get("radius_tiles", 10)) * TILE_PX
	var dist: float = _isak.global_position.distance_to(source.global_position)
	return clampf(1.0 - dist / maxf(radius, 1.0), 0.0, 1.0)


func _draw_edges() -> void:
	var alpha: float = get_alpha()
	if alpha <= 0.0:
		return
	var view: Vector2 = _canvas.get_viewport_rect().size
	var depth: float = float(_cfg.get("depth_px", 28)) * (0.5 + 0.5 * _intensity)
	var stripes: int = maxi(int(_cfg.get("stripes", 5)), 1)
	var thick: Array = _cfg.get("stripe_px", [6, 3])
	var base := Color(String(_cfg.get("color", "#8a93a6")))
	var alt := Color(String(_cfg.get("color_alt", "#3dfff5")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 if is_reduced() else 7919 + _seed * 31
	for side: int in 4:
		for i: int in stripes:
			var h: float = float(thick[i % thick.size()])
			var color: Color = alt if i % 3 == 1 else base
			color.a = alpha * (1.0 if i % 2 == 0 else 0.6)
			var along: float = rng.randf_range(0.0, 1.0)
			var length: float = rng.randf_range(0.15, 0.4) * (view.x if side < 2 else view.y)
			var inset: float = rng.randf_range(0.0, depth)
			var rect: Rect2
			match side:
				0:  # arriba
					rect = Rect2(along * (view.x - length), inset, length, h)
				1:  # abajo
					rect = Rect2(along * (view.x - length), view.y - inset - h, length, h)
				2:  # izquierda
					rect = Rect2(inset, along * (view.y - length), h, length)
				_:  # derecha
					rect = Rect2(view.x - inset - h, along * (view.y - length), h, length)
			_canvas.draw_rect(Rect2(rect.position.round(), rect.size.round()), color)
