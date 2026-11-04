## Transicion al cruzar el espejo del jefe final (paso 19 de
## docs/propuesta-mundo-6.md §6.3): la pantalla SE VOLTEA EN HORIZONTAL durante
## duration_s (efecto de espejo por codigo: se estrecha hasta una linea y se abre
## invertida; shader assets/shaders/mirror_flip.gdshader sobre la pantalla) y
## emite finished. Tiempo real; procesa siempre. advance(dt) para las pruebas.
class_name MirrorFlip
extends CanvasLayer

const SHADER_PATH: String = "res://assets/shaders/mirror_flip.gdshader"

signal finished

var duration_s: float = 0.4
var auto_process: bool = true

var _t: float = 0.0
var _done: bool = false
var _rect: ColorRect
var _material: ShaderMaterial


## Empieza la transicion como hija de `host`.
static func play(host: Node, seconds: float) -> MirrorFlip:
	var flip := MirrorFlip.new()
	flip.name = "MirrorFlip"
	flip.duration_s = maxf(seconds, 0.01)
	host.add_child(flip)
	return flip


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.name = "Flip"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(SHADER_PATH):
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER_PATH) as Shader
		_rect.material = _material
	else:
		_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	add_child(_rect)


func _process(delta: float) -> void:
	if auto_process:
		advance(delta)


func get_progress() -> float:
	return clampf(_t / duration_s, 0.0, 1.0)


func is_done() -> bool:
	return _done


func advance(dt: float) -> void:
	if _done:
		return
	_t += dt
	if _material != null:
		_material.set_shader_parameter(&"progress", get_progress())
	if _t >= duration_s:
		_done = true
		finished.emit()
