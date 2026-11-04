## Bot de Kernel (tanda K1 de docs/propuesta-kernel.md §8, pasos 7-9, 2026-11-04): carga la escena principal
## (scenes/main.tscn, LevelRunner) en un nivel de Kernel real (--level 1-1k|1-2k|1-3k; 1-1k por defecto) y sigue el
## camino que exporta tools/validate_level.py (formato isak-path/1) con la fisica real y las acciones del Input Map,
## nunca Q ni Esc. Extiende el bot de La Nube (tools/cloud_bot.gd), que extiende los de la tienda, el chat, la galeria,
## el 1-3 y la torre: sabe todos los pasos de los Mundos 1-6 (receptores, Posponer, dash, golpe al suelo, Comprimir,
## combos, Modo Avion…), que es lo que piden los parches de Kernel.
## Progreso: quien llega a Kernel tras el rollback de fin de Caché (GameState.lap = 2, todo Caché completado, todo
## el kit con la Combinacion, Eco, Notas, Calc y la Linterna, las capas Caché de los jefes, la Papelera ya
## recuperada) y, para el 1-2k y el 1-3k, los niveles anteriores de Kernel completados; 0 puntos de atencion.
## Comprobaciones: las del bot de La Nube (completa el nivel y vuelve al hub con el en completed_levels; 0 muertes,
## 0 golpes; duracion frente al 40-55 % del objetivo) y, ademas, el nivel carga con lap 2 y el aspecto Kernel.
## Lo lanza tools/play_kernel_bot.gd (uso y argumentos alli).
extends "res://tools/cloud_bot.gd"

const KERNEL_LEVELS: PackedStringArray = ["1-1k", "1-2k", "1-3k"]
const CACHE_LEVELS: Array[StringName] = [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1",
	&"3-2", &"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
	&"6-3", &"6-boss"]

var _kernel_world: int = 1


func _ready() -> void:
	super._ready()
	if OS.get_cmdline_user_args().find("--level") < 0:
		_gallery_level = "1-1k"


func _level_problem() -> String:
	if _profile != "frugal":
		return "el bot de Kernel solo tiene el perfil frugal"
	if not KERNEL_LEVELS.has(_gallery_level):
		return "nivel desconocido: %s (usa --level %s)" % [_gallery_level, "|".join(KERNEL_LEVELS)]
	var file: String = "res://data/levels/%s.json" % _gallery_level
	if not FileAccess.file_exists(file):
		return "el %s aun no existe (data/levels/%s.json)" % [_gallery_level, _gallery_level]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary or int((data as Dictionary).get("lap", 1)) != 2:
		return "el %s no es un nivel de Kernel (lap 2)" % _gallery_level
	_kernel_world = int((data as Dictionary).get("world", 1))
	_target_s = float((data as Dictionary).get("target_duration_s", 0.0))
	return ""


func _is_test_room() -> bool:
	return false


func _bot_label() -> String:
	return "play_kernel_bot (%s)" % _gallery_level


func _path_cache_file() -> String:
	return "user://kernel_bot_path_%s.json" % _gallery_level


func _setup_progress() -> void:
	GameState.reset_progress()
	GameState.lap = GameState.LAP_NORMAL
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC, GameState.ALLY_LINTERNA]:
		GameState.meet_ally(ally)
	var abilities: Array[StringName] = [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
		GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]
	for ability: StringName in abilities:
		GameState.obtained_abilities[ability] = true
		GameState.seen_notices[ability] = true
		GameState.set_ability_unlocked(ability, true)
	GameState.seen_notices[&"combo_5_2"] = true
	for level: StringName in CACHE_LEVELS:
		GameState.unlock_level(level)
		GameState.mark_level_completed(level)
	GameState.install_hub_upgrade(UPGRADE_4_6)
	for n: int in range(1, 7):
		GameState.memories[StringName("boss_w%d_l1" % n)] = true
	for level: String in KERNEL_LEVELS:
		GameState.unlock_level(StringName(level))
		if level == _gallery_level:
			break
		GameState.mark_level_completed(StringName(level))
	GameState.attention_points = 0
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.get_debug_energy_max()


func _check_level_loaded() -> bool:
	if not super._check_level_loaded():
		return false
	if GameState.lap != GameState.LAP_NORMAL:
		return _fail("el %s no se juega en Kernel (lap %d)" % [_gallery_level, GameState.lap])
	if _level.find_child("KernelGlitch", true, false) == null:
		return _fail("el %s no tiene la capa KernelGlitch" % _gallery_level)
	return true


## Hub tras un nivel de Kernel: llegada por el vortice; la carpeta de su mundo sigue «extraña».
func _hub() -> bool:
	var hub: HubRoom = _runner.get_hub()
	var limit: int = _frame + 60 * 10
	while _frame < limit and not hub.has_arrived():
		await _tick()
	if not hub.has_arrived():
		return _fail("Isak no llega al hub por el vortice")
	_shot("20_hub")
	await _wait_frames(6)
	var world: Dictionary = HubWorlds.world(StringName("m%d" % _kernel_world))
	_note("hub: carpeta M%d %s (aspecto %s); %s completado %s" % [_kernel_world, String(HubWorlds.folder_state(world)),
		String(HubWorlds.kernel_look(world)), _gallery_level, GameState.is_level_completed(StringName(_gallery_level))])
	return true


## Fase de los clips (wait_phase con clip_cycle_s): ademas de los videos y las Copias de Feed, el Comentarista (M2),
## que en Kernel sale en mundos sin bot del feed (como en tools/feed_bot.gd: su _cycle_t, -1 en la espera inicial).
func _clip_time(node: Node) -> float:
	if node is Commenter:
		var t: Variant = node.get(&"_cycle_t")
		return float(t) if t != null and float(t) >= 0.0 else -1.0
	return super._clip_time(node)
