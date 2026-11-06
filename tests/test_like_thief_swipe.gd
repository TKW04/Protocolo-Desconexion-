# Zarpazo del Ladron de likes en Kernel (2026-11-05, prueba del usuario: «el que roba corazones no hace
# nada mas»; scripts/enemies/like_thief.gd, swipe_damage del perfil de Kernel): persiguiendo, a tiro se para,
# arma el zarpazo (aviso de 0,5 s = 6 cuadros a 12 fps), se lanza y al contacto quita Sync con la escala de
# Kernel, roba y huye mas rapido; el pulso lo cancela; Caché (swipe_damage 0) no cambia.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const THIEF_SCENE: PackedScene = preload("res://scenes/enemies/like_thief.tscn")
const DT: float = 1.0 / 60.0
const EPS: float = 0.01
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0
	GameState.reset_likes()
	DebugMode.input_enabled = false
	DebugMode.reset()
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	_isak.global_position = Vector2(-3000.0, 0.0)
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	DebugMode.reset()
	DebugMode.input_enabled = true
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0
	GameState.reset_likes()


func _stand_at(col: float) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, 0.0)
	_isak.velocity = Vector2.ZERO
	_sim.settle()


func _thief(col: int, kernel: bool) -> LikeThief:
	var t := THIEF_SCENE.instantiate() as LikeThief
	t.patrol_range_px = 0.0
	t.position = Vector2((col + 0.5) * T, 0.0)
	_world.add_child(t)
	t.set_physics_process(false)
	t.target = _isak
	if kernel:
		var rule: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/lap_profiles.json")) as Dictionary)[
			"2"]["world_enemy_rules"]["*"]["like_thief"]["set"]
		for key: String in rule:
			t.set(key, rule[key])
	return t


func _step_until(t: LikeThief, condition: Callable, max_s: float) -> bool:
	for i: int in roundi(max_s / DT):
		if condition.call():
			return true
		t.step(DT)
		_sim.step()
	return condition.call()


func test_kernel_profile_gives_the_swipe_and_a_faster_escape() -> void:
	var t := _thief(4, true)
	assert_gt(t.swipe_damage, 0.0, "Kernel: zarpazo")
	assert_gt(t.flee_speed_px_s, 200.0, "Huye mas rapido que en Caché (200)")
	assert_gte(t.swipe_windup_s * 12.0, 6.0, "Aviso de al menos 6 cuadros")


func test_swipe_warns_then_hits_with_kernel_scale_and_steals() -> void:
	GameState.enemy_damage_scale = 1.5
	var t := _thief(4, true)
	GameState.set_likes(8)
	_stand_at(7.0)
	assert_true(_step_until(t, func() -> bool: return t.get_state() == LikeThief.STATE_WINDUP, 4.0), "Arma el zarpazo")
	assert_false(t.is_dangerous(), "Armando no dana")
	var sync0: float = GameState.sync_rate
	assert_true(_step_until(t, t.is_fleeing, 2.0), "Zarpazo y huida")
	assert_almost_eq(GameState.sync_rate, sync0 - t.swipe_damage * 1.5, EPS, "Dano x1,5 de Kernel")
	assert_eq(GameState.likes, 3, "Y roba")


func test_pulse_cancels_the_windup() -> void:
	var t := _thief(4, true)
	GameState.set_likes(8)
	_stand_at(7.0)
	assert_true(_step_until(t, func() -> bool: return t.get_state() == LikeThief.STATE_WINDUP, 4.0))
	t.stun()
	var sync0: float = GameState.sync_rate
	for i: int in roundi(1.0 / DT):
		t.step(DT)
	assert_true(t.is_stunned(), "Aturdido")
	assert_almost_eq(GameState.sync_rate, sync0, EPS, "Sin zarpazo")


func test_cache_thief_only_steals() -> void:
	var t := _thief(4, false)
	GameState.set_likes(8)
	_stand_at(7.0)
	var sync0: float = GameState.sync_rate
	assert_true(_step_until(t, t.is_fleeing, 4.0))
	assert_almost_eq(GameState.sync_rate, sync0, EPS, "Caché: no quita Sync")
	assert_eq(t.swipe_damage, 0.0)
