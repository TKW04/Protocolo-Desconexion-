## Fase 1 «Duelo» del jefe final (§7.4; paso 21 de docs/propuesta-mundo-6.md):
## la copia encadena sus series fijas (A, B, C en bucle) y, tras cada una, se para en
## seco a «RECALCULANDO» durante recalc_s (1,5 s en Caché): SEÑAL (se para, el
## rotulo en su celular, recalc_started -> sfx_final_recalc) y CUENTA (tres
## segmentos sobre la cabeza: la ventana de BossBase, con su tic). Un PULSO que la
## alcanza entonces la ATURDE stun_s (2 s; la ventana vuelve a contar); aturdida, un
## LASER es un paso (take_core_hit). Sin Debug: no hay punto debil que marcar, el
## aturdido es la marca. Si la ventana se cierra sin acierto, la pista de la voz de
## Isak se repite (hasta el primer acierto). Cada paso, la copia dice su frase.
class_name FinalPhaseDuel
extends FinalPhase

enum Mode { SERIES, RECALC, STUNNED }

var _mode: Mode = Mode.SERIES
var _hit_in_window: bool = false
var _steps: int = 0


func enter() -> void:
	_mode = Mode.SERIES
	_hit_in_window = false
	_steps = 0
	boss.set_idle(1.0)


func exit() -> void:
	_mode = Mode.SERIES


func get_mode() -> Mode:
	return _mode


func is_recalculating() -> bool:
	return _mode == Mode.RECALC


func is_stunned() -> bool:
	return _mode == Mode.STUNNED


func copy_mode() -> StringName:
	match _mode:
		Mode.RECALC:
			return &"hold"
		Mode.STUNNED:
			return &"stunned"
	return &""


func on_series_finished(_series_id: String, _was_void: bool) -> void:
	_mode = Mode.RECALC
	_hit_in_window = false
	boss.flash_label(String((boss.get_legibility(index).get("signal", {}) as Dictionary).get("label", "RECALCULANDO")),
		float(boss.lap_value("recalc_s", 1.5)))
	boss.open_window(float(boss.lap_value("recalc_s", 1.5)))
	boss.recalc_started.emit()


func advance(_dt: float) -> void:
	if _mode != Mode.SERIES and not boss.is_window_open():
		# La ventana se cerro sola: sin acierto, otra serie y la pista otra vez.
		var missed: bool = not _hit_in_window
		_mode = Mode.SERIES
		boss.set_idle(boss.get_series_gap())
		if missed:
			boss.hint_miss()


func on_pulse(area: Area2D) -> bool:
	if _mode != Mode.RECALC:
		return false
	if not PulseReceiver.pulse_reaches(area, boss.get_copy_rect()):
		return false
	_mode = Mode.STUNNED
	boss.flash_label("", 0.0)
	boss.open_window(float(boss.lap_value("stun_s", 2.0)))
	boss.glitch(0.2)
	boss.stunned.emit()
	return true


func on_copy_laser(_damage: float) -> bool:
	if _mode != Mode.STUNNED:
		return false
	_hit_in_window = true
	_steps += 1
	var lines: Array = (boss.get_config().get("texts", {}) as Dictionary).get("step_lines", [])
	if _steps - 1 < lines.size():
		boss.say(String(lines[_steps - 1]), IsakOptimized.SPEAKER_OPTIMIZED)
	boss.step_hit.emit(_steps)
	boss.close_window()
	_mode = Mode.SERIES
	boss.set_idle(boss.get_series_gap())
	boss.take_core_hit(1)
	return true
