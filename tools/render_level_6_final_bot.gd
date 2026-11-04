## Bot de capturas del jefe final (lo lanza tools/render_level_6_final.gd; lista de
## capturas alli). Extiende tools/final_bot.gd (perfil ideal en Caché).
extends "res://tools/final_bot.gd"

var shots_dir: String = ""
var dry_run: bool = false
var _requested: Dictionary = {}
var _saved: Dictionary = {}
var _counter: Dictionary = {}


func _ready() -> void:
	dry_run = DisplayServer.get_name() == "headless"
	if not shots_dir.is_empty() and not dry_run:
		DirAccess.make_dir_recursive_absolute(shots_dir)
	super._ready()


func taken_shots() -> PackedStringArray:
	var names: PackedStringArray = []
	for name: String in _saved:
		names.append(name)
	names.sort()
	return names


func _req(name: String, delay: int = 2) -> void:
	if _requested.has(name) or _saved.has(name):
		return
	if dry_run:
		_saved[name] = true
		return
	_requested[name] = _frame + delay


## Pide la captura tras `frames` cuadros seguidos con la condicion (la cuenta por nombre).
func _req_after(name: String, cond: bool, frames: int) -> void:
	if not cond:
		_counter[name] = 0
		return
	_counter[name] = int(_counter.get(name, 0)) + 1
	if int(_counter[name]) == frames:
		_req(name, 0)


func _flush() -> void:
	for name: String in _requested.keys():
		if _frame >= int(_requested[name]):
			_requested.erase(name)
			_save(name)


func _save(name: String) -> void:
	_saved[name] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _process(_delta: float) -> void:
	if not _done:
		_flush()


func _physics_process(delta: float) -> void:
	if not _done:
		_watch()
	super._physics_process(delta)
	if not _done:
		_flush()


func _watch() -> void:
	if _runner == null:
		return
	if _runner.is_in_hub():
		var hub: HubRoom = _runner.get_hub()
		if hub != null and hub.has_arrived():
			_req_after("21_hub_kernel", true, 30)
		return
	if _boss == null or not is_instance_valid(_boss) or _isak == null:
		return
	if not _boss.is_fighting() and not _defeated:
		if not _isak.is_warping() and _frame > 30:
			_req("01_intro", 30)
		return
	var ending := _boss.get_ending() as FinalEndingEscape
	if _defeated:
		if ending == null:
			return
		match ending.get_stage():
			FinalEndingEscape.Stage.KNEEL:
				_req_after("17_de_rodillas", true, 40)
			FinalEndingEscape.Stage.REWARD:
				_req_after("18_sin_cobertura", ending.get_reward() != null, 20)
			FinalEndingEscape.Stage.LINE_ESCAPE:
				_req_after("19_escape", true, 7)
			FinalEndingEscape.Stage.LINE_ECO:
				_req_after("20_espejo_roto", true, 7)
		return
	var id: StringName = _boss.get_move_id()
	var stage: StringName = _boss.get_move_stage()
	match _boss.get_phase():
		1:
			var duel := _boss.get_phase_module() as FinalPhaseDuel
			_req_after("02_fase1_aviso_dash", id == &"dash" and stage == IsakOptimized.STAGE_WARN, 5)
			_req_after("03_fase1_filo", id == &"edge" and stage == IsakOptimized.STAGE_WARN, 5)
			_req_after("04_fase1_sismo", id == &"quake" and stage == IsakOptimized.STAGE_WARN, 5)
			if duel != null:
				_req_after("05_fase1_recalculando", duel.is_recalculating(), 20)
				_req_after("06_fase1_aturdida", duel.is_stunned(), 25)
		2:
			var cables := _boss.get_phase_module() as FinalPhaseCables
			_req_after("07_fase2_cables", DebugMode.is_active(), 12)
			_req_after("08_fase2_cama", _isak.is_ground_pounding(), 6)
			_req_after("09_fase2_ventana", _surface() == &"shelf" and _isak.is_laser_posing(), 4)
			_req_after("10_fase2_armario", _surface() == &"wardrobe" and _isak.get_state_name() == PlayerState.PULSE, 3)
			_req_after("11_fase2_escritorio", _isak.is_compressed() and _isak.global_position.x > 800.0, 6)
			if cables == null:
				return
		3:
			var air := _boss.get_phase_module() as FinalPhaseAirplane
			if air == null:
				return
			var sw: AirplaneSwitch = air.get_current_device()
			_req_after("12_fase3_router", sw != null and sw.device == &"router" and sw.is_ready(), 20)
			_req_after("13_fase3_zona", sw != null and sw.device == &"router" and sw.is_active() and sw.is_isak_inside(), 30)
			_req_after("14_fase3_vacio", _boss.is_void_series() and stage == IsakOptimized.STAGE_ACT, 3)
			_req_after("15_fase3_portatil", sw != null and sw.device == &"laptop" and sw.is_active(), 30)
			_req_after("16_fase3_celular", sw != null and sw.device == &"phone" and sw.is_active(), 30)


## Retiene el final hasta tener la captura del hub.
func _after_rollback() -> void:
	if not _saved.has("21_hub_kernel") and not dry_run:
		var hub: HubRoom = _runner.get_hub() if _runner.is_in_hub() else null
		if hub == null or not hub.has_arrived() or int(_counter.get("21_hub_kernel", 0)) < 32:
			return
	super._after_rollback()
