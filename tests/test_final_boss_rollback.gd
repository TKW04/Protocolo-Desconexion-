# Escape y rollback de fin de vuelta del jefe final (paso 22 de
# docs/propuesta-mundo-6.md §7.7, 2026-11-04): tras la tercera serie al vacio la copia
# cae de rodillas, entrega boss_w6_l1 «Sin cobertura» SIN GUARDAR (antes del
# rollback), escapa por el espejo con su linea y Eco restaura la copia de seguridad;
# GameState.apply_rollback(ROLLBACK_FINAL_BOSS): lap + 1 (Kernel), la Papelera con lo
# de siempre, los mapas restaurados, los secretos y los recuerdos conservados SALVO
# msg_6_boss (se pierde), las VIDAS CONSERVADAS y todo sin guardar. Un game over
# normal no cambia. El flujo real: la arena -> el hub en Kernel con la linea de Eco.
extends GutTest

const ARENA: PackedScene = preload("res://scenes/levels/6-final.tscn")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const PATH: String = "user://test_final_boss_rollback.json"
const DT: float = 1.0 / 60.0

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


func after_each() -> void:
	get_tree().paused = false
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


## Progreso de quien acaba de vencer al Nodo Maestro y llega al jefe final.
func _progress() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
			GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]:
		GameState.obtain_ability(ability)
	for id: String in ["1-1", "1-2", "1-3", "1-boss", "2-1", "2-2", "2-3", "2-boss", "3-1", "3-2", "3-3", "3-boss"]:
		GameState.mark_level_completed(StringName(id))
	GameState.install_hub_upgrade(&"hub_update_4_6")
	for id: String in ["4-1", "4-2", "4-3", "4-boss", "5-1", "5-2", "5-3", "5-boss", "6-1", "6-2", "6-3", "6-boss"]:
		GameState.mark_level_completed(StringName(id))
	for n: int in [1, 2, 3, 4, 5]:
		GameState.obtain_memory(StringName("boss_w%d_l1" % n))
	GameState.obtain_memory(&"msg_1_1")
	GameState.obtain_memory(&"msg_6_boss")
	GameState.attention_points = 37
	GameState.capture_attention_point(&"1-1", &"p_1", 0)
	GameState.mark_secret_found(&"1-1", &"A")


func test_memory_is_renamed_sin_cobertura() -> void:
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_eq(catalog.title(&"boss_w6_l1"), "Sin cobertura", "Antes «Fragmento de pausa»")
	assert_string_contains(catalog.text(&"boss_w6_l1"), "Señal perdida")
	assert_eq(catalog.fragmented_on_lap(&"msg_6_boss"), 2, "Se pierde al pasar a Kernel")


func test_final_rollback_rules() -> void:
	_progress()
	GameState.save_game()
	GameState.lose_life()
	var lives: int = GameState.lives
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	assert_eq(String(report["reason"]), "final_boss")
	assert_eq(int(report["from_lap"]), 1)
	assert_eq(GameState.lap, GameState.LAP_NORMAL, "lap + 1: Kernel")
	assert_eq(GameState.lives, lives, "Las vidas se conservan")
	assert_true(GameState.has_trash_pending(), "Papelera llena")
	var trash: Dictionary = GameState.get_trash()
	assert_eq(int(trash[GameState.TRASH_POINTS]), 37, "Los puntos a la Papelera")
	assert_true((trash[GameState.TRASH_ABILITIES] as Array).has("laser"), "Las habilidades a la Papelera")
	assert_true(GameState.is_ability_obtained(GameState.ABILITY_PULSE), "El pulso se queda")
	assert_false(GameState.has_memory(&"msg_6_boss"), "El mensaje sellado se pierde")
	assert_eq(report["lost_memories"], ["msg_6_boss"])
	for n: int in [1, 2, 3, 4, 5]:
		assert_true(GameState.has_memory(StringName("boss_w%d_l1" % n)), "Las capas se conservan")
	assert_true(GameState.has_memory(&"msg_1_1"), "Los mensajes de secretos se conservan")
	assert_true(GameState.is_secret_found(&"1-1", &"A"), "Los secretos se conservan")
	assert_eq(GameState.get_captured_points(&"1-1").size(), 0, "Los puntos del mapa vuelven")
	assert_true(GameState.is_level_completed(&"6-boss"), "Los niveles completados siguen")
	assert_false(HubWorlds.is_final_boss_pending(), "En Kernel no hay espejo (sin diseñar)")
	assert_true(GameState.recover_trash())
	assert_true(GameState.has_unsaved_changes(), "Todo sin guardar: se guarda en Notas")


func test_game_over_is_unchanged() -> void:
	_progress()
	GameState.save_game()
	GameState.lose_life()
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_GAME_OVER)
	assert_eq(String(report["reason"]), "game_over")
	assert_eq(GameState.lap, GameState.LAP_EASY, "El game over no cambia de vuelta")
	assert_eq(GameState.lives, GameState.LIVES_MAX_DEFAULT, "El game over deja las 3 iniciales")
	assert_true(GameState.has_memory(&"msg_6_boss"), "El mensaje guardado vuelve con la copia")


# 2026-11-04: el game over deja las 3 iniciales, pero el rollback de fin de vuelta
# no es un game over: conserva las vidas extra y las que se tenian.
func test_final_rollback_keeps_extra_lives() -> void:
	_progress()
	GameState.lives_max = 5
	GameState.lives = 5
	GameState.save_game()
	GameState.lose_life()
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	assert_eq(String(report["reason"]), "final_boss")
	assert_eq(GameState.lives_max, 5, "Fin de vuelta: lives_max se conserva")
	assert_eq(GameState.lives, 4, "Fin de vuelta: las vidas que tenia")


func test_final_lines_name_the_new_access() -> void:
	var lines: PackedStringArray = GameOverIntro.lines_for({"reason": "final_boss", "trash_has_content": true, "lap": 2})
	assert_eq(lines.size(), 3)
	assert_string_contains(lines[0], "Acceso: Kernel")
	assert_false("\n".join(lines).contains("vuelta"), "Nunca dice vuelta")


func test_escape_grants_sin_cobertura_and_signals_the_rollback() -> void:
	_progress()
	var level: Node = ARENA.instantiate()
	var boss: IsakOptimized = null
	for node: Node in level.find_children("*", "", true, false):
		if node is IsakOptimized:
			boss = node as IsakOptimized
	boss.intro_on_arrival = false
	boss.auto_process = false
	boss.lap_override = 1
	add_child_autofree(level)
	await wait_physics_frames(2)
	var escaped: Array[int] = []
	var on_escape := func(lap: int) -> void: escaped.append(lap)
	EventBus.final_boss_escaped.connect(on_escape)
	boss.start()
	for i: int in boss.get_total_hits():
		boss.take_core_hit(1)
	assert_true(boss.is_defeated())
	await get_tree().process_frame
	var ending := boss.get_ending() as FinalEndingEscape
	assert_not_null(ending, "Final de Caché: el escape")
	ending.auto_process = false
	assert_true(boss.is_kneeling(), "Cae de rodillas")
	ending.advance(1.5)
	assert_eq(ending.get_stage(), FinalEndingEscape.Stage.REWARD)
	assert_eq(ending.get_granted(), [&"boss_w6_l1"], "Entrega «Sin cobertura»")
	assert_true(GameState.has_unsaved_changes(), "Sin guardar")
	var reward: BossReward = ending.get_reward()
	assert_not_null(reward, "Con su panel")
	assert_eq(reward.get_text(&"title"), "Sin cobertura")
	reward.advance(1.0)
	assert_true(reward.confirm())
	await get_tree().process_frame
	ending.advance(0.1)
	assert_eq(ending.get_stage(), FinalEndingEscape.Stage.WALK)
	ending.advance(1.7)
	assert_eq(ending.get_stage(), FinalEndingEscape.Stage.LINE_ESCAPE, "«Todavía no. Te restauro.»")
	var box: EcoTextBox = level.get_node(^"EcoTextBox") as EcoTextBox
	for i: int in 1800:
		box.advance(DT)
		ending.advance(DT)
		if ending.is_done():
			break
	assert_true(boss.is_mirror_broken(), "El espejo se rompe")
	assert_true(ending.is_done())
	assert_eq(escaped, [1], "EventBus.final_boss_escaped")
	assert_true(GameState.has_memory(&"msg_6_boss"), "El sellado sigue sin abrir hasta el rollback")
	EventBus.final_boss_escaped.disconnect(on_escape)


func test_flow_arena_to_hub_in_kernel() -> void:
	_progress()
	GameState.save_game()
	var main := MAIN_SCENE.instantiate() as LevelRunner
	main.auto_advance = false
	main.start_level_id = "6-final"
	add_child_autofree(main)
	main.advance(5.0)
	assert_eq(main.get_level_id(), "6-final")
	var reports: Array[Dictionary] = []
	main.final_rollback.connect(func(r: Dictionary) -> void: reports.append(r))
	EventBus.final_boss_escaped.emit(1)
	main.advance(5.0)
	main.advance(5.0)
	assert_eq(reports.size(), 1, "Rollback de fin de vuelta")
	assert_true(main.is_in_hub(), "Vuelve al hub")
	assert_eq(GameState.lap, GameState.LAP_NORMAL)
	var hub: HubRoom = main.get_hub()
	assert_eq(hub.get_current_page(), 1, "Llega por la pagina 1")
	assert_not_null(hub.get_game_over_intro(), "Eco lo cuenta")
	assert_string_contains("\n".join(hub.get_game_over_intro().get_lines()), "Acceso: Kernel")
	assert_not_null(hub.get_node_or_null(^"MirrorShards"), "Los trozos del espejo en el dock")
	assert_null(hub.get_final_mirror(), "Sin espejo en Kernel")
