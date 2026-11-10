extends GutTest
# Borde del scroll y caidas en Kernel (2026-11-10, prueba del usuario del M2 en Kernel: «el borde del
# scroll y las caidas hacen mas dano que en Caché cuando el piso se te acaba»; docs/propuesta-kernel.md
# §8.1). Todo nivel de Kernel lleva hazard_damage_scale (1,5) y fall_sync_damage (15) del perfil
# (data/lap_profiles.json); GeneratedLevel fija la escala en GameState y el borde del scroll pasa por
# GameState.apply_hazard_damage (10 -> 15); caer por debajo del nivel cuesta la vida y ademas reaparece
# con 15 de Sync menos. Caché no lleva los campos (x1, reaparece lleno). Y las paradas respawn_only del
# scroll (Kernel del M2: «que nunca pause») no paran al cruzarlas, solo al reaparecer.

const IsakSim = preload("res://tests/support/isak_sim.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const SCROLL_SCENE: PackedScene = preload("res://scenes/levels/scroll_test.tscn")
const SAVE: String = "user://test_kernel_hazard_damage.json"
const DT: float = 1.0 / 60.0
const T: float = 64.0
const EPS: float = 0.01
const KERNEL_LEVELS: PackedStringArray = ["1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk",
	"3-1k", "3-2k", "3-3k", "3-bossk", "4-1k", "4-2k", "4-3k", "4-bossk", "5-1k", "5-2k", "5-3k", "5-bossk",
	"6-1k", "6-2k", "6-3k", "6-bossk"]

var _level: GeneratedLevel
var _main: LevelRunner
var _saved_path: String
var _saved_level: StringName
var _saved_lap: int


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_level = GameState.current_level
	_saved_lap = GameState.lap
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.hazard_damage_scale = 1.0
	DebugMode.input_enabled = false
	DebugMode.reset()


func after_each() -> void:
	if is_instance_valid(_level):
		_level.free()
	_level = null
	if is_instance_valid(_main):
		_main.free()
	_main = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	Engine.time_scale = 1.0
	SaveFile.delete(SAVE)
	GameState.save_path = _saved_path
	GameState.current_level = _saved_level
	GameState.lap = _saved_lap
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.hazard_damage_scale = 1.0
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL


func _scene_prop(level_id: String, prop: StringName, fallback: float) -> float:
	var state: SceneState = (load("res://scenes/levels/%s.tscn" % level_id) as PackedScene).get_state()
	for i: int in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == prop:
			return float(state.get_node_property_value(0, i))
	return fallback


func test_apply_hazard_damage_scales() -> void:
	assert_almost_eq(GameState.apply_hazard_damage(10.0), 10.0, EPS, "Caché: x1")
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.hazard_damage_scale = 1.5
	assert_almost_eq(GameState.apply_hazard_damage(10.0), 15.0, EPS, "Kernel: x1,5")
	assert_almost_eq(GameState.sync_rate, GameState.SYNC_RATE_MAX - 15.0, EPS)


func test_every_kernel_scene_carries_the_hazard_fields_and_cache_does_not() -> void:
	var profile: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/lap_profiles.json")) as Dictionary)["2"]
	for level: String in KERNEL_LEVELS:
		assert_almost_eq(_scene_prop(level, &"hazard_damage_scale", 1.0), float(profile["hazard_damage_scale"]), EPS,
				"%s: el borde dana mas" % level)
		assert_almost_eq(_scene_prop(level, &"fall_sync_damage", 0.0), float(profile["fall_sync_damage"]), EPS,
				"%s: la caida cuesta Sync" % level)
		var cache: String = level.substr(0, level.length() - 1)
		assert_almost_eq(_scene_prop(cache, &"hazard_damage_scale", 1.0), 1.0, EPS, "%s: Caché x1" % cache)
		assert_almost_eq(_scene_prop(cache, &"fall_sync_damage", 0.0), 0.0, EPS, "%s: Caché sin coste" % cache)


## Golpe real del borde del scroll en la sala scroll_test con la escala `scale`: el Sync que quita.
func _edge_hit(scale: float) -> float:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	_level = SCROLL_SCENE.instantiate() as GeneratedLevel
	_level.hazard_damage_scale = scale
	var isak := _level.get_node(^"Isak") as Isak
	var sim := IsakSim.new(DT)
	sim.attach(isak)
	add_child(_level)
	sim.take_manual_control()
	await wait_physics_frames(2)
	sim.settle()
	assert_almost_eq(GameState.hazard_damage_scale, scale, EPS, "El nivel fija la escala al entrar")
	var cam: ScrollCamera = isak.get_scroll_camera()
	isak.global_position = Vector2(5.5 * T, cam.get_bottom() + 40.0)
	isak.velocity = Vector2.ZERO
	sim.step()
	var lost: float = GameState.SYNC_RATE_MAX - GameState.sync_rate
	_level.free()
	_level = null
	assert_almost_eq(GameState.hazard_damage_scale, 1.0, EPS, "Al salir vuelve a 1")
	return lost


func test_scroll_edge_hurts_more_in_kernel() -> void:
	var cache: float = await _edge_hit(1.0)
	var kernel: float = await _edge_hit(1.5)
	assert_almost_eq(cache, 10.0, EPS, "Caché: el borde quita 10")
	assert_almost_eq(kernel, 15.0, EPS, "Kernel: el borde quita 15")


func _fall_sync(level_id: String, lap: int) -> float:
	GameState.use_save_path(SAVE, true)
	GameState.reset_progress()
	EcoProgress.meet_eco_with_pulse()
	EcoProgress.meet_notas()
	GameState.lap = lap
	GameState.unlock_level(StringName(level_id))
	GameState.lives_max = 3
	GameState.refill_lives()
	_main = MAIN_SCENE.instantiate() as LevelRunner
	_main.auto_advance = false
	_main.start_level_id = level_id
	add_child(_main)
	_main.advance(5.0)
	await wait_physics_frames(5)
	var lives: int = GameState.lives
	var isak: Isak = _main.get_isak()
	isak.global_position = Vector2(isak.global_position.x, _main.get_fall_limit_y() + 256.0)
	isak.velocity = Vector2.ZERO
	assert_true(_main.check_fall(), "%s: la caida se detecta" % level_id)
	_main.advance(5.0)
	_main.advance(5.0)
	await wait_physics_frames(3)
	assert_eq(GameState.lives, lives - 1, "%s: la caida cuesta una vida" % level_id)
	var sync: float = GameState.sync_rate
	_main.free()
	_main = null
	return sync


func test_fall_costs_sync_on_top_of_the_life_only_in_kernel() -> void:
	var cache: float = await _fall_sync("1-1", 1)
	var kernel: float = await _fall_sync("1-1k", 2)
	assert_almost_eq(cache, GameState.get_sync_rate_max(), EPS, "Caché: reaparece lleno")
	assert_almost_eq(kernel, GameState.get_sync_rate_max() - 15.0, EPS, "Kernel: reaparece con 15 menos")


func test_respawn_only_stop_does_not_park_but_places_the_respawn() -> void:
	var config: Dictionary = {
		"start_resume_row": 56, "default_speed_tiles_s": 1.0,
		"stages": [{"y_from": 0, "y_to": 59, "speed_tiles_s": 1.0}],
		"stops": [{"id": "sync_1", "at_row": 33, "resume_row": 30, "respawn_only": true}],
		"safe_respawn": [[3, 56], [8, 50], [8, 44], [8, 38], [9, 30], [5, 24], [5, 18], [5, 12]],
	}
	var cam := ScrollCamera.load_from_file()
	cam.configure(Vector2(1280.0, 720.0), Rect2(0.0, 0.0, 20.0 * T, 60.0 * T), config, T)
	var feet := Vector2(3.5 * T, 40.0 * T)
	cam.update(feet, DT)  # arranca (pies por encima de la fila 56)
	var parked: bool = false
	for i: int in 60 * 40:
		cam.update(feet, DT)
		parked = parked or cam.is_parked()
	assert_false(parked, "Cruzar la parada respawn_only no para el scroll")
	assert_lt(cam.get_bottom(), 34.0 * T - 1.0, "El scroll sigue por encima de la parada")
	cam.reset_for(Vector2(9.5 * T, 31.0 * T))
	assert_eq(cam.get_parked_id(), &"sync_1", "Al reaparecer en el punto, el scroll se coloca en su parada")
	assert_almost_eq(cam.get_bottom(), 34.0 * T, EPS)
	cam.update(Vector2(9.5 * T, 31.0 * T), DT)
	assert_true(cam.is_parked(), "Parado hasta que Isak sube")
	cam.update(Vector2(9.5 * T, 29.0 * T), DT)
	assert_false(cam.is_parked(), "Arranca al subir por encima de resume_row")
