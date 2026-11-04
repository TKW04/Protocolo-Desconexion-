# Gancho del video de rollback de fin de vuelta (paso 6 de docs/propuesta-kernel.md
# §6 y §8, 2026-11-04): final_boss.cinematic.by_lap de data/hub.json. Sin archivo
# (hoy, ruta vacia) se salta sin error y el flujo arena -> hub en Kernel no cambia;
# con un .ogv de prueba (tests/fixtures/rollback_test.ogv, tools/make_test_video.gd)
# se reproduce con la pantalla en negro y despues llega el rollback a Kernel.
extends GutTest

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const PATH: String = "user://test_rollback_cinematic.json"
const TEST_VIDEO: String = "res://tests/fixtures/rollback_test.ogv"

var _saved_path: String


func before_all() -> void:
	EcoTextBox.pause_important = false
	BossReward.pause_tree = false


func after_all() -> void:
	EcoTextBox.pause_important = true
	BossReward.pause_tree = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	HubFinalReveal.reset_session()
	RollbackCinematic.reset_session()
	RollbackCinematic.video_override.clear()


func after_each() -> void:
	RollbackCinematic.video_override.clear()
	get_tree().paused = false
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _progress() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	GameState.install_hub_upgrade(&"hub_update_4_6")
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))


func test_data_has_the_hook_without_video() -> void:
	for lap: int in [1, 2]:
		var cfg: Dictionary = RollbackCinematic.config(lap)
		assert_true(cfg.has("video"), "by_lap.%d con video" % lap)
		assert_eq(String(cfg["video"]), "", "Aun sin video del usuario")
		assert_true(bool(cfg.get("skippable_after_first", false)))
		assert_false(RollbackCinematic.can_play(lap), "Sin archivo no se reproduce")
	assert_eq(RollbackCinematic.config(3), {}, "Raíz no tiene rollback")


func test_missing_file_is_skipped_without_error() -> void:
	RollbackCinematic.video_override[1] = "res://assets/video/no_existe.ogv"
	assert_false(RollbackCinematic.can_play(1))
	var cinematic := RollbackCinematic.new()
	add_child_autofree(cinematic)
	watch_signals(cinematic)
	assert_false(cinematic.play(1))
	await wait_physics_frames(2)
	assert_signal_emitted(cinematic, "finished", "Termina enseguida")
	assert_false(cinematic.is_playing())


func test_test_video_plays_and_finishes() -> void:
	RollbackCinematic.video_override[1] = TEST_VIDEO
	assert_true(RollbackCinematic.can_play(1))
	var cinematic := RollbackCinematic.new()
	add_child_autofree(cinematic)
	watch_signals(cinematic)
	assert_true(cinematic.play(1))
	assert_true(cinematic.is_in_group(RollbackCinematic.GROUP_BLOCKER), "Sin menu de pausa encima")
	assert_false(cinematic.is_skippable(), "La primera vez no se salta")
	await wait_for_signal(cinematic.finished, 5.0)
	assert_signal_emitted(cinematic, "finished", "El video de 1 s termina")
	var again := RollbackCinematic.new()
	add_child_autofree(again)
	again.play(1)
	assert_true(again.is_skippable(), "Desde la segunda vez se puede saltar")


func test_flow_without_video_is_unchanged() -> void:
	_progress()
	GameState.save_game()
	var main := MAIN_SCENE.instantiate() as LevelRunner
	main.auto_advance = false
	main.start_level_id = "6-final"
	add_child_autofree(main)
	main.advance(5.0)
	EventBus.final_boss_escaped.emit(1)
	main.advance(5.0)
	assert_null(main.get_rollback_cinematic(), "Sin video no hay cinematica")
	main.advance(5.0)
	assert_true(main.is_in_hub())
	assert_eq(GameState.lap, GameState.LAP_NORMAL)


func test_flow_with_video_plays_then_rolls_back() -> void:
	_progress()
	GameState.save_game()
	RollbackCinematic.video_override[1] = TEST_VIDEO
	var main := MAIN_SCENE.instantiate() as LevelRunner
	main.auto_advance = false
	main.start_level_id = "6-final"
	add_child_autofree(main)
	main.advance(5.0)
	var reports: Array[Dictionary] = []
	main.final_rollback.connect(func(r: Dictionary) -> void: reports.append(r))
	EventBus.final_boss_escaped.emit(1)
	main.advance(5.0)
	var cinematic: RollbackCinematic = main.get_rollback_cinematic()
	assert_not_null(cinematic, "El video empieza tras el fundido")
	assert_true(get_tree().paused, "Juego en pausa durante el video")
	assert_eq(GameState.lap, GameState.LAP_EASY, "Aun sin rollback")
	assert_eq(reports.size(), 0)
	await wait_for_signal(cinematic.finished, 5.0)
	main.advance(5.0)
	assert_eq(reports.size(), 1, "Rollback tras el video")
	assert_false(get_tree().paused, "Pausa quitada")
	assert_true(main.is_in_hub(), "Llega al hub")
	assert_eq(GameState.lap, GameState.LAP_NORMAL, "Acceso: Kernel")
	assert_null(main.get_rollback_cinematic())
