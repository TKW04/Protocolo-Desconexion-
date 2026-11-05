## Reunion de los fragmentos del mensaje sellado en el hub (paso 14 de
## docs/propuesta-kernel.md §4.3, 2026-11-04; textos y tiempos PROPUESTOS en
## fragment_reunion de data/hub.json). HubRoom lo crea mientras is_pending():
## estamos en Kernel o despues (lap >= fragmented_on_lap del mensaje), el mensaje
## esta completo (GameState.get_message_state == MESSAGE_COMPLETE) y la secuencia no
## se ha visto (seen_notices notice). Al terminar la llegada (tras Notas si toca):
## 1. pausa el arbol (solo si no lo estaba; solo la quita quien la puso);
## 2. los N trozos salen de Notas y vuelan al centro de la pagina 1 (fly_s), se
##    juntan (merge_s) y queda el sobre entero flotando;
## 3. Eco (atenuado) intenta absorberlo y no puede: sus lineas importantes
##    (eco, «Sin cobertura.»);
## 4. el sobre se desvanece (fade_s) y en Notas el mensaje sale «Mensaje
##    recompuesto» (su texto: contenido pendiente del usuario).
## Queda visto al empezar (no se repite).
class_name FragmentReunion
extends Node2D

## Empieza (los trozos salen de Notas).
signal started
## Los trozos ya se juntaron (sobre entero).
signal merged
## Termina (tras la ultima linea de Eco y el fundido).
signal finished

var text_box: EcoTextBox
## Desde donde salen los trozos (global; por defecto, Notas).
var from_point: Vector2 = Vector2.ZERO
## Donde se juntan (global; el centro de la pagina 1).
var to_point: Vector2 = Vector2.ZERO

var _data: Dictionary = HubData.section("fragment_reunion")
var _running: bool = false
var _done: bool = false
var _paused_by_me: bool = false
var _pieces: Array[Sprite2D] = []
var _whole: Sprite2D
var _pending: int = 0


## Id del mensaje sellado que se reune (message de la seccion).
static func message_id() -> StringName:
	return StringName(String(HubData.section("fragment_reunion").get("message", "msg_6_boss")))


static func notice_id() -> StringName:
	return StringName(String(HubData.section("fragment_reunion").get("notice", "msg_6_boss_rebuilt")))


## Toca la reunion al llegar: mensaje completo y sin ver.
static func is_pending() -> bool:
	var id: StringName = message_id()
	var on_lap: int = MemoryCatalog.shared().fragmented_on_lap(id)
	return on_lap > 0 and GameState.lap >= on_lap \
		and GameState.get_message_state(id) == GameState.MESSAGE_COMPLETE \
		and not GameState.seen_notices.has(notice_id())


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = int(_data.get("z_index", 30))


func is_running() -> bool:
	return _running


func is_done() -> bool:
	return _done


func get_pieces() -> Array[Sprite2D]:
	return _pieces


func get_whole() -> Sprite2D:
	return _whole if _whole != null and is_instance_valid(_whole) else null


func get_eco_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for text: Variant in _data.get("eco", []):
		if not String(text).is_empty():
			out.append(String(text))
	return out


## Empieza. Falso si no toca, ya empezo o ya termino.
func start() -> bool:
	if _running or _done or not is_pending():
		return false
	_running = true
	GameState.seen_notices[notice_id()] = true
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	_build_pieces()
	started.emit()
	var fly: float = float(_data.get("fly_s", 1.2))
	var tween: Tween = create_tween().set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for i: int in _pieces.size():
		var piece: Sprite2D = _pieces[i]
		var target: Vector2 = to_local(to_point) + _offset(i, float(_data.get("gather_radius_px", 28)))
		tween.tween_property(piece, ^"position", target, fly).set_delay(0.08 * i) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_callback(_merge)
	return true


## Salta al final (pruebas y capturas): junta los trozos y deja las lineas.
func skip_flight() -> void:
	if not _running or get_whole() != null:
		return
	for piece: Sprite2D in _pieces:
		piece.position = to_local(to_point)
	_merge()


func _offset(i: int, radius: float) -> Vector2:
	var count: int = maxi(_pieces.size(), 1)
	return Vector2.RIGHT.rotated(TAU * float(i) / float(count)) * radius


func _build_pieces() -> void:
	var frames := load(String(_data.get("piece_frames", ""))) as SpriteFrames
	var anim := StringName(String(_data.get("piece_anim", "memory_fragment_idle")))
	var scale_px: float = float(_data.get("draw_scale", 2))
	var count: int = GameState.get_fragment_progress(message_id()).y
	for i: int in count:
		var piece := Sprite2D.new()
		piece.name = "Piece%d" % i
		if frames != null and frames.has_animation(anim):
			piece.texture = frames.get_frame_texture(anim, i % frames.get_frame_count(anim))
		piece.scale = Vector2.ONE * scale_px
		piece.position = to_local(from_point) + _offset(i, 8.0)
		add_child(piece)
		_pieces.append(piece)


func _merge() -> void:
	if get_whole() != null:
		return
	for piece: Sprite2D in _pieces:
		piece.visible = false
	var frames := load(String(_data.get("whole_frames", ""))) as SpriteFrames
	var anim := StringName(String(_data.get("whole_anim", "memory_pickup_idle")))
	_whole = Sprite2D.new()
	_whole.name = "Whole"
	if frames != null and frames.has_animation(anim):
		_whole.texture = frames.get_frame_texture(anim, 0)
	_whole.scale = Vector2.ONE * float(_data.get("draw_scale", 2))
	_whole.position = to_local(to_point)
	add_child(_whole)
	merged.emit()
	var hold: float = float(_data.get("merge_s", 0.4))
	get_tree().create_timer(hold, true).timeout.connect(_talk)


func _talk() -> void:
	if not is_inside_tree():
		return
	var lines: PackedStringArray = get_eco_lines()
	if text_box == null or lines.is_empty():
		_fade()
		return
	text_box.line_finished.connect(_on_line_finished)
	_pending = lines.size()
	for text: String in lines:
		text_box.show_line(text, float(_data.get("duration_s", -1.0)), true, &"")


func _on_line_finished(_speaker: StringName) -> void:
	_pending -= 1
	if _pending <= 0:
		_fade.call_deferred()


func _fade() -> void:
	if text_box != null and text_box.line_finished.is_connected(_on_line_finished):
		text_box.line_finished.disconnect(_on_line_finished)
	var whole: Sprite2D = get_whole()
	if whole == null or not is_inside_tree():
		_finish()
		return
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(whole, ^"modulate:a", 0.0, float(_data.get("fade_s", 0.5)))
	tween.tween_callback(_finish)


func _finish() -> void:
	if _done:
		return
	_running = false
	_done = true
	if _paused_by_me and is_inside_tree():
		get_tree().paused = false
	_paused_by_me = false
	finished.emit()


func _exit_tree() -> void:
	if _paused_by_me and get_tree() != null:
		get_tree().paused = false
		_paused_by_me = false
