# Dano de Kernel (2026-11-05, pedido del usuario tras jugar el 1-2k; docs/propuesta-kernel.md §8.1):
# los niveles de Kernel llevan enemy_damage_scale (1,5, data/lap_profiles.json) y GeneratedLevel lo
# fija en GameState al entrar y lo quita al salir; el dano de enemigos y jefes pasa por
# GameState.apply_enemy_damage. Caché queda en 1 (sin el campo). Y el punto rojo de Kernel: mas
# rapido, despierta antes y se recupera antes del pulso.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const BADGE_SCENE: PackedScene = preload("res://scenes/enemies/notification_badge.tscn")
const DT: float = 1.0 / 60.0
const EPS: float = 0.001
const KERNEL_LEVELS: PackedStringArray = ["1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk",
	"3-1k", "3-2k", "3-3k", "3-bossk", "4-1k", "4-2k", "4-3k", "4-bossk", "5-1k", "5-2k", "5-3k", "5-bossk",
	"6-1k", "6-2k", "6-3k", "6-bossk"]


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0


func after_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0


## enemy_damage_scale guardado en la escena generada (sin instanciarla).
func _scene_scale(level_id: String) -> float:
	var packed := load("res://scenes/levels/%s.tscn" % level_id) as PackedScene
	var state: SceneState = packed.get_state()
	for i: int in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"enemy_damage_scale":
			return float(state.get_node_property_value(0, i))
	return 1.0


func test_apply_enemy_damage_scales() -> void:
	assert_almost_eq(GameState.apply_enemy_damage(10.0), 10.0, EPS, "Caché: x1")
	assert_almost_eq(GameState.sync_rate, GameState.SYNC_RATE_MAX - 10.0, EPS)
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.5
	assert_almost_eq(GameState.apply_enemy_damage(10.0), 15.0, EPS, "Kernel: x1,5")
	assert_almost_eq(GameState.sync_rate, GameState.SYNC_RATE_MAX - 15.0, EPS)
	assert_almost_eq(GameState.scaled_enemy_damage(20.0), 30.0, EPS)
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.apply_sync_damage(10.0)
	assert_almost_eq(GameState.sync_rate, GameState.SYNC_RATE_MAX - 10.0, EPS, "Los peligros no escalan")


func test_every_kernel_scene_scales_and_cache_does_not() -> void:
	for level: String in KERNEL_LEVELS:
		assert_gt(_scene_scale(level), 1.0, "%s: el dano de enemigos sube en Kernel" % level)
		var cache: String = level.substr(0, level.length() - 1)
		assert_almost_eq(_scene_scale(cache), 1.0, EPS, "%s: Caché sin cambios" % cache)


func test_level_sets_and_restores_scale() -> void:
	var level := (load("res://scenes/levels/1-2k.tscn") as PackedScene).instantiate() as GeneratedLevel
	add_child(level)
	assert_almost_eq(GameState.enemy_damage_scale, 1.5, EPS, "Al entrar al 1-2k")
	remove_child(level)
	level.free()
	assert_almost_eq(GameState.enemy_damage_scale, 1.0, EPS, "Al salir vuelve a 1")
	var cache := (load("res://scenes/levels/1-2.tscn") as PackedScene).instantiate() as GeneratedLevel
	add_child(cache)
	assert_almost_eq(GameState.enemy_damage_scale, 1.0, EPS, "El 1-2 de Caché, 1")
	remove_child(cache)
	cache.free()


## Golpe real de un punto rojo lanzado con la escala de `scale`: el Sync que quita.
func _badge_hit(scale: float) -> float:
	GameState.enemy_damage_scale = scale
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	var sim := IsakSim.new(DT)
	var world: Node2D = sim.build_flat_world()
	add_child_autofree(world)
	sim.take_manual_control()
	var isak: Isak = sim.isak
	isak.global_position = Vector2(320.0, 0.0)
	await wait_physics_frames(1)
	sim.settle()
	var b := BADGE_SCENE.instantiate() as NotificationBadge
	b.position = Vector2(400.0, -24.0)
	b.free_on_pop = false
	b.target = isak
	world.add_child(b)
	b.set_physics_process(false)
	var hits: Array = []
	b.hit_player.connect(func(a: float) -> void: hits.append(a))
	for i: int in 240:
		sim.step()
		b.step(DT)
		if not hits.is_empty():
			break
	assert_eq(hits.size(), 1, "El punto rojo golpea")
	var lost: float = GameState.SYNC_RATE_MAX - GameState.sync_rate
	if not hits.is_empty():
		assert_almost_eq(float(hits[0]), lost, EPS, "La senal lleva el dano aplicado")
	return lost


func test_badge_hurts_more_in_kernel() -> void:
	var cache: float = await _badge_hit(1.0)
	var kernel: float = await _badge_hit(1.5)
	assert_almost_eq(cache, 10.0, EPS, "Caché: -10")
	assert_almost_eq(kernel, 15.0, EPS, "Kernel: -15")


func test_kernel_badges_more_aggressive_in_1_2k() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/notification_badge.json"))
	var k: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/1-2k.json"))
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/1-2.json"))
	var cache_badges: Dictionary = {}
	for e: Dictionary in c["enemies"]:
		if e["type"] == "notification_badge":
			cache_badges[e["id"]] = e.get("params", {})
	var seen: int = 0
	for e: Dictionary in k["enemies"]:
		if e["type"] != "notification_badge":
			continue
		seen += 1
		var p: Dictionary = e["params"]
		var cp: Dictionary = cache_badges[e["id"]]
		assert_gt(float(p["chase_speed_px_s"]), float(cp.get("chase_speed_px_s", base["chase_speed_px_s"])) * 1.3,
			"%s persigue mucho mas rapido" % e["id"])
		assert_gt(float(p["wake_radius_px"]), float(cp.get("wake_radius_px", base["wake_radius_px"])),
			"%s despierta desde mas lejos" % e["id"])
		assert_lt(float(p["stun_duration_s"]), float(cp.get("stun_duration_s", base["stun_duration_s"])),
			"%s se recupera antes del pulso" % e["id"])
	assert_eq(seen, 4, "Los cuatro puntos rojos del 1-2k")
