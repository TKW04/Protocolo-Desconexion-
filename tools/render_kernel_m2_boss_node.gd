## Logica de tools/render_kernel_m2_boss.gd (capturas de Autoplay en Kernel «El feed manda», 2026-11-12).
extends Node

signal finished(code: int)

const SCENE: String = "res://scenes/levels/2-bossk.tscn"
const DEFAULT_OUT: String = "user://render_kernel_m2_boss"
const DT: float = 1.0 / 60.0
const TILE: float = 64.0

var _out: String
var _level: Node
var _boss: Autoplay
var _isak: Isak


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GameState.use_save_path("user://tool_save.json", true)
	GameState.reset_progress()
	GameState.lap = 2
	GameState.enemy_damage_scale = 1.5
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_level = (load(SCENE) as PackedScene).instantiate()
	_boss = _level.get_node(^"Objects/autoplay") as Autoplay
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	get_tree().root.add_child(_level)
	for i: int in 30:
		await get_tree().physics_frame
	_isak = LevelLookup.find_isak(_boss)
	_isak.set_physics_process(false)
	var k: AutoplayKernel = _boss.get_kernel()
	# Fase 1: la Historia de Isak caduca (anillo, parpadeo final, hueco) con Isak en la barra.
	_place(9, 6)
	_boss.start()
	_boss.start_clip(Autoplay.CLIP_EXPIRE)
	await _steps(0.4)
	await _save("01_fase1_historia_caduca_anillo.png")
	await _until(func() -> bool: return k.segment_solid_left(2) < 0.6, 2.0)
	await _save("02_fase1_historia_parpadeo_final.png")
	await _until(func() -> bool: return k.segment_state(2) == AutoplayKernel.SEG_OFF, 1.0)
	await _steps(0.3)
	await _save("03_fase1_historia_hueco_isak_cae.png")
	await _until(func() -> bool: return k.get_expiring_count() == 0, 4.0)
	# Sin pausa: los clips se encadenan (la ola justo tras otro clip).
	await _until(func() -> bool: return _boss.get_clip() == Autoplay.CLIP_WAVE, 12.0)
	await _steps(0.5)
	await _save("04_fase1_sin_pausa_ola.png")
	# Fase 2: REC y la Repeticion.
	while _boss.get_phase() < 2:
		_boss.take_core_hit(1)
	_place(12, 6)
	_boss.start_clip(Autoplay.CLIP_REC)
	await _steps(0.8)
	await _save("05_fase2_rec_graba.png")
	await _until(func() -> bool: return k.is_replaying(), 2.0)
	await _steps(0.2)
	await _save("06_fase2_repeticion_play.png")
	_isak.global_position.x -= TILE * 1.5
	await _until(func() -> bool: return k.is_ghost_active(), 1.0)
	await _steps(0.2)
	await _save("07_fase2_repeticion_recorre.png")
	await _until(func() -> bool: return not k.is_rec_busy(), 6.0)
	# Fase 3: la Subida.
	while _boss.get_phase() < 3:
		_boss.take_core_hit(1)
	_place(9, 6)
	_boss.start_clip(Autoplay.CLIP_UPLOAD)
	await _steps(0.6)
	await _save("08_fase3_subida_aviso_huecos.png")
	await _until(func() -> bool: return not k.get_posts().is_empty(), 2.0)
	await _steps(0.5)
	await _save("09_fase3_publicaciones_caen.png")
	await _until(func() -> bool: return not k.is_upload_busy(), 4.0)
	# Fase 4: Modo Kernel y las Historias en directo.
	while _boss.get_phase() < 4:
		_boss.take_core_hit(1)
	_place(12, 6)
	await _steps(0.3)
	await _save("10_modo_kernel_rotulo.png")
	await _until(func() -> bool: return k.is_live() and k.get_expiring_count() >= 2, 8.0)
	await _steps(0.3)
	await _save("11_fase4_historias_en_directo.png")
	await _until(func() -> bool: return _boss.is_window_open(), 25.0)
	await _steps(0.4)
	await _save("12_fase4_siguiente_en_3.png")
	await _until(func() -> bool: return _boss.get_clip() == Autoplay.CLIP_UPLOAD and _boss.get_phase() == 4, 6.0)
	await _steps(0.3)
	await _save("13_fase4_siguiente_a_cero_otro_video.png")
	finished.emit(0)


## Pies de Isak en la columna `col` sobre la superficie de la fila `surface_row` (6: la barra; 10: el suelo).
func _place(col: int, surface_row: int) -> void:
	_isak.global_position = Vector2((col + 0.5) * TILE, float(surface_row) * TILE)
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
	print("render_kernel_m2_boss: %s (%s) fase %d" % [path, error_string(err), _boss.get_phase()])
