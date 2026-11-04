## Fase 3 «Detenerse» del jefe final (§7.6; paso 21 de docs/propuesta-mundo-6.md;
## decision del usuario 2026-11-03: sin la Pausa, la llave es el objeto Modo Avion):
## Isak pone en Modo Avion los tres aparatos de su cuarto (airplane.devices: router,
## portatil y su celular) EN ORDEN FIJO, uno cada vez. SEÑAL: el que toca PARPADEA
## (con una flecha la primera vez; device_armed -> sfx_w6_airplane_ready); los demas,
## inertes. Un pulso lo enciende: su zona sin señal (radio 4, 6 s, CUENTA del anillo
## de 6 segmentos con su tic). Con Isak DENTRO, la copia lo pierde: duda doubt_s con
## un glitch (void_doubt) y lanza su siguiente serie (A o B, nunca el Sismo) a un
## punto FUERA de la zona (void_margin_tiles mas alla del borde, por el lado de la
## ultima direccion de Isak). Cuando ese primer ataque cae al vacio (void_miss ->
## sfx_final_miss) es un golpe (take_core_hit: un tercio del agotamiento), el aparato
## se DESCONECTA para siempre y parpadea el siguiente. Ningun ataque entra en la zona
## (blocks_attacks: IsakOptimized.is_isak_shielded). Si Isak sale antes de la serie
## al vacio, la copia lo ve otra vez: la zona se cierra (force_close), el aparato
## espera su enfriamiento (zone_cooldown_s, 4 s) y la copia ataca de verdad; el
## agotamiento no baja (Caché perdona). Pista de la voz de Isak al empezar, cada
## repeat_s (15 s) y tras cada golpe recibido, hasta la primera serie al vacio; Eco
## distrae cada distract_s y, dentro de una zona, se le oye entrecortado.
class_name FinalPhaseAirplane
extends FinalPhase

enum Mode { SEEING, DOUBT, VOID }

var _mode: Mode = Mode.SEEING
var _device: int = 0
var _doubt_left: float = 0.0
var _void_counted: bool = false
var _distract_left: float = 0.0
var _arrow_shown: bool = false
var _zone_line_said: bool = false
var _last_dir: float = 1.0


func enter() -> void:
	_mode = Mode.SEEING
	_device = 0
	_void_counted = false
	_arrow_shown = false
	_zone_line_said = false
	_distract_left = float((boss.get_config().get("airplane", {}) as Dictionary).get("distract_s", 12.0))
	for sw: AirplaneSwitch in boss.get_devices():
		sw.set_disconnected(false)
		sw.set_highlight(false)
		sw.reset()
		sw.set_armed(false)
		sw.cooldown_s = float(boss.lap_value("zone_cooldown_s", 4.0))
	_arm_current()
	boss.set_idle(1.5)


func exit() -> void:
	for sw: AirplaneSwitch in boss.get_devices():
		sw.set_highlight(false)


func get_mode() -> Mode:
	return _mode


func get_device_index() -> int:
	return _device


func get_current_device() -> AirplaneSwitch:
	var list: Array[AirplaneSwitch] = boss.get_devices()
	return list[_device] if _device >= 0 and _device < list.size() else null


func copy_mode() -> StringName:
	if _mode != Mode.SEEING or boss.is_isak_shielded():
		return &"hold"
	return &""


func advance(dt: float) -> void:
	var isak: Isak = boss.find_isak()
	if isak != null and absf(isak.velocity.x) > 20.0:
		_last_dir = signf(isak.velocity.x)
	_distract_left -= dt
	if _distract_left <= 0.0:
		_distract_left = float((boss.get_config().get("airplane", {}) as Dictionary).get("distract_s", 12.0))
		if not boss.is_isak_shielded():
			boss.distract()
	var sw: AirplaneSwitch = get_current_device()
	var inside: bool = sw != null and sw.is_active() and sw.is_isak_inside()
	if boss.is_isak_shielded() and not _zone_line_said:
		_zone_line_said = true
		boss.say(String((boss.get_config().get("texts", {}) as Dictionary).get("zone_eco", "")), IsakOptimized.SPEAKER_ECO)
	elif not boss.is_isak_shielded():
		_zone_line_said = false
	match _mode:
		Mode.SEEING:
			if inside:
				_mode = Mode.DOUBT
				_doubt_left = float(boss.get_config().get("doubt_s", 0.3))
				boss.cancel_if_not_acting()
				boss.glitch(_doubt_left)
				boss.void_doubt.emit()
		Mode.DOUBT:
			if not inside:
				_lost()
				return
			if boss.is_series_running():
				# Un ataque que ya dana termina (no entra en la zona).
				if not boss.cancel_if_not_acting():
					return
			_doubt_left -= dt
			if _doubt_left <= 0.0:
				_void_counted = false
				boss.start_series(boss.next_series_id(), _void_x(sw))
				_mode = Mode.VOID
		Mode.VOID:
			if not _void_counted:
				if not inside:
					_lost()
					return
				if boss.is_void_series() and boss.get_move_stage() == IsakOptimized.STAGE_ACT:
					_count_void()
			elif not boss.is_series_running():
				_mode = Mode.SEEING


func on_series_finished(_series_id: String, was_void: bool) -> void:
	if was_void and _mode == Mode.VOID:
		_mode = Mode.SEEING


func on_isak_hurt() -> void:
	boss.hint_miss()


## Punto del suelo FUERA de la zona del aparato: void_margin_tiles mas alla del
## borde, por el lado de la ultima direccion de Isak (el otro si se sale del cuarto).
func _void_x(sw: AirplaneSwitch) -> float:
	var margin: float = float((boss.get_config().get("airplane", {}) as Dictionary).get("void_margin_tiles", 1.0)) * 64.0
	var c: Vector2 = sw.get_zone_center()
	var r: float = sw.get_radius_px() + margin
	var range_x: Vector2 = boss.get_x_range()
	var side: float = _last_dir if _last_dir != 0.0 else 1.0
	var x: float = c.x + side * r
	if x < range_x.x or x > range_x.y:
		x = c.x - side * r
	return clampf(x, range_x.x, range_x.y)


func get_void_x_for_current() -> float:
	var sw: AirplaneSwitch = get_current_device()
	return _void_x(sw) if sw != null else 0.0


func _count_void() -> void:
	_void_counted = true
	var sw: AirplaneSwitch = get_current_device()
	if sw != null:
		sw.set_disconnected()
	boss.void_miss.emit(_device)
	var last: bool = _device >= boss.get_devices().size() - 1
	if last:
		boss.say(String((boss.get_config().get("texts", {}) as Dictionary).get("after_phone", "")),
			StringName(String(boss.get_config().get("hint_speaker", "isak"))))
	_device += 1
	boss.take_core_hit(1)
	if boss.is_fighting() and boss.get_phase() == index:
		_arm_current()


func _lost() -> void:
	var sw: AirplaneSwitch = get_current_device()
	if sw != null:
		sw.force_close()
	if boss.is_void_series():
		boss.cancel_series()
	_mode = Mode.SEEING
	boss.set_idle(0.0)
	boss.zone_lost.emit()


func _arm_current() -> void:
	var sw: AirplaneSwitch = get_current_device()
	if sw == null:
		return
	sw.set_armed(true)
	sw.set_highlight(true, not _arrow_shown)
	_arrow_shown = true
	boss.device_armed.emit(_device)
