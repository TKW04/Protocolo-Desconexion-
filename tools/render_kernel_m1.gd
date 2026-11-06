## Capturas a 1:1 (1280x720) del M1 en Kernel (2026-11-05, prueba del usuario): el Aviso y el receptor danado.
##   01_aviso_apunta.png        1-1k, Tramo 1: el Aviso ve a Isak y su mira (linea fina ambar) lo sigue
##   02_aviso_bloqueado.png     la mira se bloquea: linea gruesa que parpadea en la direccion del disparo
##   03_aviso_dispara.png       el rayo sale en la direccion bloqueada (Isak ya se ha apartado)
##   04_receptor_danado.png     1-1k, Tramo 2a: el receptor que falla (tinte apagado y senal de danado) y su
##                              puente bloqueado (candado con aspa)
##   05_receptor_pulso.png      tras un pulso: chispa gris, las senales destellan y el primer tile asoma
##   06_ladron_zarpazo.png      un Ladron de likes con los params de Kernel arma el zarpazo (dedos rojos)
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_kernel_m1.gd [-- carpeta_salida]
extends SceneTree

const DEFAULT_OUT: String = "user://kernel_m1"
const SETTLE_FRAMES: int = 20
const T: float = 64.0

var _out: String
var _level: Node
var _isak: Node2D
var _state: Node
var _ok: bool = true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_state = root.get_node(^"GameState")
	_state.call(&"reset_progress")
	for notice: StringName in [&"pulse", &"laser", &"debug", &"dash"]:
		_state.call(&"mark_notice_seen", notice)
	await _aviso()
	await _receptor()
	await _ladron()
	quit(0 if _ok else 1)


func _load(scene: String) -> void:
	if _level != null:
		_level.queue_free()
		await process_frame
	_level = (load(scene) as PackedScene).instantiate()
	root.add_child(_level)
	_isak = _level.get_node(^"Isak")
	await _frames(5)


func _aviso() -> void:
	await _load("res://scenes/levels/1-1k.tscn")
	var sign: Node = _level.get_node(^"Enemies/aviso_t1")
	# Fuera de su vista, quieto; despues se acerca andando hasta que apunta.
	await _place(40.0, 9)
	sign.call(&"reset_patrol")
	await _place(20.0, 9)
	await _until(func() -> bool: return bool(sign.call(&"is_aiming")), 240, "mira")
	await _frames(25)
	await _save("01_aviso_apunta.png")
	await _until(func() -> bool: return bool(sign.call(&"is_locked")), 120, "bloqueo")
	await _frames(6)
	await _save("02_aviso_bloqueado.png")
	# Isak se aparta tras el bloqueo (como el jugador) y el rayo sale donde estaba.
	_isak.global_position.x += 110.0
	await _until(func() -> bool: return not (sign.call(&"get_beam") as Array).is_empty(), 60, "disparo")
	await _save("03_aviso_dispara.png")


func _receptor() -> void:
	await _load("res://scenes/levels/1-1k.tscn")
	await _place(54.0, 9)
	await _frames(30)
	await _save("04_receptor_danado.png")
	var receiver: Node = null
	for node: Node in get_nodes_in_group(&"pulse_receiver"):
		if bool(node.get(&"fails")):
			receiver = node
	if receiver == null:
		_ok = false
		push_error("render_kernel_m1: no hay receptor que falle")
		return
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 96.0
	shape.shape = circle
	area.add_child(shape)
	_level.add_child(area)
	area.global_position = (receiver.call(&"get_hit_rect") as Rect2).get_center()
	await _frames(1)
	root.get_node(^"EventBus").emit_signal(&"pulse_fired", area)
	await _frames(4)
	await _save("05_receptor_pulso.png")


func _ladron() -> void:
	# Un Ladron de likes con los params de Kernel (world_enemy_rules["*"] de data/lap_profiles.json) en el suelo
	# del Tramo 1 del 1-1k (en el M1 no sale: aqui solo para la captura).
	await _load("res://scenes/levels/1-1k.tscn")
	var thief: Node2D = (load("res://scenes/enemies/like_thief.tscn") as PackedScene).instantiate()
	thief.set(&"patrol_range_px", 0.0)
	thief.position = Vector2(8.5 * T, 10.0 * T)
	_level.get_node(^"Enemies").add_child(thief)
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lap_profiles.json"))
	var rule: Dictionary = profile["2"]["world_enemy_rules"]["*"]["like_thief"]["set"]
	for key: String in rule:
		thief.set(key, rule[key])
	_state.call(&"set_likes", 8)
	await _place(11.0, 9)
	await _until(func() -> bool: return String(thief.call(&"get_state")) == "windup", 240, "zarpazo")
	await _frames(4)
	await _save("06_ladron_zarpazo.png")


func _place(col: float, row: int) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, (row + 1) * T)
	_isak.set(&"velocity", Vector2.ZERO)
	if _isak.has_method(&"snap_camera"):
		_isak.call(&"snap_camera")
	await _frames(SETTLE_FRAMES)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _until(condition: Callable, max_frames: int, what: String) -> void:
	for i: int in max_frames:
		if condition.call():
			return
		await physics_frame
	_ok = false
	push_error("render_kernel_m1: no se llego a '%s'" % what)


func _save(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = _out.path_join(file_name)
	var err: Error = image.save_png(path)
	print("render_kernel_m1: %s (%s) Isak=%s" % [path, error_string(err), _isak.global_position])
