## Captura de los pinchos bajo el Modo oscuro en el 4-2 real (zona «silenciado_oscuro»,
## junto al mensaje msg_4_2; 2026-11-03): Isak con la Linterna junto al sobre, con
## parte de los pinchos bajo la luz y parte a oscuras. Sirve para comprobar que por
## encima del velo solo se ve la silueta de los pinchos, nunca el recuadro de su Area
## de dano. Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_dark_spikes.gd [-- carpeta_salida [nombre]
##   [--level=4-1] [--cell=x,y] [--no-light] [--debug] [--flash]]
## (2026-11-03: --level y --cell —pies de Isak en celdas— para revisar los pinchos a oscuras
## de cualquier nivel; --no-light, sin la Linterna conocida; --debug, con el Debug activo;
## --flash, con el flash del primer Influencer del nivel —Mundo 3— cegando a Isak).
extends SceneTree

const LEVEL: String = "4-2"
const DEFAULT_OUT: String = "user://dark_spikes"
## Pies de Isak: junto al sobre (celda 82, 11), sobre el suelo de la fila 12.
const ISAK_CELL: Vector2 = Vector2(82.5, 12.0)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var level_id: String = LEVEL
	var cell: Vector2 = ISAK_CELL
	var light: bool = true
	var debug: bool = false
	var flash: bool = false
	var plain: PackedStringArray = []
	for arg: String in args:
		if arg.begins_with("--level="):
			level_id = arg.trim_prefix("--level=")
		elif arg.begins_with("--cell="):
			var xy: PackedStringArray = arg.trim_prefix("--cell=").split(",")
			cell = Vector2(float(xy[0]), float(xy[1]))
		elif arg == "--no-light":
			light = false
		elif arg == "--debug":
			debug = true
		elif arg == "--flash":
			flash = true
		else:
			plain.append(arg)
	var out: String = plain[0] if plain.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	var name: String = plain[1] if plain.size() > 1 else "%s_pinchos_oscuro" % level_id
	DirAccess.make_dir_recursive_absolute(out)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset_progress")
	state.call(&"meet_ally", &"eco")
	if light:
		state.call(&"meet_ally", &"linterna")
	var level: Node = (load("res://scenes/levels/%s.tscn" % level_id) as PackedScene).instantiate()
	root.add_child(level)
	var isak: Node2D = level.get_node(^"Isak")
	await _frames(10)
	isak.global_position = cell * 64.0
	# Cierra las lineas de la Papelera (pausan) para que la vista quede libre.
	for i: int in 240:
		for box: Node in level.find_children("*", "EcoTextBox", true, false):
			if box.call(&"is_showing"):
				box.call(&"finish_typing")
				box.call(&"confirm")
		await physics_frame
	await _frames(30)
	if debug:
		state.call(&"obtain_ability", &"debug")
		Input.action_press(&"debug")
		await _frames(45)
	if flash:
		# Por nombre y con call(): un SceneTree -s no puede nombrar clases que usan autoloads.
		var veil_script: Script = load("res://scripts/effects/flash_veil.gd")
		var palette: Script = load("res://scripts/levels/world3_objects_config.gd")
		for b: Node in level.find_children("*", "InfluencerBot", true, false):
			var veil: Node = veil_script.call(&"for_node", b)
			veil.call(&"blind", b.call(&"get_veil_peak"), 5.0, b.get(&"veil_fade_s"),
				palette.call(&"color", b.get(&"veil_color_name"), Color.WHITE),
				palette.call(&"color", b.get(&"outline_color_name"), Color.RED),
				b.get(&"outline_px"), b.get(&"veil_z_index"))
			break
		await _frames(5)
	print("render_dark_spikes: Isak en %s" % isak.global_position)
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var ok: bool = image.save_png(out.path_join(name + ".png")) == OK
	print("render_dark_spikes: %s -> %s" % [name, out])
	quit(0 if ok else 1)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
