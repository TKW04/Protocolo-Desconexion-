## Gancho del video de rollback de fin de vuelta (paso 6 de docs/propuesta-kernel.md
## §6 y §8, 2026-11-04). Decision del usuario: «más adelante agregaremos un video del
## juego haciendo rollback y eco salvando tu info en la papelera. Por el momento
## dejémoslo así.»
##
## Datos: final_boss.cinematic.by_lap.<vuelta de la que se sale> de data/hub.json
## (video: ruta res:// a un Ogg Theora .ogv; vacia = sin video; skippable_after_first:
## desde la segunda vez en la sesion se salta con aceptar; audio_id: sonido de
## AudioManager al empezar, vacio = ninguno). LevelRunner lo reproduce tras el
## escape del jefe final (FinalEndingEscape -> EventBus.final_boss_escaped), con la
## pantalla ya en negro y ANTES de GameState.apply_rollback(ROLLBACK_FINAL_BOSS).
## SIN ARCHIVO O CON RUTA VACIA SE SALTA SIN ERROR (como hoy; regla de «archivo
## ausente = silencio» del audio): can_play() es false y no se crea nada.
class_name RollbackCinematic
extends CanvasLayer

## El video termino (o se salto, o no habia video).
signal finished

const GROUP_BLOCKER: StringName = &"pause_menu_blocker"
const LAYER: int = 120

## Vueltas cuyo video ya se vio en la sesion (para skippable_after_first).
static var _seen: Dictionary = {}
## Pruebas: {vuelta: ruta} que sustituye a la de los datos.
static var video_override: Dictionary = {}

var lap_from: int = 1
var _player: VideoStreamPlayer
var _done: bool = false


## Configuracion del video al salir de la vuelta `lap` (vacio si no hay).
static func config(lap: int) -> Dictionary:
	var cinematic: Variant = HubData.section("final_boss").get("cinematic", {})
	if not cinematic is Dictionary:
		return {}
	var by_lap: Variant = (cinematic as Dictionary).get("by_lap", {})
	if not by_lap is Dictionary:
		return {}
	var entry: Variant = (by_lap as Dictionary).get(str(lap), {})
	return entry if entry is Dictionary else {}


## Ruta del video al salir de la vuelta `lap` ("" si no hay).
static func video_path(lap: int) -> String:
	if video_override.has(lap):
		return String(video_override[lap])
	return String(config(lap).get("video", ""))


## Hay video que reproducir al salir de la vuelta `lap`: ruta no vacia y el
## archivo existe.
static func can_play(lap: int) -> bool:
	var path: String = video_path(lap)
	return not path.is_empty() and ResourceLoader.exists(path)


## Olvida los videos vistos en la sesion (pruebas).
static func reset_session() -> void:
	_seen.clear()


## Se puede saltar ahora (skippable_after_first y ya visto en la sesion).
func is_skippable() -> bool:
	return bool(config(lap_from).get("skippable_after_first", true)) and _seen.has(lap_from)


func is_playing() -> bool:
	return _player != null and _player.is_playing()


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP_BLOCKER)


## Reproduce el video de la vuelta `lap`. Devuelve false (y emite finished en el
## siguiente cuadro) si no hay video: quien llama sigue igual que sin el gancho.
func play(lap: int) -> bool:
	lap_from = lap
	if not can_play(lap):
		_finish.call_deferred()
		return false
	var stream: VideoStream = load(video_path(lap)) as VideoStream
	if stream == null:
		_finish.call_deferred()
		return false
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color.BLACK
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_player = VideoStreamPlayer.new()
	_player.name = "Video"
	_player.stream = stream
	_player.expand = true
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.finished.connect(_finish)
	add_child(_player)
	var audio_id := StringName(String(config(lap).get("audio_id", "")))
	if not audio_id.is_empty():
		AudioManager.play(audio_id)
	_player.play()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if _done or _player == null or not is_skippable():
		return
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_finish()


## Termina (fin del video, salto o sin video): marca la vuelta como vista y emite
## finished una sola vez.
func _finish() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_seen[lap_from] = true
		_player.stop()
	finished.emit()
