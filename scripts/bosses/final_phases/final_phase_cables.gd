## Fase 2 «Cables» del jefe final (§7.5; paso 21 de docs/propuesta-mundo-6.md): con
## el Debug salen cuatro cables de la espalda de la copia hacia cuatro conectores
## del cuarto (cables.list del JSON); sin Debug no se ven. SEÑAL: el primer Debug a
## reveal_tiles o menos de un conector lo ENCUENTRA (cable_found ->
## sfx_final_cable_ready): brilla y se queda visible el resto de la fase. Sin cuenta
## (Doc: los conectores esperan; sale el contador de cables). Cada uno se corta con
## un gesto distinto (gesture): compress_touch (tocarlo comprimido en el hueco del
## escritorio), pulse (pulso que lo alcanza, de pie en el armario), ground_pound
## (golpe al suelo sobre la cama) y laser_window (laser a la ventana desde la
## estanteria: rebota y sube al conector). Cada corte es un golpe (take_core_hit) y
## HUMANIZA a la copia: pausas mas largas (+cut_gap_add_s por corte), un glitch y,
## tras el tercero, parpadea; tras el cuarto dice «¿Y si me equivoco?». Mientras, la
## copia sigue sus series (A y B).
class_name FinalPhaseCables
extends FinalPhase

var _found: Array[bool] = []
var _cut: Array[bool] = []
var _list: Array = []
var _cuts: int = 0
var _last_hint_at: float = 0.0


func enter() -> void:
	_list = (boss.get_config().get("cables", {}) as Dictionary).get("list", [])
	_found.clear()
	_cut.clear()
	for i: int in _list.size():
		_found.append(false)
		_cut.append(false)
	_cuts = 0
	boss.set_humanity(0)
	boss.set_idle(1.5)


func exit() -> void:
	pass


func get_cable_count() -> int:
	return _list.size()


func get_cuts() -> int:
	return _cuts


func is_found(i: int) -> bool:
	return i >= 0 and i < _found.size() and _found[i]


func is_cut(i: int) -> bool:
	return i >= 0 and i < _cut.size() and _cut[i]


func get_gesture(i: int) -> String:
	return String((_list[i] as Dictionary).get("gesture", "")) if i >= 0 and i < _list.size() else ""


func get_cable_id(i: int) -> String:
	return String((_list[i] as Dictionary).get("id", "")) if i >= 0 and i < _list.size() else ""


## Rectangulo del conector `i` (globales).
func get_rect(i: int) -> Rect2:
	var r: Array = (_list[i] as Dictionary).get("rect", [0, 0, 32, 32])
	var p: Vector2 = boss.arena_point(Vector2(float(r[0]), float(r[1])))
	return Rect2(p, Vector2(float(r[2]), float(r[3])))


func advance(_dt: float) -> void:
	var isak: Isak = boss.find_isak()
	if isak == null:
		return
	var center: Vector2 = isak.global_position + Vector2(0.0, -48.0)
	var reveal: float = float((boss.get_config().get("cables", {}) as Dictionary).get("reveal_tiles", 4.5)) * 64.0
	var body: Rect2 = LevelLookup.isak_body_rect(isak)
	for i: int in _list.size():
		if _cut[i]:
			continue
		if not _found[i] and DebugMode.is_active() and center.distance_to(get_rect(i).get_center()) <= reveal:
			_found[i] = true
			boss.cable_found.emit(i)
		if _found[i] and get_gesture(i) == "compress_touch" and isak.is_compressed() and body.intersects(get_rect(i)):
			_cut_cable(i)


func on_pulse(area: Area2D) -> bool:
	for i: int in _list.size():
		if _found[i] and not _cut[i] and get_gesture(i) == "pulse" and PulseReceiver.pulse_reaches(area, get_rect(i)):
			_cut_cable(i)
			return true
	return false


func on_ground_pound(rect: Rect2) -> void:
	for i: int in _list.size():
		if _found[i] and not _cut[i] and get_gesture(i) == "ground_pound" and rect.intersects(get_rect(i)):
			_cut_cable(i)
			return


func on_window_laser() -> bool:
	for i: int in _list.size():
		if _found[i] and not _cut[i] and get_gesture(i) == "laser_window":
			_cut_cable(i)
			return true
	return false


func _cut_cable(i: int) -> void:
	_cut[i] = true
	_cuts += 1
	boss.set_humanity(_cuts)
	boss.glitch(0.4)
	boss.cable_cut.emit(i)
	var lines: Array = (boss.get_config().get("texts", {}) as Dictionary).get("cable_lines", [])
	if _cuts - 1 < lines.size():
		boss.say(String(lines[_cuts - 1]), IsakOptimized.SPEAKER_OPTIMIZED)
	boss.take_core_hit(1)
