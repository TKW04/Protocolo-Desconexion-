## Capturas de la mira y el laser de la Copia de Vitrina (2026-11-04, pedido del usuario tras probar el 6-2;
## docs/propuesta-mundo-6.md §11.1): la escena real del 6-2 con el Isak real delante de copia_vitrina. Isak se queda
## quieto: doble flash, mira que lo sigue (ambar, se cierra), mira fijada (roja) y laser que le da; despues, otra
## tanda en la que se aparta de la mira fijada y el laser falla. Una captura por momento (1280x720).
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --path . -s tools/render_vitrine_aim.gd [-- carpeta_salida]   (por defecto user://vitrine_aim)
extends SceneTree

const DEFAULT_OUT: String = "user://vitrine_aim"
const TILE: float = 64.0
const COL: float = 121.0
const ROW: float = 12.0

var _out: String
var _ok: bool = true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset_progress")
	state.call(&"meet_ally", &"eco")
	for notice: StringName in [&"debug", &"laser", &"dash", &"combo", &"ground_pound", &"compress"]:
		state.call(&"mark_notice_seen", notice)
	for memory: StringName in [&"boss_w1_l1", &"boss_w2_l1", &"boss_w3_l1", &"boss_w4_l1", &"boss_w5_l1"]:
		state.call(&"obtain_memory", memory)
	var level: Node = (load("res://scenes/levels/6-2.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var isak: Node2D = level.get_node(^"Isak")
	var eco: Node2D = (load("res://scripts/levels/eco_companion.gd") as GDScript).call(&"attach", isak, level)
	# Lejos mientras carga el nivel (la copia no lo ve); la copia se aplica diferida.
	isak.global_position = Vector2(100.0 * TILE, (ROW + 1.0) * TILE)
	await _frames(30)
	var copy: Node = null
	for node: Node in level.get_node(^"Enemies").get_children():
		if node.has_method(&"is_aiming") and bool(node.get(&"copy_aim")):
			copy = node
	if copy == null:
		push_error("render_vitrine_aim: no hay copia de Vitrina en el 6-2")
		quit(1)
		return
	# Primera tanda: quieto delante de la copia.
	await _place(isak, eco, COL)
	copy.call(&"reset_patrol")
	await _until(func() -> bool: return bool(copy.call(&"is_aiming")), 6.0)
	await _frames(int(float(copy.get(&"copy_aim_track_s")) * 0.5 * 60.0))
	await _save("16_mira_sigue.png")
	await _until(func() -> bool: return bool(copy.call(&"is_aim_locked")), 2.0)
	await _frames(4)
	await _save("17_mira_fijada.png")
	await _until(func() -> bool: return not (copy.call(&"get_beam") as Array).is_empty(), 2.0)
	await _frames(2)
	await _save("18_laser_le_da.png")
	# Segunda tanda: se aparta de la mira fijada.
	state.set(&"sync_rate", 100.0)
	await _frames(int((float(copy.get(&"cooldown_s")) + 2.0) * 60.0))
	await _place(isak, eco, COL)
	copy.call(&"reset_patrol")
	await _until(func() -> bool: return bool(copy.call(&"is_aim_locked")), 8.0)
	Input.action_press(&"move_left")
	await _until(func() -> bool: return not (copy.call(&"get_beam") as Array).is_empty(), 2.0)
	Input.action_release(&"move_left")
	await _frames(2)
	await _save("19_laser_esquivado.png")
	quit(0 if _ok else 1)


func _place(isak: Node2D, eco: Node2D, col: float) -> void:
	isak.global_position = Vector2((col + 0.5) * TILE, (ROW + 1.0) * TILE)
	isak.set(&"velocity", Vector2.ZERO)
	isak.call(&"snap_camera")
	eco.global_position = isak.global_position + Vector2(-48.0, -120.0)
	await _frames(20)


func _until(cond: Callable, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		if cond.call():
			return
		await physics_frame
	print("render_vitrine_aim: tiempo agotado esperando")
	_ok = false


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _save(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var err: Error = image.save_png(_out.path_join(file_name))
	if err != OK:
		_ok = false
	print("render_vitrine_aim: %s (%s)" % [file_name, error_string(err)])
