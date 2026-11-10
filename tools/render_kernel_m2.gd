## Capturas a 1:1 (1280x720) del M2 en Kernel (2026-11-10, prueba del usuario: «demasiado facil», «que nunca pause»,
## «moverse rapido»; docs/propuesta-kernel.md §8.1):
##   01_sin_pausa.png           2-1k, la antigua Pausa: el cartel dice «Sin pausa» y el scroll sigue subiendo
##   02_clones_persiguen.png    2-2k, enjambre: los clones (punto REC rojo) van hacia Isak
##   03_clones_se_giran.png     Isak se pasa al otro lado: los clones se giran y lo siguen
##   04_historias_directo.png   2-3k, Tramo 3: «Historias en directo: cada vez más rápido» (cada Historia mas rapida
##                              que la de abajo)
##   05_aviso_feed.png          2-1k, Tramo 1: el Aviso apunta a Isak bajo el scroll, con el Comentarista al lado
##   06_borde_15.png            2-1k: el borde del scroll quita 15 de Sync en Kernel (10 en Caché)
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_kernel_m2.gd [-- carpeta_salida]
extends SceneTree

const DEFAULT_OUT: String = "user://kernel_m2"
const SETTLE_FRAMES: int = 20
const T: float = 64.0

var _out: String
var _level: Node
var _isak: Node2D
var _state: Node
var _ok: bool = true
## Fila del borde de abajo en la que se sujeta el scroll durante la captura (< 0 = suelto): la captura no
## espera a que el borde alcance a Isak.
var _hold_row: float = -1.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_state = root.get_node(^"GameState")
	_state.call(&"reset_progress")
	_state.set(&"lap", 2)
	for notice: StringName in [&"pulse", &"laser", &"debug", &"dash", &"ground_pound", &"compress", &"combo"]:
		_state.call(&"mark_notice_seen", notice)
	await _sin_pausa()
	await _clones()
	await _historias()
	await _aviso()
	await _borde()
	quit(0 if _ok else 1)


func _load(scene: String) -> void:
	_hold_row = -1.0
	if _level != null:
		_level.queue_free()
		await process_frame
	_level = (load(scene) as PackedScene).instantiate()
	root.add_child(_level)
	_isak = _level.get_node(^"Isak")
	await _frames(5)


## Isak de pie en (col, fila de los pies - 1) y el borde de abajo del scroll en la fila `bottom_row` (arranca).
func _place(col: float, row: int, bottom_row: float) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, (row + 1) * T)
	_isak.set(&"velocity", Vector2.ZERO)
	_hold_row = bottom_row
	_hold()
	_isak.call(&"snap_camera")
	await _frames(SETTLE_FRAMES)


func _sin_pausa() -> void:
	await _load("res://scenes/levels/2-1k.tscn")
	await _place(5.0, 65, 70.5)
	await _frames(30)
	await _save("01_sin_pausa.png")


func _clones() -> void:
	await _load("res://scenes/levels/2-2k.tscn")
	await _place(5.0, 95, 99.0)
	var zone: Node = _level.get_node(^"Objects/enjambre_2")
	await _until(func() -> bool: return int(zone.call(&"get_clone_count")) >= 2, 400, "dos clones")
	await _frames(20)
	await _save("02_clones_persiguen.png")
	_isak.global_position.x = 8.5 * T
	await _frames(16)
	await _save("03_clones_se_giran.png")


func _historias() -> void:
	await _load("res://scenes/levels/2-3k.tscn")
	await _place(6.0, 66, 73.0)
	await _frames(70)
	await _save("04_historias_directo.png")


func _aviso() -> void:
	await _load("res://scenes/levels/2-1k.tscn")
	var sign: Node = _level.get_node(^"Enemies/aviso_t1")
	await _place(11.0, 100, 106.0)
	await _until(func() -> bool: return bool(sign.call(&"is_aiming")), 240, "mira")
	await _frames(20)
	await _save("05_aviso_feed.png")


func _borde() -> void:
	await _load("res://scenes/levels/2-1k.tscn")
	await _place(5.0, 115, 121.0)
	_hold_row = -1.0
	_state.set(&"sync_rate", 100.0)
	var cam: Variant = _isak.call(&"get_scroll_camera")
	_isak.global_position = Vector2(5.5 * T, float(cam.call(&"get_bottom")) + 40.0)
	await _frames(3)
	print("render_kernel_m2: Sync tras el borde = %s" % _state.get(&"sync_rate"))
	await _frames(10)
	await _save("06_borde_15.png")


func _hold() -> void:
	if _hold_row < 0.0 or _isak == null:
		return
	var cam: Variant = _isak.call(&"get_scroll_camera")
	if cam != null:
		cam.call(&"shift", _hold_row * T - float(cam.call(&"get_bottom")))


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		_hold()


func _until(condition: Callable, max_frames: int, what: String) -> void:
	for i: int in max_frames:
		if condition.call():
			return
		await physics_frame
		_hold()
	_ok = false
	push_error("render_kernel_m2: no se llego a '%s'" % what)


func _save(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = _out.path_join(file_name)
	var err: Error = image.save_png(path)
	print("render_kernel_m2: %s (%s) Isak=%s" % [path, error_string(err), _isak.global_position])
