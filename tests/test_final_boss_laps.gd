# Jefe final por vueltas (paso 20 de docs/propuesta-mundo-6.md §7.9, 2026-11-04):
# laps.<n> lista las fases (ids del registro IsakOptimized.PHASE_SCRIPTS, un script
# por fase) y el final; SOLO Caché esta diseñada. Kernel y Raíz SIN DISEÑAR dan un
# error claro («Vuelta sin diseñar (Kernel)») y la pelea no empieza: nunca caen en la
# version de Caché. Una fase o un final desconocidos, tambien.
extends GutTest

const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/isak_optimized.tscn")
const DATA: String = "res://data/bosses/isak_optimized.json"

var _world: Node2D


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func after_each() -> void:
	_world = null
	get_tree().paused = false


func _boss(lap: int) -> IsakOptimized:
	_world = Node2D.new()
	var boss := BOSS_SCENE.instantiate() as IsakOptimized
	boss.intro_on_arrival = false
	boss.defeat_sequence = false
	boss.auto_process = false
	boss.lap_override = lap
	_world.add_child(boss)
	add_child_autofree(_world)
	return boss


func test_data_only_designs_cache() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var laps: Dictionary = data["laps"]
	assert_eq(laps.keys(), ["1"], "Solo Caché en los datos (Kernel y Raíz: ideas del usuario)")
	assert_eq(laps["1"]["phases"], ["duel", "cables", "airplane"])
	assert_eq(String(laps["1"]["ending"]), "escape_rollback")
	assert_eq((laps["1"]["hits_per_phase"] as Array).size(), (laps["1"]["phases"] as Array).size())


func test_cache_builds_its_phase_modules() -> void:
	var boss: IsakOptimized = _boss(1)
	assert_true(boss.is_lap_designed())
	assert_eq(boss.get_undesigned_error(), "")
	assert_eq(boss.get_phase_ids(), [&"duel", &"cables", &"airplane"])
	assert_true(boss.get_phase_module(1) is FinalPhaseDuel)
	assert_true(boss.get_phase_module(2) is FinalPhaseCables)
	assert_true(boss.get_phase_module(3) is FinalPhaseAirplane)
	assert_eq(boss.get_ending_id(), &"escape_rollback")
	boss.start()
	assert_true(boss.is_fighting(), "Caché: la pelea empieza")
	assert_eq(boss.get_phase(), 1)


func test_kernel_is_undesigned_with_a_clear_error() -> void:
	var boss: IsakOptimized = _boss(2)
	var laps: Array[int] = []
	boss.undesigned.connect(func(lap: int) -> void: laps.append(lap))
	assert_false(boss.is_lap_designed(), "Kernel sin diseñar")
	assert_string_contains(boss.get_undesigned_error(), "Vuelta sin diseñar")
	assert_string_contains(boss.get_undesigned_error(), "Kernel")
	assert_eq(boss.get_phase_ids().size(), 0, "No cae en las fases de Caché")
	boss.start()
	assert_false(boss.is_fighting(), "La pelea no empieza")
	assert_eq(laps, [2])


func test_root_is_undesigned_with_a_clear_error() -> void:
	var boss: IsakOptimized = _boss(3)
	assert_false(boss.is_lap_designed())
	assert_string_contains(boss.get_undesigned_error(), "Raíz")
	boss.begin_intro()
	assert_false(boss.is_fighting())


func test_unknown_phase_or_ending_is_an_error() -> void:
	var boss: IsakOptimized = _boss(1)
	var data: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary).duplicate(true)
	data["laps"]["1"]["phases"] = ["duel", "teleport", "airplane"]
	boss.load_config(data)
	boss._check_lap()
	assert_false(boss.is_lap_designed())
	assert_string_contains(boss.get_undesigned_error(), "Fase sin diseñar: teleport")
	data["laps"]["1"]["phases"] = ["duel", "cables", "airplane"]
	data["laps"]["1"]["ending"] = "decision"
	boss.load_config(data)
	boss._check_lap()
	assert_false(boss.is_lap_designed(), "decision: reservado, sin diseñar")
	assert_string_contains(boss.get_undesigned_error(), "Final sin diseñar")
	assert_true(IsakOptimized.ENDING_SCRIPTS.has(&"trick_rollback"), "Reservado en el registro")
	assert_null(IsakOptimized.ENDING_SCRIPTS[&"trick_rollback"])
