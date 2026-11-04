## Bot de capturas del Nodo Maestro (lo lanza tools/render_level_6_boss.gd; lista de
## capturas alli). Extiende tools/master_node_bot.gd (perfil ideal en Caché).
extends "res://tools/master_node_bot.gd"

var shots_dir: String = ""
var dry_run: bool = false
var _requested: Dictionary = {}
var _saved: Dictionary = {}
var _defeat_frame: int = -1
var _hub_frames: int = 0
var _absorb_frames: int = 0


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
	# Con el arbol en pausa (lineas importantes) _physics_process sigue (PROCESS_MODE_ALWAYS);
	# esto solo vacia las pendientes.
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
			_hub_frames += 1
			if _hub_frames == 40:
				_req("18_hub_pagina3", 0)
		return
	if _boss == null or not is_instance_valid(_boss):
		return
	if not _boss.is_fighting() and not _defeated:
		if _isak != null and not _isak.is_warping() and _frame > 30:
			_req("01_intro", 20)
		return
	if _defeated:
		if _defeat_frame < 0:
			_defeat_frame = _frame
		if _frame - _defeat_frame == 6:
			_req("14_golpe_final", 0)
		elif _frame - _defeat_frame == 40:
			_req("15_desarme", 0)
		var sealed: MemoryPickup = _boss.get_sealed_pickup()
		if sealed != null and not sealed.is_taken():
			_req("16_sobre_sellado", 0)
		if _boss.get_absorb_left() >= 0.0:
			_absorb_frames += 1
			if _absorb_frames == 20:
				_req("17_eco_absorbe", 0)
		return
	var core: WeakPoint = _boss.get_core()
	match _boss.get_phase():
		1:
			if int(_phase_frames.get(1, 0)) == 60:
				_req("02_fase1", 0)
			if _boss.get_wave_stage() == 2:
				_req("03_fase1_onda", 3)
			if _boss.is_reconnect_warning(0) or _boss.is_reconnect_warning(1):
				_req("04_fase1_reconectando", 2)
			if _boss.is_window_open():
				_req("05_fase1_ventana", 14)
				if core != null and core.is_marked():
					_req("06_fase1_marca", 2)
		2:
			if _boss.get_swap_left() < 2.5 and not _boss.is_window_open() and int(_phase_frames.get(2, 0)) > 30:
				_req("07_fase2", 0)
			if _boss.is_window_open() and not _boss.is_copy_led_red():
				_req("08_fase2_ventana", 16)
			if _boss.is_window_open() and _boss.is_copy_led_red():
				_req("09_fase2_copia_tarde", 2)
			if _boss.get_shots().size() >= 3:
				_req("10_fase2_abanico", 4)
		3:
			if not _boss.get_column().is_empty() and int(_boss.get_column()["stage"]) == 1:
				_req("11_fase3", 4)
			if _boss.are_sectors_lit():
				_req("12_fase3_sectores", 6)
			if _boss.is_window_open():
				_req("13_fase3_ventana", 14)


## Retiene la llegada al hub hasta tener su captura.
func _after_defeat() -> void:
	if _runner.is_in_hub() and not _saved.has("18_hub_pagina3") and not dry_run:
		_axis = 0.0
		_jump = false
		return
	super._after_defeat()
