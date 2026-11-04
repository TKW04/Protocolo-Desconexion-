# Recompensa del Nodo Maestro (paso 16 de docs/propuesta-mundo-6.md §11, §5.9;
# 2026-11-04): sin capa de recuerdo de jefe (las boss_w6_* son de Isak Optimizado);
# del rack deshecho cae el sobre SELLADO msg_6_boss (kind sealed: remitente «???»,
# sin texto, aviso «Mensaje obtenido: ???.»), se obtiene SIN GUARDAR, Eco lo absorbe
# cerrado y dice sus dos lineas, y despues la secuencia sigue al vortice; en Notas
# sale como «Mensaje sin abrir» solo una vez obtenido. Una revancha no suelta nada.
# La llegada al hub por la pagina 3 la comprueba el bot (tests/test_master_node_bot.gd).
extends GutTest

const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/master_node.tscn")
const PATH: String = "user://test_master_node_reward.json"
const TILE: float = 64.0
const SEALED: StringName = &"msg_6_boss"

var _saved_path: String
var _world: Node2D
var _boss: MasterNode
var _eco_lines: Array[String] = []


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
	_eco_lines.clear()
	EventBus.eco_line_requested.connect(_on_eco_line)


func after_each() -> void:
	EventBus.eco_line_requested.disconnect(_on_eco_line)
	_world = null
	_boss = null
	get_tree().paused = false
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _on_eco_line(text: String, _duration: float, _important: bool) -> void:
	_eco_lines.append(text)


func _setup() -> void:
	_world = Node2D.new()
	var objects := Node2D.new()
	objects.name = "Objects"
	_world.add_child(objects)
	_boss = BOSS_SCENE.instantiate() as MasterNode
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = 1
	_boss.position = Vector2(8, 4) * TILE
	objects.add_child(_boss)
	add_child_autofree(_world)
	await wait_physics_frames(2)


func test_sealed_message_data() -> void:
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_true(catalog.has(SEALED))
	assert_true(catalog.is_sealed(SEALED), "kind sealed")
	assert_eq(catalog.world(SEALED), 6)
	assert_eq(catalog.sender(SEALED), "???", "Sin remitente")
	assert_eq(catalog.text(SEALED), "", "Sin texto: contenido desconocido")
	assert_eq(catalog.title(SEALED), "Mensaje sin abrir")
	assert_eq(MemoryNotice.lines_for(SEALED), PackedStringArray(["Mensaje obtenido: ???.",
		"Guarda en Notas para conservarlo."]), "Aviso del sistema propio")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/master_node.json"))
	assert_eq(String(data["defeat"]["reward"]), "custom", "Recompensa propia (sin capa de jefe)")
	assert_eq((data["texts"]["eco_lines"] as Array).size(), 2, "Dos lineas de Eco")


func test_notas_shows_it_only_once_obtained() -> void:
	var ids: Array = NotasAlbum.memory_entries(6, 1).map(func(e: Dictionary) -> StringName: return e["id"])
	assert_false(ids.has(SEALED), "Sin obtener, no sale")
	GameState.obtain_memory(SEALED)
	var entries: Array[Dictionary] = NotasAlbum.memory_entries(6, 1)
	var entry: Dictionary = {}
	for e: Dictionary in entries:
		if e["id"] == SEALED:
			entry = e
	assert_false(entry.is_empty(), "Obtenido, sale")
	assert_eq(String(entry["kind"]), MemoryCatalog.KIND_SECRET, "Con los mensajes")
	assert_true(bool(entry["obtained"]))


func test_reward_drops_the_sealed_envelope_eco_absorbs_it_and_speaks() -> void:
	await _setup()
	var done: Array[bool] = [false]
	var absorbed: Array[int] = [0]
	_boss.sealed_absorbed.connect(func() -> void: absorbed[0] += 1)
	_boss.play_reward(func() -> void: done[0] = true)
	var pickup: MemoryPickup = _boss.get_sealed_pickup()
	assert_not_null(pickup, "Cae el sobre sellado")
	assert_eq(pickup.memory_id, SEALED)
	assert_false(done[0], "Espera a que Isak lo coja")
	assert_true(pickup.collect(), "Isak lo coge")
	assert_true(GameState.has_memory(SEALED), "Obtenido")
	assert_true(GameState.has_unsaved_changes(), "SIN GUARDAR")
	assert_eq(pickup.get_notice().get_lines(), MemoryNotice.lines_for(SEALED), "«Mensaje obtenido: ???.»")
	assert_gte(_boss.get_absorb_left(), 0.0, "Eco lo absorbe")
	for i: int in 70:
		_boss.advance(1.0 / 60.0)
	assert_eq(absorbed[0], 1, "Absorbido en 1 s")
	assert_eq(_eco_lines.size(), 2, "Las dos lineas de Eco")
	assert_string_contains(_eco_lines[0], "No hace falta abrirlo")
	assert_string_contains(_eco_lines[1], "Vuelve al hub")
	assert_true(done[0], "Despues, la secuencia sigue")
	assert_false(GameState.has_memory(&"boss_w6_l1"), "Sin capa de recuerdo de jefe")


func test_rematch_drops_nothing() -> void:
	await _setup()
	GameState.obtain_memory(SEALED)
	var done: Array[bool] = [false]
	_boss.play_reward(func() -> void: done[0] = true)
	assert_null(_boss.get_sealed_pickup(), "Revancha: sin sobre")
	assert_true(done[0])
	assert_eq(_eco_lines.size(), 0)


func test_boss_defeat_uses_the_custom_reward() -> void:
	await _setup()
	var defeat: BossDefeat = BossDefeat.begin(_boss, _world, "6-boss")
	defeat.auto_process = false
	var stages: Array[int] = []
	defeat.stage_changed.connect(func(s: BossDefeat.Stage) -> void: stages.append(s))
	for i: int in 200:
		defeat.advance(1.0 / 60.0)
		_boss.advance(1.0 / 60.0)
	assert_eq(defeat.get_stage(), BossDefeat.Stage.REWARD, "Espera el sobre")
	assert_null(defeat.get_reward(), "Sin el panel de la capa de jefe")
	_boss.get_sealed_pickup().collect()
	for i: int in 90:
		defeat.advance(1.0 / 60.0)
		_boss.advance(1.0 / 60.0)
	assert_true(stages.has(BossDefeat.Stage.LINE) or stages.has(BossDefeat.Stage.EXIT) or defeat.is_done(),
		"Tras Eco, la secuencia sigue hacia el vortice")
	assert_eq(defeat.get_granted().size(), 0, "No entrega capas")
