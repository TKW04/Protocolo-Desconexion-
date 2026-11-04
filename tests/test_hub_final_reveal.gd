# Revelacion del jefe final en el hub (paso 19 de docs/propuesta-mundo-6.md §6,
# 2026-11-04): estado CALCULADO (6-boss completado en una vuelta con entrada;
# persiste al guardar y cargar; antes de vencer al Nodo Maestro no hay espejo);
# secuencia LARGA una vez por sesion al llegar de 6-boss (Modo Avion que parpadea,
# notificaciones del borde, ranuras del candado, linea de Eco, piezas de la foto,
# el espejo que sube de la carpeta M3, Isak Optimizado que sale y vuelve a entrar,
# la linea de Notas) y CORTA despues; el espejo con prompt; la confirmacion sin
# guardar; la Papelera llena la bloquea; Kernel no tiene entrada (sin disenar).
extends GutTest

const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const PATH: String = "user://test_hub_final_reveal.json"
const DT: float = 0.05

var _hub: HubRoom
var _saved_path: String


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	HubFinalReveal.reset_session()
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)


func after_each() -> void:
	if _hub != null and is_instance_valid(_hub):
		_hub.free()
	_hub = null
	get_tree().paused = false
	HubFinalReveal.reset_session()
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


# --- Utilidades ---

func _complete_to(last: String) -> void:
	for id: String in ["1-1", "1-2", "1-3", "1-boss", "2-1", "2-2", "2-3", "2-boss", "3-1", "3-2", "3-3", "3-boss"]:
		GameState.unlock_level(StringName(id))
		GameState.mark_level_completed(StringName(id))
	GameState.install_hub_upgrade(&"hub_update_4_6")
	for id: String in ["4-1", "4-2", "4-3", "4-boss", "5-1", "5-2", "5-3", "5-boss", "6-1", "6-2", "6-3", "6-boss"]:
		GameState.unlock_level(StringName(id))
		GameState.mark_level_completed(StringName(id))
		if id == last:
			return


func _spawn(from_level: String = "") -> HubRoom:
	_hub = HUB_SCENE.instantiate() as HubRoom
	_hub.arrived_from_level = from_level
	add_child(_hub)
	var vortex: WarpVortex = _hub.get_arrival_vortex()
	if vortex != null:
		vortex.advance(5.0)
	return _hub


## Avanza la revelacion y el cuadro de texto `seconds` s (sin pausa, las lineas importantes se cierran solas).
func _pump(seconds: float) -> void:
	var reveal: HubFinalReveal = _hub.get_final_reveal()
	var box: EcoTextBox = _hub.get_text_box()
	var t: float = 0.0
	while t < seconds:
		t += DT
		if reveal != null:
			reveal.advance(DT)
		box.advance(DT)
		await get_tree().process_frame


func _go_page_1() -> void:
	_hub.slide_to_page(1)
	_hub.finish_page_slide()
	_hub.get_isak().global_position = Vector2(4.5 * 64.0, _hub.get_floor_y())


# --- Estado calculado ---

func test_pending_is_computed_from_the_master_node_victory() -> void:
	_complete_to("6-3")
	assert_false(HubWorlds.is_final_boss_pending(), "Antes de vencer al Nodo Maestro, no")
	GameState.mark_level_completed(&"6-boss")
	assert_true(HubWorlds.is_final_boss_pending(), "Tras 6-boss, pendiente")
	assert_eq(HubWorlds.final_boss_level(), &"6-final")
	assert_eq(String(HubWorlds.final_boss_entry().get("kind", "")), "mirror")
	assert_eq(int(HubWorlds.final_boss_entry().get("from_world", 0)), 3, "Sale de la carpeta de La Vitrina")
	GameState.lap = GameState.LAP_NORMAL
	assert_true(HubWorlds.final_boss_entry().is_empty(), "Kernel: sin entrada (sin disenar)")
	assert_false(HubWorlds.is_final_boss_pending(), "Kernel: sin espejo")


func test_pending_persists_after_save_and_load() -> void:
	_complete_to("6-boss")
	assert_true(GameState.save_game())
	GameState.reset_progress()
	assert_false(HubWorlds.is_final_boss_pending())
	assert_true(GameState.load_game())
	assert_true(HubWorlds.is_final_boss_pending(), "Sale del guardado (completed_levels): persiste")


func test_no_mirror_before_the_master_node() -> void:
	_complete_to("6-3")
	_spawn("6-3")
	assert_null(_hub.get_final_reveal(), "Sin revelacion")
	assert_null(_hub.get_final_mirror(), "Sin espejo")
	assert_false(_hub.enter_final_boss(), "No se puede cruzar")


# --- Secuencia larga ---

func test_long_sequence_from_6_boss() -> void:
	_complete_to("6-boss")
	_spawn("6-boss")
	var reveal: HubFinalReveal = _hub.get_final_reveal()
	assert_not_null(reveal, "Revelacion montada")
	assert_true(reveal.long_version, "Llegando de 6-boss: la larga")
	assert_eq(_hub.get_current_page(), 3, "Llega a la pagina 3")
	var mirror: MirrorPortal = _hub.get_final_mirror()
	assert_not_null(mirror)
	assert_false(mirror.visible, "El espejo aun no esta")
	assert_false(mirror.is_powered(), "Sin prompt")
	var slots: Array[int] = []
	var pieces: Array[int] = []
	reveal.slot_blinked.connect(func(i: int) -> void: slots.append(i))
	reveal.piece_blinked.connect(func(w: int) -> void: pieces.append(w))
	var lines: Array[String] = []
	_hub.get_text_box().line_started.connect(func(text: String, speaker: StringName) -> void:
		lines.append("%s|%s" % [speaker, text]))
	await _pump(14.0)
	assert_eq(slots, [0, 1, 2, 3, 4], "Las cinco ranuras parpadean en orden")
	assert_gt(reveal.get_notification_alpha(), 0.3, "Notificaciones grises en el borde")
	assert_eq(reveal.get_notifications().size(), 6)
	assert_true(lines.size() >= 1 and lines[0].contains("Tus recuerdos"), "Eco: «Tus recuerdos…»")
	assert_eq(reveal.get_step(), HubFinalReveal.Step.TO_PAGE_1, "Libre hasta la pagina 1")
	_go_page_1()
	await _pump(5.5)
	assert_eq(pieces, [1, 2, 3, 4, 5], "Las cinco piezas parpadean una a una")
	assert_true(mirror.visible, "El espejo sube de la carpeta M3")
	assert_eq(reveal.get_step(), HubFinalReveal.Step.WAIT_APPROACH, "Flota: espera a Isak")
	assert_false(mirror.is_powered(), "Aun sin prompt")
	assert_true(mirror.is_reflection_visible(), "Con el reflejo de Isak")
	var center: Vector2 = reveal.get_mirror_center()
	assert_almost_eq(center.x, 14.0 * 64.0, 1.0, "Entre M2 y M3 (columnas 13-14)")
	_hub.get_isak().global_position = Vector2(center.x + 3.0 * 64.0, _hub.get_floor_y())
	await _pump(1.0)
	assert_false(mirror.is_reflection_visible(), "El reflejo sale del espejo")
	await _pump(20.0)
	var joined: String = "\n".join(lines)
	assert_string_contains(joined, "isak_optimized|Siempre quise esto.")
	assert_string_contains(joined, "Te presento a quien vas a ser.")
	assert_string_contains(joined, "notas|Guarda antes de cruzar.")
	assert_true(reveal.is_done(), "Termina")
	assert_true(mirror.is_powered(), "El espejo queda con su prompt")
	assert_null(reveal.get_optimized(), "Isak Optimizado vuelve a entrar")
	assert_almost_eq(reveal.get_notification_alpha(), 0.25, 0.05, "Notificaciones a baja intensidad")


func test_second_visit_is_the_short_version() -> void:
	_complete_to("6-boss")
	HubFinalReveal.long_seen_this_session = true
	_spawn("6-boss")
	var reveal: HubFinalReveal = _hub.get_final_reveal()
	assert_false(reveal.long_version, "Ya vista en la sesion: la corta")
	var mirror: MirrorPortal = _hub.get_final_mirror()
	assert_true(mirror.visible and mirror.is_powered(), "El espejo ya esta, con prompt")
	await _pump(2.0)
	assert_true(reveal.is_done())


func test_loading_a_game_is_the_short_version() -> void:
	_complete_to("6-boss")
	_spawn("")
	assert_false(_hub.get_final_reveal().long_version, "Al cargar (sin venir de 6-boss): la corta")
	assert_eq(_hub.get_current_page(), 1)


# --- Entrar ---

func test_mirror_entry_asks_when_unsaved_and_enters_the_arena() -> void:
	_complete_to("6-boss")
	_spawn("")
	await _pump(2.0)
	var mirror: MirrorPortal = _hub.get_final_mirror()
	var requested: Array[StringName] = []
	_hub.level_handler = func(id: StringName) -> void: requested.append(id)
	assert_true(GameState.has_unsaved_changes(), "Hay cambios sin guardar")
	assert_true(mirror.open(_hub.get_isak()), "Pulso de espaldas: se abre")
	assert_true(_hub.get_isak().is_facing_back())
	var panel := mirror.get_panel() as MirrorPanel
	panel.skip_input_delay()
	assert_eq(panel.get_title(), "Espejo")
	panel.confirm()
	assert_true(panel.is_confirming_unsaved(), "¿Seguro? Aún no has guardado.")
	assert_eq(panel.get_title(), "¿Seguro? Aún no has guardado.")
	assert_string_contains("\n".join(panel.get_lines()), "Si caes sin guardar")
	panel.confirm()
	var flip: MirrorFlip = _hub.get_mirror_flip()
	assert_not_null(flip, "La pantalla se voltea")
	flip.auto_process = false
	flip.advance(0.2)
	assert_almost_eq(flip.get_progress(), 0.5, 0.01)
	flip.advance(0.3)
	assert_true(flip.is_done())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(requested, [&"6-final"], "Se carga la arena del jefe final")


func test_trash_blocks_the_sequence_and_the_mirror() -> void:
	_complete_to("6-boss")
	GameState.attention_points = 5
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_GAME_OVER)
	assert_true(GameState.has_trash_pending())
	_spawn("")
	var reveal: HubFinalReveal = _hub.get_final_reveal()
	assert_not_null(reveal, "La victoria estaba guardada: pendiente")
	await _pump(2.0)
	assert_eq(reveal.get_step(), HubFinalReveal.Step.WAITING, "Con la Papelera llena no empieza")
	assert_false(_hub.enter_final_boss(), "Ni se cruza")
	GameState.recover_trash()
	await _pump(2.0)
	assert_true(reveal.is_done(), "Recuperada: la secuencia (corta) sigue")


func test_game_over_without_saved_victory_removes_the_mirror() -> void:
	_complete_to("6-3")
	GameState.save_game()
	GameState.mark_level_completed(&"6-boss")
	GameState.apply_rollback(GameState.ROLLBACK_GAME_OVER)
	GameState.recover_trash()
	assert_false(HubWorlds.is_final_boss_pending(), "La victoria sin guardar se pierde: sin espejo")
