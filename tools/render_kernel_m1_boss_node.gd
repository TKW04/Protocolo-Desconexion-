## Logica de tools/render_kernel_m1_boss.gd (capturas de Alerta Mayor en Kernel).
extends Node

signal finished(code: int)

const SCENE: String = "res://scenes/levels/1-bossk.tscn"
const DEFAULT_OUT: String = "user://render_kernel_m1_boss"
const DT: float = 1.0 / 60.0
const TILE: float = 64.0

var _out: String
var _level: Node
var _boss: AlertMajor
var _isak: Isak


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GameState.use_save_path("user://tool_save.json", true)
	GameState.reset_progress()
	GameState.lap = 2
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_level = (load(SCENE) as PackedScene).instantiate()
	_boss = _level.get_node(^"Objects/alerta_mayor") as AlertMajor
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	get_tree().root.add_child(_level)
	for i: int in 30:
		await get_tree().physics_frame
	_isak = LevelLookup.find_isak(_boss)
	_isak.set_physics_process(false)
	_place(13)
	var k: AlertMajorKernel = _boss.get_kernel()
	_boss.start()
	# Fase 1: la mira de Aviso.
	await _until(func() -> bool: return k.get_aims()[0].is_aiming(), 10.0)
	await _steps(0.4)
	await _save("01_fase1_mira_sigue.png")
	await _until(func() -> bool: return k.get_aims()[0].is_locked(), 2.0)
	await _steps(0.2)
	await _save("02_fase1_mira_bloqueada.png")
	await _until(func() -> bool: return not k.get_aims()[0].get_beam().is_empty(), 1.0)
	await _save("03_fase1_rayo_y_voz_de_isak.png")
	# Fase 2: invocaciones.
	while _boss.get_phase() < 2:
		_boss.take_core_hit(1)
	await _until(func() -> bool: return not k.get_pending_summons().is_empty(), 6.0)
	await _steps(0.3)
	await _save("04_fase2_invocacion_flecha.png")
	await _until(func() -> bool: return not k.get_summons().is_empty(), 2.0)
	await _until(func() -> bool: return k.get_summons()[0].is_aiming() if not k.get_summons().is_empty() else false, 4.0)
	await _steps(0.5)
	await _save("05_fase2_aviso_invocado_apunta.png")
	# Fase 4: Modo Kernel.
	while _boss.get_phase() < 4:
		_boss.take_core_hit(1)
	await _steps(0.3)
	await _save("06_modo_kernel_rotulo.png")
	await _until(func() -> bool: return not k.get_zones().is_empty(), 4.0)
	await _steps(0.2)
	await _save("07_arena_corrupta_cuenta_atras.png")
	await _until(func() -> bool: return k.get_zones()[0]["left"] < 0.5, 4.0)
	await _save("08_arena_corrupta_parpadeo_final.png")
	await _until(func() -> bool: return k.get_aims()[1].is_aiming() and k.get_zones()[0]["state"] == AlertMajorKernel.ZONE_ACTIVE, 3.0)
	await _steps(0.3)
	await _save("09_arena_corrupta_activa_dos_miras.png")
	await _until(func() -> bool: return _boss.is_window_open(), 20.0)
	await _steps(0.4)
	await _save("10_fase4_ventana.png")
	await _until(func() -> bool: return not k.get_zones().is_empty() and k.get_zones()[0]["id"] == &"floor_right", 10.0)
	await _steps(0.4)
	await _save("11_arena_corrupta_otro_turno.png")
	finished.emit(0)


func _place(col: int) -> void:
	_isak.global_position = Vector2((col + 0.5) * TILE, 10.0 * TILE)
	_isak.velocity = Vector2.ZERO


func _steps(seconds: float) -> void:
	for i: int in ceili(seconds / DT):
		_boss.advance(DT)
		await get_tree().physics_frame


func _until(cond: Callable, max_s: float) -> void:
	var t: float = 0.0
	while not bool(cond.call()) and t < max_s:
		_boss.advance(DT)
		t += DT
		await get_tree().physics_frame


func _save(file_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	var path: String = _out.path_join(file_name)
	var err: Error = image.save_png(path)
	print("render_kernel_m1_boss: %s (%s) fase %d" % [path, error_string(err), _boss.get_phase()])
