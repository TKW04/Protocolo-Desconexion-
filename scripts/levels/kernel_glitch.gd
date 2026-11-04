## Aspecto Kernel de un nivel (paso 5 de docs/propuesta-kernel.md §2.1 y §8,
## 2026-11-04): «como si pasara algo con el mundo». tools/build_level.py lo pone
## detras de los tiles (justo encima del fondo) en los niveles con
## lap_look "kernel". Cada pocos segundos (interval_s, al azar con semilla fija)
## cruza la vista una rafaga de franjas horizontales de 1 px en el color de
## glitch (nunca rojo: rojo = dano) durante flash_s. SOLO ESTETICO: sin colision,
## sin tocar el juego. Con «Reducir efectos de Sync bajo» las franjas son mas
## tenues y menos frecuentes (reduced_*). Los carteles con una letra cambiada por
## «▒» los escribe el generador (tools/build_lap_level.py, sign_glitch del perfil).
## Valores en kernel_look de data/lap_profiles.json (orientativos, por script).
class_name KernelGlitch
extends Node2D

const PROFILES_PATH: String = "res://data/lap_profiles.json"
const DEFAULT_Z: int = -99

var interval_s: Vector2 = Vector2(3.0, 6.0)
var flash_s: float = 0.12
var lines: Vector2i = Vector2i(1, 3)
var color: Color = Color("#9fb4d0", 0.35)
var reduced_alpha_scale: float = 0.4
var reduced_interval_scale: float = 2.0

var _rng := RandomNumberGenerator.new()
var _wait: float = 0.0
var _flash_left: float = 0.0
var _rows: PackedFloat32Array = PackedFloat32Array()


## Seccion kernel_look del perfil de Kernel (vacia si falta).
static func look_config() -> Dictionary:
	if not FileAccess.file_exists(PROFILES_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES_PATH))
	if not data is Dictionary:
		return {}
	var lap: Variant = (data as Dictionary).get("2", {})
	return (lap as Dictionary).get("kernel_look", {}) if lap is Dictionary else {}


func _ready() -> void:
	z_index = DEFAULT_Z
	var cfg: Dictionary = look_config()
	var iv: Array = cfg.get("interval_s", [interval_s.x, interval_s.y])
	interval_s = Vector2(float(iv[0]), float(iv[1]))
	flash_s = float(cfg.get("flash_s", flash_s))
	var ln: Array = cfg.get("lines", [lines.x, lines.y])
	lines = Vector2i(int(ln[0]), int(ln[1]))
	color = Color(String(cfg.get("color", "#9fb4d0")), float(cfg.get("alpha", 0.35)))
	reduced_alpha_scale = float(cfg.get("reduced_alpha_scale", reduced_alpha_scale))
	reduced_interval_scale = float(cfg.get("reduced_interval_scale", reduced_interval_scale))
	_rng.seed = int(cfg.get("seed", 4747))
	_wait = _next_wait()


func is_reduced() -> bool:
	return GameState.reduce_low_sync_effects


## Color con el que se dibujan las franjas ahora (tenue con «Reducir efectos»).
func get_draw_color() -> Color:
	var c: Color = color
	if is_reduced():
		c.a *= reduced_alpha_scale
	return c


## Hay una rafaga en pantalla.
func is_flashing() -> bool:
	return _flash_left > 0.0


## Filas de la rafaga actual (fraccion 0-1 de la altura de la vista).
func get_rows() -> PackedFloat32Array:
	return _rows


func _next_wait() -> float:
	var wait: float = _rng.randf_range(interval_s.x, interval_s.y)
	return wait * (reduced_interval_scale if is_reduced() else 1.0)


## Avanza el reloj de las rafagas `delta` s (tiempo real; _process lo llama).
func step(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash_left = 0.0
			_rows = PackedFloat32Array()
			_wait = _next_wait()
			queue_redraw()
		return
	_wait -= delta
	if _wait <= 0.0:
		_flash_left = flash_s
		_rows = PackedFloat32Array()
		for i: int in _rng.randi_range(lines.x, lines.y):
			_rows.append(_rng.randf())
		queue_redraw()


func _process(delta: float) -> void:
	step(delta)
	if is_flashing():
		queue_redraw()


func _draw() -> void:
	if not is_flashing():
		return
	# Franjas en coordenadas de pantalla: la vista actual pasada al lienzo.
	var view: Rect2 = get_viewport_rect()
	var inv: Transform2D = get_canvas_transform().affine_inverse()
	var top_left: Vector2 = inv * view.position
	var bottom_right: Vector2 = inv * view.end
	var c: Color = get_draw_color()
	for f: float in _rows:
		var y: float = floorf(lerpf(top_left.y, bottom_right.y, f))
		draw_rect(Rect2(Vector2(top_left.x, y), Vector2(bottom_right.x - top_left.x, 1.0)), c)
