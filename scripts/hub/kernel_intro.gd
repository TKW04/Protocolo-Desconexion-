## Llegada a Kernel (paso 2 de docs/propuesta-kernel.md §1.2, 2026-11-04; textos en
## kernel_intro de data/hub.json, PROPUESTOS). HubRoom lo crea en Kernel mientras
## no se haya visto (seen_notices "kernel_intro"). La primera vez que se recupera
## la Papelera en Kernel (EventBus.trash_recovered):
## 1. la carpeta de burst_world (M1) hace una rafaga de glitch de burst_s (las
##    demas ya se ven «desactivadas» por HubWorlds.kernel_look; la camara no se
##    mueve);
## 2. Eco (atenuado) dice sus lineas importantes (pausan, como siempre);
## 3. Calc, si se conoce, su linea no importante (se va sola).
## Queda visto al empezar (no se repite ni tras un game over).
class_name KernelIntro
extends Node

const NOTICE_ID: StringName = &"kernel_intro"

## Empieza la secuencia (la rafaga).
signal started
## Termina (tras la ultima linea de Eco).
signal finished

var text_box: EcoTextBox
var folder: FolderStation

var _data: Dictionary = HubData.section("kernel_intro")
var _running: bool = false
var _done: bool = false
var _pending: int = 0


## La llegada de Kernel aun no se vio en esta partida (y estamos en Kernel).
static func is_pending() -> bool:
	return GameState.lap == HubWorlds.KERNEL_LAP and not GameState.seen_notices.has(NOTICE_ID)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.trash_recovered.connect(_on_trash_recovered)


func is_running() -> bool:
	return _running


func is_done() -> bool:
	return _done


## Id de la carpeta de la rafaga (burst_world).
func get_burst_world() -> StringName:
	return StringName(String(_data.get("burst_world", "m1")))


func get_eco_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for text: Variant in _data.get("eco", []):
		if not String(text).is_empty():
			out.append(String(text))
	return out


## Empieza la secuencia. Falso si ya se vio, si no es Kernel o si ya empezo.
func start() -> bool:
	if _running or _done or not is_pending():
		return false
	_running = true
	GameState.seen_notices[NOTICE_ID] = true
	started.emit()
	var burst: float = float(_data.get("burst_s", 1.0))
	if folder != null and is_instance_valid(folder):
		folder.play_glitch_burst(burst)
	get_tree().create_timer(burst, true).timeout.connect(_talk)
	return true


func _on_trash_recovered(_trash: Dictionary) -> void:
	start()


func _talk() -> void:
	if not is_inside_tree():
		return
	var lines: PackedStringArray = get_eco_lines()
	if text_box == null or lines.is_empty():
		_finish()
		return
	text_box.line_finished.connect(_on_line_finished)
	_pending = lines.size()
	var duration: float = float(_data.get("duration_s", -1.0))
	for text: String in lines:
		text_box.show_line(text, duration, true, &"")


func _on_line_finished(_speaker: StringName) -> void:
	_pending -= 1
	if _pending <= 0:
		_finish.call_deferred()


func _finish() -> void:
	if _done:
		return
	if text_box != null and text_box.line_finished.is_connected(_on_line_finished):
		text_box.line_finished.disconnect(_on_line_finished)
	_running = false
	_done = true
	var calc: String = String(_data.get("calc", ""))
	if text_box != null and not calc.is_empty() and GameState.has_met_ally(GameState.ALLY_CALC):
		text_box.show_line(calc, float(_data.get("duration_s", -1.0)), false, &"calc")
	finished.emit()
