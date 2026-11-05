# Nodo Maestro de Kernel y fragmento 6 (paso 32 de docs/propuesta-kernel.md §5.1 y §4.1, tanda K7, 2026-11-05):
# - la arena 6-bossk lleva kernel_variants en su master_node (la 6-boss de Caché no) y sus variantes (§5.8 de
#   docs/propuesta-mundo-6.md): tercera replica en el techo que baja con un golpe al suelo en una repisa de las
#   replicas (y vuelve arriba si se reconecta), dos copias en el Espejo (0,7 y 1,4 s, tres huecos) y el sector del
#   centro, que solo se enciende con su nodo de sesion cerrado (y se vuelve a abrir al cerrarse la ventana);
# - al vencerlo cae el fragmento 6 (msg_6_boss_f6, la esquina del sobre) en vez del sobre sellado; Eco no lo absorbe;
# - la carpeta M6 de Kernel se calma con 6-bossk vencido Y el fragmento 6; con los seis, la reunion del hub.
# Usa su propia ruta de guardado.
extends GutTest

const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/master_node.tscn")
const ARENA_K: PackedScene = preload("res://scenes/levels/6-bossk.tscn")
const ARENA: PackedScene = preload("res://scenes/levels/6-boss.tscn")
const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_kernel_world6_fragment.json"
const TILE: float = 64.0
const SEALED: StringName = &"msg_6_boss"
const F6: StringName = &"msg_6_boss_f6"

var _saved_path: String
var _world: Node2D
var _boss: MasterNode
var _hub: HubRoom
var _level: Node


func before_all() -> void:
	EcoTextBox.pause_important = false
	BossDefeat.freeze_tree = false


func after_all() -> void:
	EcoTextBox.pause_important = true
	BossDefeat.freeze_tree = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()


func after_each() -> void:
	if _hub != null and is_instance_valid(_hub):
		_hub.free()
	_hub = null
	if _level != null and is_instance_valid(_level):
		_level.free()
	_level = null
	_world = null
	_boss = null
	get_tree().paused = false
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _setup(kernel: bool) -> void:
	_world = Node2D.new()
	var objects := Node2D.new()
	objects.name = "Objects"
	_world.add_child(objects)
	_boss = BOSS_SCENE.instantiate() as MasterNode
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = 2
	_boss.kernel_variants = kernel
	_boss.position = Vector2(8, 4) * TILE
	objects.add_child(_boss)
	add_child_autofree(_world)
	await wait_physics_frames(2)


func _find_boss(root: Node) -> MasterNode:
	for n: Node in root.find_children("*", "", true, false):
		if n is MasterNode:
			return n as MasterNode
	return null


func test_arena_6_bossk_turns_the_variants_on_and_6_boss_does_not() -> void:
	_level = ARENA_K.instantiate()
	add_child(_level)
	await wait_physics_frames(1)
	var boss: MasterNode = _find_boss(_level)
	assert_not_null(boss)
	assert_true(boss.kernel_variants, "6-bossk: variantes de Kernel")
	assert_eq(boss.get_reward_memory_id(), F6, "Suelta el fragmento 6")
	assert_true(boss.is_reward_fragment())
	assert_eq(boss.get_mirror_slots().size(), 3, "Tres huecos en el Espejo")
	assert_eq(boss.get_session_sector(), 1, "El sector del centro va con el nodo de sesion")
	assert_not_null(boss.get_sector_session(), "Nodo de sesion del sector en la arena")
	assert_not_null(boss.get_sector_switch(), "Interruptor Modo Avion del sector en la arena")
	assert_false(BossBase.is_phase_node_active(boss.get_sector_session()), "Solo en la fase 3")
	_level.free()
	_level = ARENA.instantiate()
	add_child(_level)
	await wait_physics_frames(1)
	boss = _find_boss(_level)
	assert_false(boss.kernel_variants, "6-boss (Caché): sin variantes")
	assert_eq(boss.get_reward_memory_id(), SEALED, "Caché: el sobre sellado")
	assert_eq(boss.get_mirror_slots().size(), 2)
	assert_eq(boss.get_session_sector(), -1)
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_eq(catalog.level(F6), "6-bossk")
	assert_true(catalog.is_fragment(F6))


func test_ceiling_replica_lowers_with_a_ground_pound_on_a_replica_shelf() -> void:
	await _setup(true)
	_boss.start()
	assert_eq(_boss.get_phase(), 1)
	assert_eq(_boss.get_replicas().size(), 3, "Kernel: tres replicas")
	var ci: int = _boss.get_ceiling_index()
	assert_eq(ci, 2)
	assert_false(_boss.is_ceiling_lowered())
	var up: Rect2 = _boss.get_replica_rect(ci)
	assert_almost_eq(up.position.y, 1.0 * TILE + _boss.get_parent().global_position.y, 0.5, "Colgada del techo")
	# Un golpe al suelo lejos de las repisas no la baja; en una repisa de las replicas, si.
	EventBus.ground_pound_landed.emit(Rect2(Vector2(6.0 * TILE, 9.0 * TILE), Vector2(96, 40)), null)
	assert_false(_boss.is_ceiling_lowered(), "En el suelo no")
	var shelf: Rect2 = _boss.get_pound_shelf_rects()[0]
	EventBus.ground_pound_landed.emit(Rect2(shelf.position + Vector2(16, -24), Vector2(96, 40)), null)
	assert_true(_boss.is_ceiling_lowered(), "En la repisa de una replica: baja")
	assert_gt(_boss.get_replica_rect(ci).position.y, up.position.y, "Mas abajo")
	assert_almost_eq(_boss.get_replicas()[ci].global_position, _boss.get_replica_rect(ci).position, Vector2.ONE)
	# Se reconecta: vuelve arriba.
	_boss.get_replicas()[ci].register_hit(&"pulse")
	_boss.get_replicas()[ci].register_hit(&"pulse")
	assert_false(_boss.is_replica_connected(ci), "Desconectada con dos pulsos")
	for i: int in 60 * 11:
		_boss.advance(1.0 / 60.0)
	assert_true(_boss.is_replica_connected(ci), "Se reconecta con las otras vivas")
	assert_false(_boss.is_ceiling_lowered(), "Y vuelve al techo")


func test_cache_boss_keeps_two_replicas_and_one_copy() -> void:
	await _setup(false)
	_boss.start()
	assert_eq(_boss.get_replicas().size(), 2, "Caché: dos replicas")
	assert_eq(_boss.get_ceiling_index(), -1)
	assert_eq(_boss.get_copy_delays(), [1.0] as Array[float], "Una copia a 1 s")
	assert_true(_boss.is_sector_session_closed(), "Sin variante: el sector no espera a nada")


func test_two_copies_light_up_in_order() -> void:
	await _setup(true)
	_boss.start()
	_boss._phase = 2
	_boss._on_phase_started(2)
	assert_true(_boss.is_mirror_active())
	assert_eq(_boss.get_copy_delays(), [0.7, 1.4] as Array[float])
	_boss._swap()
	assert_eq(_boss.get_copy_count(), 2, "Dos copias")
	var real: StringName = _boss.get_real_slot()
	assert_false(_boss.get_copy_slots().has(real), "Las copias, en los otros huecos")
	assert_false(_boss.is_copy_led_red(0))
	for i: int in 48:
		_boss.advance(1.0 / 60.0)
	assert_true(_boss.is_copy_led_red(0), "La primera a 0,7 s")
	assert_false(_boss.is_copy_led_red(1), "La segunda aun no")
	for i: int in 48:
		_boss.advance(1.0 / 60.0)
	assert_true(_boss.is_copy_led_red(1), "La segunda a 1,4 s")


func test_center_sector_needs_its_session_closed() -> void:
	_level = ARENA_K.instantiate()
	add_child(_level)
	await wait_physics_frames(1)
	var boss: MasterNode = _find_boss(_level)
	var node: SessionNode = boss.get_sector_session()
	assert_false(boss.is_sector_session_closed(), "Abierto al empezar")
	node._close()
	assert_true(boss.is_sector_session_closed())
	node.reopen()
	assert_false(node.is_closed(), "reopen lo vuelve a abrir")
	assert_true(node.is_solid() or node.collision_layer != 0, "Solido otra vez")


func test_reward_drops_fragment_6_and_eco_does_not_absorb_it() -> void:
	await _setup(true)
	var done: Array[bool] = [false]
	var absorbed: Array[int] = [0]
	_boss.sealed_absorbed.connect(func() -> void: absorbed[0] += 1)
	_boss.play_reward(func() -> void: done[0] = true)
	var pickup: MemoryPickup = _boss.get_sealed_pickup()
	assert_not_null(pickup, "Cae el fragmento")
	assert_eq(pickup.memory_id, F6)
	assert_true(pickup.is_fragment(), "Aspecto de fragmento")
	assert_true(pickup.collect())
	assert_true(GameState.has_memory(F6))
	assert_false(GameState.has_memory(SEALED), "No el sobre sellado")
	assert_true(GameState.has_unsaved_changes(), "Sin guardar")
	assert_lt(_boss.get_absorb_left(), 0.0, "Eco no lo absorbe")
	await wait_seconds(2.3)
	assert_true(done[0], "Despues, la salida")
	assert_eq(absorbed[0], 0)


func test_m6_folder_calms_with_6_bossk_and_fragment_6() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	for id: StringName in catalog.ids():
		if not catalog.is_fragment(id):
			GameState.obtain_memory(id)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	GameState.recover_trash()
	GameState.seen_notices[KernelIntro.NOTICE_ID] = true
	for w: int in range(1, 7):
		for suffix: String in ["1k", "2k", "3k", "bossk"]:
			if w == 6 and suffix == "bossk":
				continue
			GameState.mark_level_completed(StringName("%d-%s" % [w, suffix]))
	for n: int in range(1, 6):
		GameState.obtain_memory(StringName("msg_6_boss_f%d" % n))
	var m6: Dictionary = HubWorlds.world(&"m6")
	assert_eq(HubWorlds.kernel_look(m6), HubWorlds.LOOK_STRANGE, "Sin 6-bossk: extraña")
	GameState.mark_level_completed(&"6-bossk")
	assert_true(HubWorlds.is_fragment_pending(m6), "Jefe vencido, fragmento 6 sin recoger")
	assert_eq(HubWorlds.kernel_look(m6), HubWorlds.LOOK_STRANGE, "Sigue extraña")
	GameState.obtain_memory(F6)
	assert_eq(HubWorlds.folder_state(m6), HubWorlds.STATE_COMPLETED, "Carpeta M6 completada en Kernel")
	assert_eq(HubWorlds.kernel_look(m6), HubWorlds.LOOK_STABLE, "Jefe + fragmento: estable")
	assert_eq(GameState.get_fragment_progress(SEALED), Vector2i(6, 6))
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_COMPLETE)
	assert_true(FragmentReunion.is_pending(), "Con los seis, la reunion en el hub")
	_hub = HUB_SCENE.instantiate() as HubRoom
	add_child(_hub)
	var vortex: WarpVortex = _hub.get_arrival_vortex()
	if vortex != null:
		vortex.advance(5.0)
	var reunion: FragmentReunion = _hub.get_fragment_reunion()
	assert_not_null(reunion, "Reunion preparada al entrar")
	await wait_process_frames(2)
	assert_true(reunion.is_running(), "Empieza al llegar")
	reunion.skip_flight()
	await wait_for_signal(reunion.finished, 15.0)
	assert_true(reunion.is_done())
	assert_false(FragmentReunion.is_pending(), "No se repite")
